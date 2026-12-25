"""تشخيص قراءة فقط للتطبيقات السبعة: العضوية والنسخ المربوطة بالمجموعة."""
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
KEYS = [
    "com.glutpass.glutpass",
    "sa.almubarky.qitaat",
    "sa.almubarky.bronz",
    "sa.almubarky.albayan",
    "fenaa", "فناء",
    "sa.almubarky.saed",
    "wassl", "وصل",
]

JWT = jwt.encode(
    {"iss": os.environ["ASC_ISSUER_ID"], "exp": int(time.time()) + 1200,
     "aud": "appstoreconnect-v1"},
    os.environ["ASC_KEY_P8"], algorithm="ES256",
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
        print(f"    ✗ {e.code}")
        return {"data": []}


for app in get("/apps?limit=200").get("data", []):
    name = app["attributes"]["name"]
    hay = f"{name} {app['attributes']['bundleId']}".lower()
    if not any(k.lower() in hay for k in KEYS):
        continue
    print(f"\n■ {name}")

    for g in get(f"/apps/{app['id']}/betaGroups?limit=200").get("data", []):
        ga = g["attributes"]
        if not ga.get("isInternalGroup"):
            continue
        members = get(f"/betaGroups/{g['id']}/betaTesters?limit=200").get("data", [])
        mine = any((m["attributes"].get("email") or "").lower() == EMAIL
                   for m in members)
        auto = ga.get("hasAccessToAllBuilds")
        gb = get(f"/betaGroups/{g['id']}/builds?limit=5&sort=-version").get("data", [])
        print(f"   [{ga['name']}] أنا فيها: {'نعم' if mine else 'لا'}"
              f" | توزيع تلقائي: {auto} | نسخ مربوطة: {len(gb)}")
        for b in gb[:3]:
            ba = b["attributes"]
            print(f"      نسخة {ba['version']} — {ba.get('processingState')}"
                  f" — منتهية: {ba.get('expired')}")

    builds = get(f"/builds?filter[app]={app['id']}&sort=-version&limit=3").get("data", [])
    for b in builds:
        ba = b["attributes"]
        print(f"   أحدث نسخة للتطبيق: {ba['version']} — {ba.get('processingState')}"
              f" — منتهية: {ba.get('expired')} — تنتهي {str(ba.get('expirationDate'))[:10]}")
        break
