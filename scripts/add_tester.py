"""جرد قراءة فقط لحالة الاختبار في App Store Connect.

لا يحذف ولا يضيف ولا يعدّل أي شيء — طلبات GET فقط.
الغرض: معرفة من بقي من المختبرين وأعضاء الفريق بعد الحذف الخاطئ.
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


def get(path):
    """GET فقط. لا توجد في هذا الملف أي طريقة أخرى."""
    url = path if path.startswith("http") else f"{API}{path}"
    req = urllib.request.Request(url, method="GET")
    req.add_header("Authorization", f"Bearer {JWT}")
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        print(f"  ✗ {url.split('/v1')[-1]} → {e.code}")
        return {"data": []}


print("=" * 60)
print("أعضاء الفريق (Users and Access)")
print("=" * 60)
users = get("/users?limit=200")["data"]
for u in users:
    a = u["attributes"]
    roles = ",".join(a.get("roles") or [])
    name = f"{a.get('firstName','')} {a.get('lastName','')}".strip()
    print(f"  {a['username']}  —  {name}  —  {roles}")
print(f"\nالمجموع: {len(users)} عضو\n")

print("=" * 60)
print("دعوات عضوية معلّقة")
print("=" * 60)
invites = get("/userInvitations?limit=200")["data"]
for i in invites:
    a = i["attributes"]
    print(f"  {a['email']}  —  {','.join(a.get('roles') or [])}")
print(f"\nالمجموع: {len(invites)} دعوة\n")

print("=" * 60)
print("كل المختبرين الباقين في الحساب")
print("=" * 60)
testers = get("/betaTesters?limit=200")["data"]
for t in testers:
    a = t["attributes"]
    name = f"{a.get('firstName','')} {a.get('lastName','')}".strip()
    print(f"  {a.get('email')}  —  {name}  —  {a.get('inviteType')}")
print(f"\nالمجموع: {len(testers)} مختبر\n")

print("=" * 60)
print("التطبيقات ومجموعات الاختبار")
print("=" * 60)
apps = get("/apps?limit=200")["data"]
for app in apps:
    print(f"\n■ {app['attributes']['name']}  ({app['attributes']['bundleId']})")
    groups = get(f"/apps/{app['id']}/betaGroups?limit=200")["data"]
    if not groups:
        print("    (لا توجد مجموعات)")
    for g in groups:
        ga = g["attributes"]
        kind = "داخلية" if ga.get("isInternalGroup") else "خارجية"
        members = get(f"/betaGroups/{g['id']}/betaTesters?limit=200")["data"]
        print(f"    • {ga['name']} ({kind}) — {len(members)} مختبر")
        for m in members:
            print(f"        {m['attributes'].get('email')}")

print("\n" + "=" * 60)
print("انتهى الجرد — لم يُحذف ولم يُضف أي شيء")
print("=" * 60)
