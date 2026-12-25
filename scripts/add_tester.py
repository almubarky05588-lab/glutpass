"""إلغاء دعوتين معلّقتين وإعادة إرسالهما بدور App Manager.

قاعدة السلامة: لا يُلغى إلا ما طابق بريده — حرفياً — أحد الإيميلين أدناه.
الفلترة محلية؛ فلاتر الخادم لا يُعتمد عليها.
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

# البريد → (الاسم الأول، الأخير، كل التطبيقات؟، كلمات تطبيقاته إن لم تكن كلها)
PEOPLE = {
    "almubarky05588@gmail.com": ("Nabeel", "Almubarky", True, []),
    "mariamraiin@gmail.com": ("Mariam", "Raiin", False, ["wassl", "وصل", "bronz", "برونز"]),
}
ROLE = "APP_MANAGER"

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
        body_txt = e.read().decode(errors="replace")[:220]
        print(f"    ✗ {method} {path} → {e.code}: {body_txt}")
        return None


# ١ — إلغاء الدعوات المطابقة فقط
invites = (call("GET", "/userInvitations?limit=200") or {}).get("data", [])
print(f"الدعوات المعلّقة في الحساب: {len(invites)}")
for inv in invites:
    em = (inv["attributes"].get("email") or "").lower()
    if em in PEOPLE:
        print(f"  → إلغاء دعوة {em} ({inv['attributes'].get('roles')})")
        if call("DELETE", f"/userInvitations/{inv['id']}") is not None:
            print("     أُلغيت")
    else:
        print(f"  (تُركت {em})")

# ٢ — التطبيقات، لمن يحتاج رؤية محدودة
apps = (call("GET", "/apps?limit=200") or {}).get("data", [])


def pick(keys):
    out = []
    for a in apps:
        hay = f"{a['attributes']['name']} {a['attributes']['bundleId']}".lower()
        if any(k.lower() in hay for k in keys):
            out.append(a)
    return out


# ٣ — إرسال الدعوات الجديدة
print("\nالدعوات الجديدة:")
for email, (first, last, all_apps, keys) in PEOPLE.items():
    attrs = {
        "email": email,
        "firstName": first,
        "lastName": last,
        "roles": [ROLE],
        "allAppsVisible": all_apps,
        "provisioningAllowed": True,
    }
    body = {"data": {"type": "userInvitations", "attributes": attrs}}

    if not all_apps:
        chosen = pick(keys)
        if not chosen:
            print(f"  ✗ {email}: ما لقيت تطبيقاته — تخطّي")
            continue
        print(f"  {email} → " + ", ".join(a["attributes"]["name"] for a in chosen))
        body["data"]["relationships"] = {
            "visibleApps": {
                "data": [{"type": "apps", "id": a["id"]} for a in chosen]
            }
        }
    else:
        print(f"  {email} → كل التطبيقات ({len(apps)})")

    if call("POST", "/userInvitations", body) is not None:
        print(f"     ✓ أُرسلت الدعوة بدور {ROLE}")

print("\nانتهى. على كل واحد يفتح بريده ويقبل الدعوة،")
print("وبعدها التطبيقات تظهر له في TestFlight تلقائياً.")
