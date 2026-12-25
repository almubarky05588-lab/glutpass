"""يضيف مختبراً إلى مجموعة الاختبار الداخلي عبر App Store Connect API.

يستخدم نفس مفتاح API المستعمل في رفع النسخ، فلا يحتاج دخولاً يدوياً
ولا رمز تحقق. يُشغَّل يدوياً من تبويب Actions.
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
BUNDLE = os.environ.get("BUNDLE_ID", "com.glutpass.glutpass")
EMAIL = os.environ["TESTER_EMAIL"].strip()
FIRST = os.environ.get("TESTER_FIRST", "Tester").strip()
LAST = os.environ.get("TESTER_LAST", "Internal").strip()


def token() -> str:
    key = os.environ["ASC_KEY_P8"]
    return jwt.encode(
        {
            "iss": os.environ["ASC_ISSUER_ID"],
            "exp": int(time.time()) + 1200,
            "aud": "appstoreconnect-v1",
        },
        key,
        algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"},
    )


JWT = token()


def call(method: str, path: str, body=None):
    url = path if path.startswith("http") else f"{API}{path}"
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", f"Bearer {JWT}")
    if data:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")
        print(f"فشل {method} {url}\n{e.code}: {detail}")
        raise


# ١ — التطبيق
apps = call("GET", f"/apps?filter[bundleId]={BUNDLE}")["data"]
if not apps:
    sys.exit(f"ما لقيت تطبيقاً بالمعرّف {BUNDLE}")
app_id = apps[0]["id"]
print(f"التطبيق: {apps[0]['attributes']['name']} ({app_id})")

# ٢ — مجموعات الاختبار
groups = call("GET", f"/apps/{app_id}/betaGroups?limit=200")["data"]
for g in groups:
    a = g["attributes"]
    print(f"  مجموعة: {a['name']} — داخلية: {a.get('isInternalGroup')}")

internal = [g for g in groups if g["attributes"].get("isInternalGroup")]
if not internal:
    sys.exit("ما فيه مجموعة اختبار داخلي — أنشئها من App Store Connect أولاً")
group = internal[0]
gid = group["id"]
print(f"\nالمجموعة المختارة: {group['attributes']['name']}")

# ٣ — هل المختبر موجود؟
found = call("GET", f"/betaTesters?filter[email]={EMAIL}&limit=10")["data"]

if found:
    tester_id = found[0]["id"]
    print(f"المختبر موجود مسبقاً ({tester_id}) — أضيفه للمجموعة")
    call(
        "POST",
        f"/betaGroups/{gid}/relationships/betaTesters",
        {"data": [{"type": "betaTesters", "id": tester_id}]},
    )
else:
    print("المختبر غير موجود — أنشئه وأضيفه")
    call(
        "POST",
        "/betaTesters",
        {
            "data": {
                "type": "betaTesters",
                "attributes": {
                    "email": EMAIL,
                    "firstName": FIRST,
                    "lastName": LAST,
                },
                "relationships": {
                    "betaGroups": {"data": [{"type": "betaGroups", "id": gid}]}
                },
            }
        },
    )

# ٤ — ربط أحدث نسخة بالمجموعة حتى تظهر فوراً
builds = call(
    "GET",
    f"/builds?filter[app]={app_id}&sort=-version&limit=3",
)["data"]
for b in builds:
    v = b["attributes"]["version"]
    state = b["attributes"].get("processingState")
    print(f"  نسخة {v} — الحالة: {state}")
    if state != "VALID":
        continue
    try:
        call(
            "POST",
            f"/betaGroups/{gid}/relationships/builds",
            {"data": [{"type": "builds", "id": b["id"]}]},
        )
        print(f"  ربطت النسخة {v} بالمجموعة")
    except urllib.error.HTTPError:
        print(f"  النسخة {v} مرتبطة أصلاً أو تعذّر ربطها")

print(f"\nتم. {EMAIL} صار في مجموعة «{group['attributes']['name']}».")
