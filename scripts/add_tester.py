"""إزالة أشخاص محدّدين بالاسم من حساب App Store Connect.

قاعدة السلامة: لا يُحذف أي سجل إلا إذا طابق بريده — حرفياً، بعد
توحيد حالة الأحرف — أحد الإيميلات في القائمة الثابتة أدناه.
فلاتر الخادم لا يُعتمد عليها إطلاقاً؛ المطابقة تتم محلياً.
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

# ——— القائمة الثابتة: لا يُحذف أي بريد خارجها ———
TARGETS = {
    "wauood2@gmail.com",
    "a.sahar6@icloud.com",
    "amshehri1998@hotmail.com",
    "ala_albal_11@hotmail.com",
    "makkah055@hotmail.com",
    "mansour_999@icloud.com",
}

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


def req(method, path):
    url = f"{API}{path}"
    r = urllib.request.Request(url, method=method)
    r.add_header("Authorization", f"Bearer {JWT}")
    try:
        with urllib.request.urlopen(r) as resp:
            raw = resp.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        print(f"    ✗ {method} {path} → {e.code}: {e.read().decode(errors='replace')[:200]}")
        return None


def wanted(email):
    """الحارس الوحيد للحذف."""
    return bool(email) and email.strip().lower() in TARGETS


def sweep(collection, label, email_of):
    rows = (req("GET", f"/{collection}?limit=200") or {}).get("data", [])
    hits = [r for r in rows if wanted(email_of(r))]
    print(f"\n{label}: {len(rows)} سجل، منها {len(hits)} مطابق للقائمة")
    for r in hits:
        em = email_of(r)
        print(f"  → حذف {em}  ({r['id']})")
        if req("DELETE", f"/{collection}/{r['id']}") is not None:
            print("     تم")
    skipped = {email_of(r).lower() for r in rows if email_of(r)} - TARGETS
    print(f"  (سُلّم {len(skipped)} سجل غير مطابق)")
    return [email_of(r).lower() for r in hits]


print("القائمة المطلوب حذفها:")
for t in sorted(TARGETS):
    print(f"  · {t}")

done = set()
done |= set(sweep("betaTesters", "المختبرون", lambda r: r["attributes"].get("email")))
done |= set(sweep("userInvitations", "الدعوات المعلّقة", lambda r: r["attributes"].get("email")))
done |= set(sweep("users", "أعضاء الفريق", lambda r: r["attributes"].get("username")))

missing = {t for t in TARGETS} - done
print("\n" + "=" * 50)
if missing:
    print("لم يُعثر على (ربما محذوف أصلاً):")
    for m in sorted(missing):
        print(f"  · {m}")
print("انتهى — لم يُمس أي بريد خارج القائمة")
