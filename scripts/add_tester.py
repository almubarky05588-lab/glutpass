"""جرد قراءة فقط: التطبيقات ومجموعات الاختبار ومن بقي فيها.

لا يحذف ولا يضيف ولا يعدّل أي شيء — طلبات GET فقط.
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


apps = get("/apps?limit=200")["data"]
print(f"عدد التطبيقات: {len(apps)}\n")

for app in apps:
    a = app["attributes"]
    print(f"■ {a['name']}  [{a['bundleId']}]")
    groups = get(f"/apps/{app['id']}/betaGroups?limit=200")["data"]
    if not groups:
        print("    (لا توجد مجموعات اختبار)")
    for g in groups:
        ga = g["attributes"]
        kind = "داخلية" if ga.get("isInternalGroup") else "خارجية"
        auto = "تلقائي" if ga.get("hasAccessToAllBuilds") else "يدوي"
        members = get(f"/betaGroups/{g['id']}/betaTesters?limit=200")["data"]
        emails = [m["attributes"].get("email") or "?" for m in members]
        print(f"    • {ga['name']} | {kind} | توزيع {auto} | {len(members)}: "
              + (", ".join(emails) if emails else "فاضية"))
    builds = get(f"/builds?filter[app]={app['id']}&sort=-version&limit=1")["data"]
    if builds:
        b = builds[0]["attributes"]
        print(f"    آخر نسخة: {b['version']} — {b.get('processingState')}"
              f" — تنتهي: {b.get('expirationDate','?')[:10]}"
              f" — منتهية: {b.get('expired')}")
    else:
        print("    لا توجد نسخ")
    print()

print("انتهى الجرد — لم يُحذف ولم يُضف أي شيء")
