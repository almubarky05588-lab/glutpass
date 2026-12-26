"""إرسال دعوات TestFlight مباشرة للمختبر في التطبيقات السبعة.

إرسال فقط — لا حذف ولا تعديل.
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

# بالترتيب: برونز أولاً
ORDER = [
    ("برونز", ["sa.almubarky.bronz", "برونز"]),
    ("وصل", ["wassl", "وصل"]),
    ("فناء", ["fenaa", "فناء"]),
    ("البيان", ["sa.almubarky.albayan", "البيان"]),
    ("ساعد", ["sa.almubarky.saed"]),
    ("قطعة سيارتك", ["sa.almubarky.qitaat"]),
    ("GlutPass", ["com.glutpass.glutpass"]),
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
                "__body": e.read().decode(errors="replace")[:220]}


tid = None
for t in call("GET", "/betaTesters?limit=200").get("data", []):
    if (t["attributes"].get("email") or "").lower() == EMAIL:
        tid = t["id"]
if not tid:
    sys.exit(f"ما لقيت تسجيل مختبر لـ {EMAIL}")
print(f"المختبر: {tid}\n")

apps = call("GET", "/apps?limit=200").get("data", [])

for label, keys in ORDER:
    match = None
    for a in apps:
        hay = f"{a['attributes']['name']} {a['attributes']['bundleId']}".lower()
        if any(k.lower() in hay for k in keys):
            match = a
            break
    if not match:
        print(f"■ {label}: ما لقيت التطبيق")
        continue

    res = call("POST", "/betaTesterInvitations", {"data": {
        "type": "betaTesterInvitations",
        "relationships": {
            "app": {"data": {"type": "apps", "id": match["id"]}},
            "betaTester": {"data": {"type": "betaTesters", "id": tid}},
        },
    }})
    if "__error" in res:
        print(f"■ {label} ({match['attributes']['name']}): ✗{res['__error']} {res['__body'][:150]}")
    else:
        print(f"■ {label} ({match['attributes']['name']}): ✓ أُرسلت الدعوة")

print(f"\nانتهى — افحص بريد {EMAIL}")
