"""فحص قراءة فقط: الدعوات المعلّقة وأعضاء الفريق. لا حذف ولا إضافة."""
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
    r = urllib.request.Request(f"{API}{path}", method="GET")
    r.add_header("Authorization", f"Bearer {JWT}")
    try:
        with urllib.request.urlopen(r) as resp:
            raw = resp.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        print(f"  ✗ GET {path} → {e.code}: {e.read().decode(errors='replace')[:160]}")
        return {"data": []}


print("=== الدعوات المعلّقة ===")
invs = get("/userInvitations?limit=200&include=visibleApps")
apps_by_id = {a["id"]: a["attributes"]["name"]
              for a in invs.get("included", []) if a["type"] == "apps"}
rows = invs.get("data", [])
for i in rows:
    a = i["attributes"]
    vis = "كل التطبيقات" if a.get("allAppsVisible") else None
    if not vis:
        ids = [d["id"] for d in
               i.get("relationships", {}).get("visibleApps", {}).get("data", []) or []]
        names = [apps_by_id.get(x, x) for x in ids]
        vis = ", ".join(names) if names else "لا شيء محدّد"
    print(f"  {a['email']}")
    print(f"      الاسم: {a.get('firstName','')} {a.get('lastName','')}")
    print(f"      الدور: {','.join(a.get('roles') or [])}")
    print(f"      التطبيقات: {vis}")
print(f"  المجموع: {len(rows)}\n")

print("=== أعضاء الفريق ===")
users = get("/users?limit=200").get("data", [])
for u in users:
    a = u["attributes"]
    print(f"  {a['username']} — {a.get('firstName','')} {a.get('lastName','')}"
          f" — {','.join(a.get('roles') or [])}")
print(f"  المجموع: {len(users)}")
