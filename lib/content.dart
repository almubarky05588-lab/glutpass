import 'package:supabase_flutter/supabase_flutter.dart';
import 'legal.dart';

/// طبقة النصوص القابلة للتحرير من لوحة التحكم.
///
/// القاعدة الحاكمة: التطبيق يُشحن ومعه نسخة مدمجة كاملة.
/// ما يأتي من الخادم يستبدلها فقط عند نجاح الجلب.
/// إن فشلت الشبكة تبقى النسخة المدمجة — ولا يُعرض نص فارغ أبداً.
class Content {
  static const Map<String, String> _bundled = {
    'splash.tagline': 'دليلك الموثوق للحياة الخالية من الجلوتين',
    'onboarding.1.title': 'اكتشف الأماكن الآمنة',
    'onboarding.1.body':
        'دليل متكامل للمطاعم والأطباق الخالية من الجلوتين في مدن المملكة، '
        'مع توضيح مستوى الأمان لمرضى السيلياك قبل الطلب.',
    'onboarding.2.title': 'صوّت وساعد غيرك',
    'onboarding.2.body':
        'أضف الأماكن والأطباق التي جرّبتها وقيّمها، فتجربتك الصادقة هي '
        'مرجع يعتمد عليه مجتمع كامل من مرضى حساسية الجلوتين.',
    'auth.signup.celiac_label': 'أنا مصاب بحساسية القمح (السيلياك)',
    'safety.separate_prep.label': 'آمن للسيلياك',
    'safety.shared_prep.label': 'تحقّق قبل الطلب',
    'safety.unknown.label': 'تحقّق قبل الطلب',
    'safety.unverified.label': 'غير مؤكد — اسأل أولًا',
    'safety.low_sample_notice': 'تجارب قليلة — يحتاج تأكيد',
    'vote.question': 'هل كان آمناً عليك؟',
    'vote.option.safe': 'آمن تماماً، لا أعراض',
    'vote.option.mild': 'أعراض خفيفة',
    'vote.option.unsafe': 'غير آمن',
    'about.body':
        'GlutPass هو الدليل الأول في المملكة للأماكن والأطباق الخالية من '
        'الجلوتين. يبنيه المجتمع بالتجربة والتصويت، ليصبح الخروج للأكل '
        'تجربة آمنة ومطمئنة لكل مصابي حساسية القمح.',
    'legal.terms': 'شروط الاستخدام',
    'legal.privacy': 'سياسة الخصوصية',
    // ── التواصل — تُحرَّر من لوحة التحكم ──
    'contact.email': 'almubarky05588@gmail.com',
    'contact.whatsapp': '966559796917',
    'contact.body':
        'يسعدنا سماع ملاحظاتك واقتراحاتك، أو الإبلاغ عن معلومة غير دقيقة '
        'عن أي مكان.',
    // رقم التطبيق في آبل — يبقى فارغاً حتى يُنشر، وعندها يظهر زر التقييم
    'app.ios_id': '',
    // ── مصدر الخريطة — يُبدَّل من لوحة التحكم بلا بناء جديد ──
    'map.tile_url': 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    'map.attribution': '© OpenStreetMap',
  };

  static Map<String, String> _live = {};

  /// النص المطلوب — من الخادم إن توفّر، وإلا من النسخة المدمجة.
  static String t(String key) => _live[key] ?? _bundled[key] ?? legalBundled[key] ?? '';

  /// رابط بلاط الخريطة. نرفض أي قيمة لا تحمل {z} لأنها تكسر الخريطة،
  /// فنعود للمصدر المدمج بدل أن يرى المستخدم شاشة رمادية.
  static String get tileUrl {
    final u = t('map.tile_url').trim();
    return u.contains('{z}') ? u : _bundled['map.tile_url']!;
  }

  /// حقوق مزوّد الخريطة — إظهارها شرط في تراخيص المزوّدين جميعاً.
  static String get mapAttribution {
    final a = t('map.attribution').trim();
    return a.isEmpty ? _bundled['map.attribution']! : a;
  }

  /// يُستدعى عند إقلاع التطبيق. لا يرمي استثناءً أبداً.
  static Future<void> load() async {
    try {
      final rows = await Supabase.instance.client
          .from('content_values')
          .select('key,value,version')
          .eq('locale', 'ar')
          .eq('status', 'published')
          .order('version', ascending: true);
      final m = <String, String>{};
      for (final r in (rows as List)) {
        // الإصدار الأحدث يغلب لأن الترتيب تصاعدي
        m[r['key'] as String] = r['value'] as String;
      }
      if (m.isNotEmpty) _live = m;
    } catch (_) {
      // فشل الشبكة — نبقى على النسخة المدمجة
    }
  }
}
