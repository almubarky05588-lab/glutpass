"""ربط أحدث نسخة صالحة بمجموعة الاختبار في التطبيقات السبعة.

إضافة فقط — لا حذف.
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
        return {"__error": e.code,
                "__body": e.read().decode(errors="replace")[:160]}


for app in call("GET", "/apps?limit=200").get("data", []):
    name = app["attributes"]["name"]
    hay = f"{name} {app['attributes']['bundleId']}".lower()
    if not any(k.lower() in hay for k in KEYS):
        continue

    builds = call("GET", f"/builds?filter[app]={app['id']}&sort=-version&limit=5")
    valid = [b for b in builds.get("data", [])
             if b["attributes"].get("processingState") == "VALID"
             and not b["attributes"].get("expired")]
    if not valid:
        print(f"■ {name}: لا توجد نسخة صالحة")
        continue
    build = valid[0]
    ver = build["attributes"]["version"]

    groups = call("GET", f"/apps/{app['id']}/betaGroups?limit=200").get("data", [])
    done = False
    for g in groups:
        if not g["attributes"].get("isInternalGroup"):
            continue
        members = call("GET", f"/betaGroups/{g['id']}/betaTesters?limit=200").get("data", [])
        if not any((m["attributes"].get("email") or "").lower() == EMAIL for m in members):
            continue
        res = call("POST", f"/betaGroups/{g['id']}/relationships/builds",
                   {"data": [{"type": "builds", "id": build["id"]}]})
        mark = f"✗{res['__error']} {res['__body'][:70]}" if "__error" in res else "✓ رُبطت"
        print(f"■ {name} → [{g['attributes']['name']}] نسخة {ver}: {mark}")
        done = True
    if not done:
        print(f"■ {name}: لست في أي مجموعة داخلية")

print("\nانتهى — ربط فقط")
