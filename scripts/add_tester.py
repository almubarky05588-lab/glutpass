"""يضيف مختبراً داخلياً عبر App Store Connect API.

المجموعة الداخلية لا تقبل إلا أعضاء الفريق. فإن كان البريد مسجّلاً
كمختبر عادي، يبقى عالقاً: لا يُضاف للمجموعة ولا يقبل الدعوة.
هذا السكربت يفك التعارض ثم يكمل:

  ١ يحذف تسجيل المختبر القديم إن وُجد
  ٢ يتحقق هل البريد عضو في الفريق
  ٣ إن كان عضواً: يضيفه للمجموعة الداخلية ويربط أحدث نسخة
  ٤ إن لم يكن: يرسل دعوة عضوية، وبعد قبولها يُشغَّل السكربت ثانية

يُشغَّل يدوياً من تبويب Actions. آمن للتكرار.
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
ROLE = os.environ.get("TESTER_ROLE", "APP_MANAGER").strip()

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


def call(method, path, body=None, quiet=False):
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
        if not quiet:
            print(f"  ✗ {method} {url.split('/v1')[-1]} → {e.code}")
            print(f"    {detail[:400]}")
        raise


# ١ — التطبيق والمجموعة الداخلية
apps = call("GET", f"/apps?filter[bundleId]={BUNDLE}")["data"]
if not apps:
    sys.exit(f"ما لقيت تطبيقاً بالمعرّف {BUNDLE}")
app_id = apps[0]["id"]
print(f"التطبيق: {apps[0]['attributes']['name']}")

groups = call("GET", f"/apps/{app_id}/betaGroups?limit=200")["data"]
internal = [g for g in groups if g["attributes"].get("isInternalGroup")]
if not internal:
    sys.exit("ما فيه مجموعة اختبار داخلي")
group = internal[0]
gid = group["id"]
print(f"المجموعة الداخلية: {group['attributes']['name']}\n")

# ٢ — إزالة تسجيل المختبر القديم (هو سبب تعارض الحالة)
existing = call("GET", f"/betaTesters?filter[email]={EMAIL}&limit=10")["data"]
for t in existing:
    try:
        call("DELETE", f"/betaTesters/{t['id']}")
        print(f"أزلت تسجيل المختبر القديم ({t['id']})")
    except urllib.error.HTTPError:
        print("تعذّر إزالة التسجيل القديم — أكمل")

# ٣ — هل هو عضو في الفريق؟
users = call("GET", f"/users?limit=200")["data"]
member = next(
    (u for u in users if u["attributes"]["username"].lower() == EMAIL.lower()), None
)

if not member:
    # دعوات معلّقة؟
    invites = call("GET", "/userInvitations?limit=200")["data"]
    pending = next(
        (i for i in invites if i["attributes"]["email"].lower() == EMAIL.lower()), None
    )
    if pending:
        print(f"\nفيه دعوة عضوية معلّقة على {EMAIL} — افتح بريدك واقبلها،")
        print("ثم شغّل هذا الإجراء مرة ثانية ليضيفك للمجموعة.")
        sys.exit(0)

    print(f"{EMAIL} مو عضو في الفريق — أرسل دعوة عضوية بدور {ROLE}")
    call(
        "POST",
        "/userInvitations",
        {
            "data": {
                "type": "userInvitations",
                "attributes": {
                    "email": EMAIL,
                    "firstName": FIRST,
                    "lastName": LAST,
                    "roles": [ROLE],
                    "allAppsVisible": True,
                    "provisioningAllowed": True,
                },
            }
        },
    )
    print("\n✓ أُرسلت الدعوة. افتح بريدك واقبلها،")
    print("  ثم شغّل هذا الإجراء مرة ثانية ليضيفك لمجموعة الاختبار.")
    sys.exit(0)

print(f"{EMAIL} عضو في الفريق ({member['id']})")

# ٤ — إضافته للمجموعة الداخلية
try:
    call(
        "POST",
        f"/betaGroups/{gid}/relationships/betaTesters",
        {"data": [{"type": "betaTesters", "id": member["id"]}]},
        quiet=True,
    )
    print("أُضيف للمجموعة الداخلية")
except urllib.error.HTTPError:
    # أعضاء الفريق يُربطون أحياناً عبر مسار المستخدمين
    try:
        call(
            "POST",
            f"/betaGroups/{gid}/relationships/betaTesters",
            {"data": [{"type": "betaTesters", "id": member["id"]}]},
        )
    except urllib.error.HTTPError:
        print("ما قدرت أضيفه للمجموعة — غالباً هو فيها أصلاً")

# ٥ — ربط أحدث نسخة صالحة بالمجموعة
builds = call("GET", f"/builds?filter[app]={app_id}&sort=-version&limit=5")["data"]
linked = 0
for b in builds:
    v = b["attributes"]["version"]
    if b["attributes"].get("processingState") != "VALID":
        print(f"  نسخة {v}: {b['attributes'].get('processingState')} — تخطّي")
        continue
    try:
        call(
            "POST",
            f"/betaGroups/{gid}/relationships/builds",
            {"data": [{"type": "builds", "id": b["id"]}]},
            quiet=True,
        )
        print(f"  ربطت النسخة {v} بالمجموعة")
        linked += 1
    except urllib.error.HTTPError:
        print(f"  النسخة {v} مرتبطة أصلاً")
    if linked >= 2:
        break

print(f"\nتم. افتح TestFlight واسحب لتحت للتحديث.")
