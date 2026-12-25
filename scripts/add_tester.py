"""إرجاع تسجيل المختبر لبريد واحد في مجموعات التطبيقات المذكورة.

إضافة فقط — لا حذف. البريد واحد ومثبّت.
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
EMAIL = "napil_ksa1@hotmail.com"
FIRST, LAST = "Nabeel", "Almubarky"

# التطبيقات المعنية فقط
KEYS = [
    "com.glutpass.glutpass",
    "sa.almubarky.saed",
    "sa.almubarky.albayan",
    "sa.almubarky.bronz",
    "fenaa", "فناء",
    "wassl", "وصل",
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
        return {"__error": e.code, "__body": e.read().decode(errors="replace")[:180]}


# هل له تسجيل مختبر قائم؟ (فلترة محلية)
tid = None
for t in call("GET", "/betaTesters?limit=200").get("data", []):
    if (t["attributes"].get("email") or "").lower() == EMAIL.lower():
        tid = t["id"]
print(f"تسجيل مختبر قائم لـ {EMAIL}: {tid or 'لا يوجد'}\n")

apps = call("GET", "/apps?limit=200").get("data", [])
for app in apps:
    hay = f"{app['attributes']['name']} {app['attributes']['bundleId']}".lower()
    if not any(k.lower() in hay for k in KEYS):
        continue
    name = app["attributes"]["name"]

    groups = call("GET", f"/apps/{app['id']}/betaGroups?limit=200").get("data", [])
    internal = [g for g in groups if g["attributes"].get("isInternalGroup")]
    target = internal or groups
    if not target:
        print(f"■ {name}: لا توجد مجموعة")
        continue
    g = target[0]
    gid = g["id"]

    members = call("GET", f"/betaGroups/{gid}/betaTesters?limit=200").get("data", [])
    if any((m["attributes"].get("email") or "").lower() == EMAIL.lower() for m in members):
        print(f"■ {name} → [{g['attributes']['name']}] موجود مسبقاً")
        continue

    if tid:
        res = call("POST", f"/betaGroups/{gid}/relationships/betaTesters",
                   {"data": [{"type": "betaTesters", "id": tid}]})
    else:
        res = call("POST", "/betaTesters", {"data": {
            "type": "betaTesters",
            "attributes": {"email": EMAIL, "firstName": FIRST, "lastName": LAST},
            "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": gid}]}},
        }})
        if "data" in res:
            tid = res["data"]["id"]

    mark = f"✗{res['__error']} {res['__body'][:80]}" if "__error" in res else "✓ أُضيف"
    print(f"■ {name} → [{g['attributes']['name']}] {mark}")

print("\nانتهى — إضافة فقط")
