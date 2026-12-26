"""فحص امتثال التصدير للنسخ وإصلاحه — برونز أولاً.

إذا كان usesNonExemptEncryption غير محدّد، النسخة لا تصل للمختبرين.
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

ORDER = [
    ("برونز", ["sa.almubarky.bronz", "برونز"]),
    ("وصل", ["wassl", "وصل"]),
    ("فناء", ["fenaa", "فناء"]),
    ("البيان", ["sa.almubarky.albayan", "البيان"]),
    ("ساعد", ["sa.almubarky.saed"]),
    ("قطعة سيارتك", ["sa.almubarky.qitaat"]),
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
                "__body": e.read().decode(errors="replace")[:200]}


apps = call("GET", "/apps?limit=200").get("data", [])

for label, keys in ORDER:
    app = None
    for a in apps:
        hay = f"{a['attributes']['name']} {a['attributes']['bundleId']}".lower()
        if any(k.lower() in hay for k in keys):
            app = a
            break
    if not app:
        print(f"■ {label}: ما لقيت التطبيق")
        continue

    builds = call("GET", f"/builds?filter[app]={app['id']}&sort=-version&limit=3")
    print(f"\n■ {label} ({app['attributes']['name']})")
    for b in builds.get("data", []):
        ba = b["attributes"]
        enc = ba.get("usesNonExemptEncryption")
        print(f"   نسخة {ba['version']} | {ba.get('processingState')}"
              f" | امتثال التصدير: {enc}"
              f" | منتهية: {ba.get('expired')}")
        if enc is None and ba.get("processingState") == "VALID" and not ba.get("expired"):
            res = call("PATCH", f"/builds/{b['id']}", {"data": {
                "type": "builds", "id": b["id"],
                "attributes": {"usesNonExemptEncryption": False},
            }})
            if "__error" in res:
                print(f"      ✗ {res['__error']} {res['__body'][:120]}")
            else:
                print("      ✓ حُدِّد الامتثال — النسخة صارت متاحة للمختبرين")

print("\nانتهى")
