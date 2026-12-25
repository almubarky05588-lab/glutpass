"""إضافة مختبرين لمجموعات اختبار تطبيقات محدّدة. إضافة فقط — لا حذف إطلاقاً.

التوزيع مأخوذ حرفياً من تعليمات المالك. التطبيقات غير المذكورة لا تُمس.
"""
import os
import sys
import time
import json
import urllib.request
import urllib.error

try:
    import jwt  # PyJWT
except ImportError:
    sys.exit("PyJWT غير مثبّت")

API = "https://api.appstoreconnect.apple.com/v1"

NAMES = {
    "themail085@gmail.com": ("Ziad", "Alotaibi"),
    "saad.alnokhulan@icloud.com": ("Saad", "Alnokhulan"),
    "mo7mm3d@hotmail.com": ("Mohammed", "Alsanea"),
    "asmsabd@icloud.com": ("Arjoozat", "Almatar"),
    "mariamraiin@gmail.com": ("Mariam", "Raiin"),
    "almubarky05588@gmail.com": ("Nabeel", "Almubarky"),
}

OWNER = "almubarky05588@gmail.com"  # يُضاف لكل تطبيق مذكور أدناه

# (كلمات تدل على التطبيق، مختبروه) — التطبيقات خارج هذه القائمة لا تُمس
PLAN = [
    (("com.glutpass.glutpass", "glutpass"), ["themail085@gmail.com"]),
    (("sa.almubarky.saed", "ساعد"), ["saad.alnokhulan@icloud.com"]),
    (("fenaa", "فناء"), ["mo7mm3d@hotmail.com"]),
    (("sa.almubarky.albayan", "البيان"), ["asmsabd@icloud.com"]),
    (("wassl", "وصل"), ["mariamraiin@gmail.com"]),
    (("sa.almubarky.bronz", "برونز"), ["mariamraiin@gmail.com"]),
]

JWT = jwt.encode(
    {
        "iss": os.environ["ASC_ISSUER_ID"],
        "exp": int(time.time()) + 1200,
        "aud": "appstoreconnect-v1",
    },
    os.environ["ASC_KEY_P8"],
    algorithm="ES256",
    headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"},
)


def call(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    r = urllib.request.Request(f"{API}{path}", data=data, method=method)
    r.add_header("Authorization", f"Bearer {JWT}")
    if data:
        r.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(r) as resp:
            raw = resp.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        body = e.read().decode(errors="replace")[:200]
        if method == "GET":
            print(f"  ✗ GET {path} → {e.code}: {body}")
        return {"__error": e.code, "__body": body}


existing = {}
for t in call("GET", "/betaTesters?limit=200").get("data", []):
    em = (t["attributes"].get("email") or "").lower()
    if em:
        existing[em] = t["id"]
print(f"مختبرون قائمون: {len(existing)}\n")


def attach(email, gid):
    em = email.lower()
    first, last = NAMES.get(em, ("Tester", "GP"))
    if em in existing:
        res = call("POST", f"/betaGroups/{gid}/relationships/betaTesters",
                   {"data": [{"type": "betaTesters", "id": existing[em]}]})
    else:
        res = call("POST", "/betaTesters", {"data": {
            "type": "betaTesters",
            "attributes": {"email": email, "firstName": first, "lastName": last},
            "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": gid}]}},
        }})
        if "data" in res:
            existing[em] = res["data"]["id"]
    if "__error" in res:
        return f"✗{res['__error']} {res['__body'][:90]}"
    return "✓ أُضيف"


apps = call("GET", "/apps?limit=200").get("data", [])
print(f"إجمالي التطبيقات في الحساب: {len(apps)} — سيُمس منها المذكور فقط\n")

matched = set()
for app in apps:
    name = app["attributes"]["name"]
    hay = f"{name} {app['attributes']['bundleId']}".lower()

    emails = None
    for keys, who in PLAN:
        if any(k.lower() in hay for k in keys):
            emails = list(who)
            break
    if emails is None:
        continue  # تطبيق غير مذكور — لا يُمس

    matched.add(name)
    if OWNER not in emails:
        emails.append(OWNER)

    groups = call("GET", f"/apps/{app['id']}/betaGroups?limit=200").get("data", [])
    internal = [g for g in groups if g["attributes"].get("isInternalGroup")]
    target = internal or groups
    if not target:
        print(f"■ {name}: لا توجد مجموعة اختبار — تخطّي")
        continue
    g = target[0]
    members = call("GET", f"/betaGroups/{g['id']}/betaTesters?limit=200").get("data", [])
    have = {(m["attributes"].get("email") or "").lower() for m in members}

    print(f"■ {name} → [{g['attributes']['name']}]")
    for e in emails:
        status = "موجود مسبقاً" if e.lower() in have else attach(e, g["id"])
        print(f"    {e}: {status}")

print(f"\nالتطبيقات التي طُبّق عليها: {len(matched)}")
for m in sorted(matched):
    print(f"  · {m}")
print("\nانتهى — إضافة فقط، لم يُحذف أي شيء")
