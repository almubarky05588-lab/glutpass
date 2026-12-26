import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../content.dart';
import '../core.dart';
import '../ph.dart';
import '../ui.dart';
import 'vote.dart';

class Dish {
  final String id, nameAr, safety;
  final String? nameEn, imageUrl;
  final double? price, pct, rating;
  final int votes, ratingsCount;
  final bool rec;

  Dish.fromMap(Map<String, dynamic> m)
      : id = m['id'] as String,
        nameAr = m['name_ar'] as String,
        nameEn = m['name_en'] as String?,
        imageUrl = m['image_url'] as String?,
        safety = m['dish_safety_status'] as String,
        price = (m['price'] as num?)?.toDouble(),
        pct = (m['safe_experience_pct'] as num?)?.toDouble(),
        rating = (m['avg_rating'] as num?)?.toDouble(),
        votes = (m['safety_votes_count'] as num?)?.toInt() ?? 0,
        ratingsCount = (m['ratings_count'] as num?)?.toInt() ?? 0,
        rec = (m['is_recommended'] as bool?) ?? false;

  bool get isSafe => safety == 'SEPARATE_PREP';
  Safety get safe => Safety.of(safety);
  Color get fg => safe.fg;
  Color get bg => safe.bg;
  String get proof =>
      pct == null ? votesText(votes) : '${pct!.toStringAsFixed(0)}% بلا أعراض';
  bool get hasImage => imageUrl != null && imageUrl!.trim().isNotEmpty;

  static const cols = 'id,name_ar,name_en,image_url,price,dish_safety_status,'
      'safe_experience_pct,safety_votes_count,avg_rating,ratings_count,'
      'is_recommended';
}

/// طبق مع المطعم الذي يقدّمه
class DishHit {
  final Dish dish;
  final Place place;
  const DishHit(this.dish, this.place);
}

/// صورة الطبق المرفوعة، وإلا رسمة نوع الأكل.
/// لا نعرض شعار المطعم هنا لأنه يوحي بأنها صورة الطبق وهي ليست كذلك.
class DishThumb extends StatelessWidget {
  final Dish dish;
  final double size;
  final double radius;
  const DishThumb(this.dish, {super.key, this.size = 58, this.radius = 14});

  @override
  Widget build(BuildContext context) {
    Widget art() => catArt(catOf('${dish.nameAr} ${dish.nameEn ?? ''}'), size);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: cBorder)),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(radius)),
      child: dish.hasImage
          ? Image.network(dish.imageUrl!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => art())
          : art(),
    );
  }
}

/// كرت طبق بصورة كبيرة — للرئيسية والأقسام
class DishCard extends StatelessWidget {
  final DishHit hit;
  final double width;
  final VoidCallback onTap;
  const DishCard(this.hit, {super.key, required this.width, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final d = hit.dish;
    final photo = dishPhoto('${d.nameAr} ${d.nameEn ?? ''}');
    Widget art() => photo == null
        ? ColoredBox(
            color: cTint,
            child: Center(
                child: catArt(catOf('${d.nameAr} ${d.nameEn ?? ''}'), width)))
        : Image.asset(img(photo), fit: BoxFit.cover);
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              width: width,
              height: width,
              child: Stack(fit: StackFit.expand, children: [
                d.hasImage
                    ? Image.network(d.imageUrl!,
                        fit: BoxFit.cover, errorBuilder: (_, __, ___) => art())
                    : art(),
                if (!d.hasImage && photo != null)
                  const PositionedDirectional(
                      top: 10, end: 10, child: PhotoNote()),
                PositionedDirectional(
                    bottom: 10,
                    start: 10,
                    child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: width - 20),
                        child: SafetyTag(d.safe))),
              ]),
            ),
          ),
          const SizedBox(height: 9),
          Text(d.nameAr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600, color: cDark)),
          const SizedBox(height: 3),
          Row(children: [
            PlaceAvatar(hit.place, size: 22),
            const SizedBox(width: 6),
            Expanded(
              child: Text(hit.place.nameAr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: cGrey)),
            ),
          ]),
          const SizedBox(height: 3),
          Row(children: [
            if (d.price != null)
              Text('${d.price!.toStringAsFixed(0)} ريال',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, color: cDark)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(d.proof,
                  maxLines: 1,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: cGrey)),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// تجربة منشورة — تُقرأ من نافذة place_reviews الآمنة
class Review {
  final String id, name, exp;
  final String? comment, avatar, dishName;
  final int? stars;
  final bool celiac, mine;
  final DateTime? visited;

  Review.fromMap(Map<String, dynamic> m)
      : id = m['id'] as String,
        name = (m['reviewer_name'] as String?) ?? 'مستخدم',
        avatar = m['reviewer_avatar'] as String?,
        celiac = (m['reviewer_is_celiac'] as bool?) ?? false,
        mine = (m['is_mine'] as bool?) ?? false,
        exp = (m['safety_experience'] as String?) ?? '',
        stars = (m['star_rating'] as num?)?.toInt(),
        comment = m['comment'] as String?,
        dishName = m['dish_name'] as String?,
        visited = m['visited_at'] == null
            ? null
            : DateTime.tryParse(m['visited_at'] as String);

  bool get isSafe => exp == 'SAFE_NO_SYMPTOMS';
  bool get isMild => exp == 'MILD_SYMPTOMS';

  String get label => isSafe
      ? 'آمن — بلا أعراض'
      : isMild
          ? Content.t('vote.option.mild')
          : Content.t('vote.option.unsafe');

  Color get fg => isSafe
      ? cGreen
      : isMild
          ? cAmber
          : cRed;

  Color get bg => isSafe
      ? cSafeBg
      : isMild
          ? cAmberBg
          : cRedBg;

  IconData get icon => isSafe
      ? Ph.checkCircleFill
      : isMild
          ? Ph.warningFill
          : Ph.warningCircleFill;
}

class DetailsScreen extends StatefulWidget {
  final Place place;
  const DetailsScreen(this.place, {super.key});
  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  late Future<Map<String, dynamic>> _f;
  late Place _p;
  bool _saved = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _p = widget.place;
    _f = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final c = Supabase.instance.client;
    final row =
        await c.from('places').select(Place.cols).eq('id', _p.id).single();
    final extra = await c
        .from('places')
        .select('avg_rating,ratings_count,address,lat,lng')
        .eq('id', _p.id)
        .single();
    final d = await c
        .from('dishes')
        .select(Dish.cols)
        .eq('place_id', _p.id)
        .eq('status', 'published')
        .order('safety_votes_count', ascending: false);

    // التجارب — من النافذة الآمنة، ولا توقف الشاشة إن فشلت
    List<Review> reviews = [];
    try {
      final r = await c
          .from('place_reviews')
          .select()
          .eq('place_id', _p.id)
          .order('created_at', ascending: false)
          .limit(50);
      reviews = (r as List)
          .map((e) => Review.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (_) {}

    final u = c.auth.currentUser;
    if (u != null) {
      final s = await c
          .from('saved_places')
          .select('place_id')
          .eq('user_id', u.id)
          .eq('place_id', _p.id)
          .maybeSingle();
      _saved = s != null;
    }
    _p = Place.fromMap(row);
    return {
      'x': extra,
      'd': (d as List)
          .map((e) => Dish.fromMap(e as Map<String, dynamic>))
          .toList(),
      'r': reviews,
    };
  }

  void _refresh() => setState(() => _f = _load());

  Future<void> _toggleSave() async {
    final c = Supabase.instance.client;
    final u = c.auth.currentUser;
    if (u == null) {
      _snack('سجّل الدخول من تبويب «حسابي» أولاً');
      return;
    }
    try {
      if (_saved) {
        await c
            .from('saved_places')
            .delete()
            .eq('user_id', u.id)
            .eq('place_id', _p.id);
      } else {
        await c
            .from('saved_places')
            .insert({'user_id': u.id, 'place_id': _p.id});
      }
      setState(() => _saved = !_saved);
    } catch (e) {
      _snack('$e');
    }
  }

  // ─────────── البلاغ والحظر ───────────

  bool _signedIn() {
    if (Supabase.instance.client.auth.currentUser != null) return true;
    _snack('سجّل الدخول من تبويب «حسابي» أولاً');
    return false;
  }

  Future<T?> _choose<T>(String title, List<(IconData, String, T)> items) =>
      showModalBottomSheet<T>(
        context: context,
        backgroundColor: Colors.white,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (sctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: display(26)),
              const SizedBox(height: 8),
              for (final (ic, t, v) in items)
                ListTile(
                  leading: Icon(ic, color: cGreen, size: 24),
                  title: Text(t,
                      style: const TextStyle(fontSize: 15, color: cDark)),
                  onTap: () => Navigator.pop(sctx, v),
                ),
            ]),
          ),
        ),
      );

  Future<void> _reviewMenu(Review r) async {
    final v = await _choose('خيارات التجربة', const [
      (Ph.flag, 'الإبلاغ عن التجربة', 'report'),
      (Ph.prohibit, 'حظر صاحبها وإخفاء تجاربه', 'block'),
    ]);
    if (v == 'report') await _report('vote', r.id);
    if (v == 'block') await _block(r);
  }

  Future<void> _report(String type, String id) async {
    if (!_signedIn()) return;
    final reason = await _choose(
        type == 'place' ? 'وش المشكلة في المكان؟' : 'وش المشكلة في التجربة؟', [
      (Ph.warning, 'معلومة أمان غير صحيحة', 'معلومة أمان غير صحيحة'),
      if (type == 'place')
        (Ph.storefront, 'المكان مغلق أو بياناته خطأ', 'المكان مغلق أو بياناته خطأ'),
      (Ph.chatCircleText, 'إساءة أو كلام غير لائق', 'إساءة أو كلام غير لائق'),
      (Ph.xCircle, 'إعلان أو محتوى مزيّف', 'إعلان أو محتوى مزيّف'),
    ]);
    if (reason == null) return;
    final c = Supabase.instance.client;
    try {
      await c.from('reports').insert({
        'target_type': type,
        'target_id': id,
        'place_id': _p.id,
        'reason': reason,
        'reported_by': c.auth.currentUser!.id,
      });
      _snack('وصلنا بلاغك وبنراجعه، شكرًا لك', ok: true);
    } catch (_) {
      _snack('تعذّر إرسال البلاغ، حاول مرة ثانية');
    }
  }

  Future<void> _block(Review r) async {
    if (!_signedIn()) return;
    try {
      await Supabase.instance.client
          .rpc('block_reviewer', params: {'p_vote': r.id});
      _snack('ما عاد تظهر لك تجارب ${r.name}', ok: true);
      if (mounted) _refresh();
    } catch (_) {
      _snack('تعذّر الحظر، حاول مرة ثانية');
    }
  }

  void _snack(String t, {bool ok = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(t, style: const TextStyle(fontSize: 13)),
      backgroundColor: ok ? cGreen : cAmber,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _vote({Dish? dish}) async {
    final ok = await Navigator.push(context,
        MaterialPageRoute(builder: (_) => VoteScreen(_p, dish: dish)));
    if (ok == true && mounted) _refresh();
  }

  /// يفتح الاتجاهات في تطبيق الخرائط. الرابط عام ويعمل على iOS وأندرويد.
  Future<void> _directions(Map<String, dynamic> x) async {
    final lat = (x['lat'] as num?)?.toDouble();
    final lng = (x['lng'] as num?)?.toDouble();
    final addr = (x['address'] as String?)?.trim();

    Uri uri;
    if (lat != null && lng != null) {
      uri = Uri.parse(
          'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');
    } else if (addr != null && addr.isNotEmpty) {
      uri = Uri.parse('https://www.google.com/maps/search/?api=1&query='
          '${Uri.encodeComponent('$addr ${_p.nameAr}')}');
    } else {
      _snack('لم يُحدَّد موقع هذا المكان بعد');
      return;
    }
    try {
      final ok =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) _snack('تعذّر فتح تطبيق الخرائط');
    } catch (_) {
      _snack('تعذّر فتح تطبيق الخرائط');
    }
  }

  // ─────────── إضافة طبق ───────────

  /// رسائل الدالة add_dish مترجمة — الخادم يرمي رموزاً ثابتة
  String _dishError(String raw) {
    if (raw.contains('AUTH_REQUIRED')) {
      return 'سجّل الدخول من تبويب «حسابي» أولاً';
    }
    if (raw.contains('NAME_TOO_SHORT')) return 'اسم الطبق قصير جداً';
    if (raw.contains('NAME_TOO_LONG')) return 'اسم الطبق طويل جداً';
    if (raw.contains('PRICE_INVALID')) return 'السعر غير منطقي';
    if (raw.contains('IMAGE_INVALID')) return 'رابط الصورة غير صالح';
    if (raw.contains('BANNED_WORD')) return 'الاسم يحتوي كلمة غير مسموحة';
    if (raw.contains('DISH_EXISTS')) return 'هذا الطبق مضاف مسبقاً';
    if (raw.contains('PLACE_NOT_FOUND')) return 'المكان غير متاح';
    return 'تعذّر إضافة الطبق — حاول مرة أخرى';
  }

  void _addDishSheet() {
    if (Supabase.instance.client.auth.currentUser == null) {
      _snack('سجّل الدخول من تبويب «حسابي» أولاً');
      return;
    }
    final nameAr = TextEditingController();
    final nameEn = TextEditingController();
    final price = TextEditingController();
    bool busy = false;
    bool uploading = false;
    String? err;
    String? imageUrl;
    Uint8List? preview;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sctx) => StatefulBuilder(
        builder: (sctx, setS) {
          Future<void> pick(ImageSource src) async {
            final u = Supabase.instance.client.auth.currentUser;
            if (u == null) return;
            try {
              final x = await ImagePicker()
                  .pickImage(source: src, maxWidth: 900, imageQuality: 82);
              if (x == null) return;
              final bytes = await x.readAsBytes();
              if (bytes.lengthInBytes > 3 * 1024 * 1024) {
                setS(() => err = 'الصورة أكبر من ٣ ميجابايت');
                return;
              }
              setS(() {
                preview = bytes;
                uploading = true;
                err = null;
              });
              // نفس المسار المسموح للمستخدم في سياسات التخزين
              final path = 'submissions/${u.id}/dish_'
                  '${DateTime.now().millisecondsSinceEpoch}.jpg';
              await Supabase.instance.client.storage
                  .from('places')
                  .uploadBinary(path, bytes,
                      fileOptions: const FileOptions(
                          upsert: true, contentType: 'image/jpeg'));
              final url = Supabase.instance.client.storage
                  .from('places')
                  .getPublicUrl(path);
              setS(() {
                imageUrl = url;
                uploading = false;
              });
            } catch (e) {
              setS(() {
                uploading = false;
                preview = null;
                err = 'تعذّر رفع الصورة — حاول مرة أخرى';
              });
            }
          }

          void imageSheet() {
            showModalBottomSheet<void>(
              context: sctx,
              backgroundColor: Colors.white,
              shape: const RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(22))),
              builder: (ictx) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox(height: 10),
                  Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                          color: cBorder,
                          borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 14),
                  ListTile(
                    leading: const Icon(Ph.image,
                        color: cGreen),
                    title: const Text('اختيار من الصور',
                        style: TextStyle(fontSize: 14, color: cDark)),
                    onTap: () {
                      Navigator.pop(ictx);
                      pick(ImageSource.gallery);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Ph.camera,
                        color: cGreen),
                    title: const Text('التقاط صورة',
                        style: TextStyle(fontSize: 14, color: cDark)),
                    onTap: () {
                      Navigator.pop(ictx);
                      pick(ImageSource.camera);
                    },
                  ),
                  if (preview != null)
                    ListTile(
                      leading:
                          const Icon(Ph.trash, color: cAmber),
                      title: const Text('حذف الصورة',
                          style: TextStyle(fontSize: 14, color: cAmber)),
                      onTap: () {
                        Navigator.pop(ictx);
                        setS(() {
                          preview = null;
                          imageUrl = null;
                        });
                      },
                    ),
                  const SizedBox(height: 8),
                ]),
              ),
            );
          }

          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(sctx).viewInsets.bottom),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                          color: cBorder,
                          borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 18),
                  const Text('أضف طبقاً',
                      style: TextStyle(
                          fontFamily: 'Lalezar', height: 1.25, fontSize: 24,
                          fontWeight: FontWeight.w400,
                          color: cDark)),
                  const SizedBox(height: 5),
                  Text('إلى ${_p.nameAr}',
                      style: const TextStyle(fontSize: 12.5, color: cGrey)),
                  const SizedBox(height: 18),
                  // ── صورة الطبق ──
                  GestureDetector(
                    onTap: imageSheet,
                    child: Column(children: [
                      Stack(alignment: Alignment.center, children: [
                        Container(
                          width: 104,
                          height: 104,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: cTint,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: cBorder, width: 1.5),
                            image: preview == null
                                ? null
                                : DecorationImage(
                                    image: MemoryImage(preview!),
                                    fit: BoxFit.cover),
                          ),
                          child: preview == null
                              ? const Icon(Ph.camera,
                                  color: cGrey, size: 30)
                              : null,
                        ),
                        if (uploading)
                          Container(
                            width: 104,
                            height: 104,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                color: Colors.black.withValues(alpha: 0.35)),
                            child: const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2.4)),
                          ),
                      ]),
                      const SizedBox(height: 8),
                      Text(
                          preview == null
                              ? 'أضف صورة الطبق (اختياري)'
                              : uploading
                                  ? 'جارِ الرفع…'
                                  : 'اضغط لتغيير الصورة',
                          style:
                              const TextStyle(fontSize: 12, color: cGrey)),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  _sheetField(nameAr, 'اسم الطبق',
                      'مثال: برجر دجاج بخبز خالٍ من الجلوتين'),
                  const SizedBox(height: 12),
                  _sheetField(
                      nameEn, 'الاسم بالإنجليزية (اختياري)', 'GF Chicken Burger'),
                  const SizedBox(height: 12),
                  _sheetField(price, 'السعر بالريال (اختياري)', '45',
                      number: true),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: cAmberBg,
                        borderRadius: BorderRadius.circular(13)),
                    child: const Row(children: [
                      Icon(Ph.info, size: 15, color: cAmber),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                            'يُضاف الطبق بحالة «غير مؤكد»، ويتحدّد أمانه '
                            'من تصويت المجتمع لا من ادّعاء المُضيف.',
                            style: TextStyle(
                                color: cAmber, fontSize: 11.5, height: 1.6)),
                      ),
                    ]),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 12),
                    Text(err!,
                        textAlign: TextAlign.center,
                        style:
                            const TextStyle(color: cAmber, fontSize: 12.5)),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: (busy || uploading)
                          ? null
                          : () async {
                              setS(() {
                                busy = true;
                                err = null;
                              });
                              try {
                                await Supabase.instance.client
                                    .rpc('add_dish', params: {
                                  'p_place': _p.id,
                                  'p_name': nameAr.text,
                                  'p_name_en': nameEn.text,
                                  'p_price': price.text.trim().isEmpty
                                      ? null
                                      : num.tryParse(price.text.trim()),
                                  'p_image_url': imageUrl,
                                });
                                if (sctx.mounted) Navigator.pop(sctx);
                                _snack('أُضيف الطبق — شكراً لمساهمتك',
                                    ok: true);
                                _refresh();
                              } catch (e) {
                                setS(() {
                                  busy = false;
                                  err = _dishError('$e');
                                });
                              }
                            },
                      style: FilledButton.styleFrom(
                          backgroundColor: cGreen,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28))),
                      child: busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : Text(uploading ? 'انتظر رفع الصورة…' : 'إضافة الطبق',
                              style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                      onPressed: () => Navigator.pop(sctx),
                      child: const Text('إلغاء',
                          style: TextStyle(color: cGrey, fontSize: 13.5))),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sheetField(TextEditingController c, String label, String hint,
          {bool number = false}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(
                fontSize: 12.5, fontWeight: FontWeight.w700, color: cDark)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
              color: cTint, borderRadius: BorderRadius.circular(18)),
          child: TextField(
            controller: c,
            textAlign: TextAlign.start,
            keyboardType:
                number ? TextInputType.number : TextInputType.text,
            decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
                hintText: hint,
                hintStyle: const TextStyle(color: cGrey, fontSize: 12.5)),
            style: const TextStyle(fontSize: 14.5, color: cDark),
          ),
        ),
      ]);

  @override
  Widget build(BuildContext ctx) {
    return Scaffold(
      backgroundColor: cBg,
      body: FutureBuilder<Map<String, dynamic>>(
        future: _f,
        builder: (ctx, s) {
          if (s.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: cGreen));
          }
          final x = (s.data?['x'] ?? <String, dynamic>{})
              as Map<String, dynamic>;
          final dishes = (s.data?['d'] ?? <Dish>[]) as List<Dish>;
          final reviews = (s.data?['r'] ?? <Review>[]) as List<Review>;
          final rating = (x['avg_rating'] as num?)?.toDouble();
          final rc = (x['ratings_count'] as num?)?.toInt() ?? 0;

          if (s.hasError) {
            return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('تعذّر تحميل المكان',
                  style: TextStyle(color: cGrey, fontSize: 14)),
              TextButton(
                  onPressed: _refresh, child: const Text('إعادة المحاولة')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('رجوع')),
            ]));
          }

          final w = MediaQuery.of(ctx).size.width;
          return Column(children: [
            Expanded(
              child: HeroPage(heroHeight: w * .85, children: [
            _hero(ctx, x, w * .85),
            const SizedBox(height: 18),
            _notice(),
            const SizedBox(height: 14),
            _blocks(rating, rc),
            const SizedBox(height: 18),
            _tabs(dishes.length, reviews.length),
            const SizedBox(height: 18),
            if (_tab == 0) ..._dishesTab(dishes),
            if (_tab == 1) ..._reviewsTab(reviews),
            if (_tab == 2) ..._locationTab(x),
            const SizedBox(height: 24),
              ]),
            ),
            Container(
              decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: cBorder))),
              padding: EdgeInsets.fromLTRB(
                  16, 12, 16, 12 + MediaQuery.of(ctx).padding.bottom * .7),
              child: Row(children: [
                Expanded(
                  flex: 5,
                  child: FilledButton(
                      onPressed: () => _vote(),
                      style: FilledButton.styleFrom(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 10)),
                      child: const FittedBox(
                          child: Text('أضف تصويتك وتجربتك'))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: OutlinedButton(
                    onPressed: () => _directions(x),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: cGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size.fromHeight(56),
                        side: const BorderSide(color: cGreen, width: 1.5),
                        shape: const StadiumBorder()),
                    child: const FittedBox(
                      child: Row(children: [
                        Icon(Ph.navigationArrowFill, size: 19),
                        SizedBox(width: 6),
                        Text('الاتجاهات',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  // ─────────── الترويسة ───────────

  Widget _hero(BuildContext ctx, Map<String, dynamic> x, double h) {
    final addr = (x['address'] as String?)?.trim();
    final line = [_p.subtitle, if (addr != null && addr.isNotEmpty) addr]
        .where((e) => e.isNotEmpty)
        .join(' · ');
    return Column(children: [
      LeafHero(
        height: h,
        shade: true,
        image: Image.asset(img(placeScene(_p)), fit: BoxFit.cover),
        children: [
          Positioned(
            top: MediaQuery.of(ctx).padding.top + 4,
            left: 6,
            right: 6,
            child: Row(children: [
              IconButton(
                  tooltip: 'رجوع',
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Ph.arrowRight,
                      size: 26, color: Colors.white)),
              const Spacer(),
              const PhotoNote(),
              IconButton(
                tooltip: _saved ? 'إزالة من المحفوظة' : 'حفظ',
                onPressed: _toggleSave,
                icon: Icon(_saved ? Ph.bookmarkSimpleFill : Ph.bookmarkSimple,
                    size: 26, color: Colors.white),
              ),
              IconButton(
                tooltip: 'الإبلاغ عن المكان',
                onPressed: () => _report('place', _p.id),
                icon: const Icon(Ph.flag, size: 25, color: Colors.white),
              ),
            ]),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 20,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(23)),
                child: PlaceAvatar(_p, size: 82),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      GlutMark(width: 56, color: _p.badgeFg, level: _p.safe.level),
      const SizedBox(height: 8),
      Text(_p.badgeText,
          textAlign: TextAlign.center,
          style: display(21, color: _p.badgeFg)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Text(_p.nameAr,
            textAlign: TextAlign.center, style: display(36)),
      ),
      if (line.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 2, 28, 0),
          child: Text(line,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 14, color: cGrey, height: 1.6)),
        ),
    ]);
  }

  /// سطر يشرح المستوى بكلمات واضحة
  Widget _notice() {
    final (IconData ic, String t, String sub) = switch (_p.safety) {
      'SEPARATE_PREP' => (
          Ph.checkCircleFill,
          'منطقة تحضير منفصلة',
          'أكّد مع الفرع عند كل طلب، فقد تتغير طريقة التحضير.'
        ),
      'SHARED_PREP' => (
          Ph.warningFill,
          'قد يُحضَّر في منطقة مشتركة',
          'فيه احتمال تلوث متبادل، اسأل الفرع قبل الطلب.'
        ),
      _ => (
          Ph.info,
          'لم يؤكده المجتمع بعد',
          'ما كفت التجارب لتحديد مستوى الأمان، اسأل الفرع أولًا.'
        ),
    };
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: _p.badgeBg, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        Icon(ic, size: 24, color: _p.badgeFg),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _p.badgeFg)),
            Text(sub,
                style:
                    const TextStyle(fontSize: 12, color: cDark, height: 1.6)),
          ]),
        ),
      ]),
    );
  }

  Widget _blocks(double? rating, int rc) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
            color: cTint, borderRadius: BorderRadius.circular(20)),
        child: IntrinsicHeight(
          child: Row(children: [
            Expanded(
              child: Column(children: [
                const Text('التقييم العام',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: cDark)),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Ph.starFill, size: 15, color: cGold),
                  const SizedBox(width: 5),
                  Text(rating?.toStringAsFixed(1) ?? '—',
                      style: const TextStyle(
                          fontFamily: 'Lalezar', height: 1.25, fontSize: 22,
                          fontWeight: FontWeight.w400,
                          color: cDark)),
                ]),
                const SizedBox(height: 5),
                Text('$rc تقييم',
                    style: const TextStyle(fontSize: 11, color: cGrey)),
              ]),
            ),
            const VerticalDivider(
                width: 1, color: cBorder, indent: 6, endIndent: 6),
            Expanded(
              child: Column(children: [
                const Text('تجارب الأمان',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: cDark)),
                const SizedBox(height: 8),
                Text(
                    _p.pct == null
                        ? 'تجارب قليلة'
                        : '${_p.pct!.toStringAsFixed(0)}% بلا أعراض',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _p.badgeFg)),
                const SizedBox(height: 5),
                Text(votesText(_p.votes),
                    style: const TextStyle(fontSize: 11, color: cGrey)),
              ]),
            ),
          ]),
        ),
      );

  // ─────────── التبويبات ───────────

  Widget _tabs(int nd, int nr) {
    Widget seg(int i, String label) {
      final on = _tab == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tab = i),
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                border: Border(
                    bottom: BorderSide(
                        color: on ? cGreen : cBorder, width: on ? 3 : 1))),
            child: Text(label,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: on ? cGreen : cGrey)),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        seg(0, nd == 0 ? 'الأطباق' : 'الأطباق ($nd)'),
        seg(1, nr == 0 ? 'التقييمات' : 'التقييمات ($nr)'),
        seg(2, 'الموقع'),
      ]),
    );
  }

  // ─────────── تبويب الأطباق ───────────

  List<Widget> _dishesTab(List<Dish> dishes) {
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Row(children: [
          const Expanded(
            child: Text('أطباق موصى بها من المجتمع',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: cDark)),
          ),
          GestureDetector(
            onTap: _addDishSheet,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                  color: cSafeBg, borderRadius: BorderRadius.circular(14)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Ph.plus, size: 15, color: cGreen),
                SizedBox(width: 4),
                Text('أضف طبقاً',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: cGreen)),
              ]),
            ),
          ),
        ]),
      ),
      if (dishes.isEmpty)
        _empty(Ph.forkKnife,
            'لا توجد أطباق مسجّلة بعد — كن أول من يضيف طبقاً')
      else
        ...dishes.map(_dishCard),
    ];
  }

  Widget _dishCard(Dish d) => InkWell(
        onTap: () => _openDish(d),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Row(children: [
            DishThumb(d, size: 92, radius: 22),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.nameAr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: cDark)),
                    Text(
                        d.price == null
                            ? 'السعر غير مسجّل'
                            : '${d.price!.toStringAsFixed(0)} ريال',
                        style: const TextStyle(fontSize: 12, color: cGrey)),
                    const SizedBox(height: 7),
                    Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SafetyTag(d.safe),
                          Text(d.proof,
                              style: const TextStyle(
                                  fontSize: 12, color: cGrey)),
                        ]),
                  ]),
            ),
          ]),
        ),
      );

  /// ورقة تفاصيل الطبق — تفتح عند الضغط، ومنها يُقيَّم الطبق
  void _openDish(Dish d) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                    color: cBorder, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            if (d.hasImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.network(d.imageUrl!,
                    width: double.infinity,
                    height: 180,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                        height: 180,
                        alignment: Alignment.center,
                        color: cBg,
                        child: const Icon(Ph.forkKnife,
                            color: cGrey, size: 40))),
              )
            else
              DishThumb(d, size: 96, radius: 20),
            const SizedBox(height: 14),
            Text(d.nameAr,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontFamily: 'Lalezar', height: 1.25, fontSize: 25, fontWeight: FontWeight.w400, color: cDark)),
            if (d.nameEn != null && d.nameEn!.trim().isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(d.nameEn!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: cGrey)),
            ],
            const SizedBox(height: 4),
            Text(_p.nameAr,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: cGrey)),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                  color: d.bg, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                GlutMark(width: 17, color: d.fg, level: d.safe.level),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      d.isSafe
                          ? 'يُحضَّر في منطقة منفصلة — آمن للسيلياك'
                          : d.safety == 'SHARED_PREP'
                              ? 'قد يُحضَّر في منطقة مشتركة — تحقّق قبل الطلب'
                              : 'لم يؤكده المجتمع بعد — اسأل الفرع أولًا',
                      style: TextStyle(
                          color: d.fg,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          height: 1.5)),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                  color: cTint, borderRadius: BorderRadius.circular(14)),
              child: IntrinsicHeight(
                child: Row(children: [
                  _dishStat(
                      'السعر',
                      d.price == null
                          ? '—'
                          : '${d.price!.toStringAsFixed(0)} ريال'),
                  const VerticalDivider(width: 1, color: cBorder),
                  _dishStat(
                      'بلا أعراض',
                      d.pct == null
                          ? 'تجارب قليلة'
                          : '${d.pct!.toStringAsFixed(0)}%'),
                  const VerticalDivider(width: 1, color: cBorder),
                  _dishStat('التجارب', '${d.votes}'),
                ]),
              ),
            ),
            if (d.rating != null) ...[
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                ...List.generate(5, (i) {
                  final full = d.rating! >= i + 1;
                  return Icon(full ? Ph.starFill : Ph.star,
                      size: 18,
                      color: full ? cGold : cStar);
                }),
                const SizedBox(width: 8),
                Text('${d.rating!.toStringAsFixed(1)} · ${d.ratingsCount} تقييم',
                    style: const TextStyle(fontSize: 12, color: cGrey)),
              ]),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(sctx);
                  _vote(dish: d);
                },
                style: FilledButton.styleFrom(
                    backgroundColor: cGreen,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28))),
                child: const Text('قيّم هذا الطبق',
                    style:
                        TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
                onPressed: () => Navigator.pop(sctx),
                child: const Text('إغلاق',
                    style: TextStyle(color: cGrey, fontSize: 13.5))),
          ]),
        ),
      ),
    );
  }

  Widget _dishStat(String label, String val) => Expanded(
        child: Column(children: [
          Text(label, style: const TextStyle(fontSize: 11, color: cGrey)),
          const SizedBox(height: 5),
          Text(val,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: cDark)),
        ]),
      );

  // ─────────── تبويب التقييمات ───────────

  List<Widget> _reviewsTab(List<Review> rs) {
    if (rs.isEmpty) {
      return [
        _empty(Ph.chatCircleText,
            'لا توجد تجارب منشورة بعد — كن أول من يشارك تجربته')
      ];
    }
    return rs.map(_reviewCard).toList();
  }

  Widget _reviewCard(Review r) {
    final av = r.avatar;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cSafeBg,
              image: (av != null && av.trim().isNotEmpty)
                  ? DecorationImage(
                      image: NetworkImage(av), fit: BoxFit.cover)
                  : null,
            ),
            child: (av != null && av.trim().isNotEmpty)
                ? null
                : Text(r.name.characters.first,
                    style: const TextStyle(
                        color: cGreen,
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                      child: Text(r.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: cDark)),
                    ),
                    if (r.celiac) ...[
                      const SizedBox(width: 5),
                      const Icon(Ph.sealCheckFill, size: 13, color: cGreen),
                    ],
                  ]),
                  if (r.visited != null)
                    Text(_ago(r.visited!),
                        style:
                            const TextStyle(fontSize: 11, color: cGrey)),
                ]),
          ),
          if (r.stars != null)
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Ph.starFill, size: 13, color: cGold),
              const SizedBox(width: 3),
              Text('${r.stars}',
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: cDark)),
            ]),
          if (!r.mine)
            IconButton(
              tooltip: 'خيارات',
              visualDensity: VisualDensity.compact,
              onPressed: () => _reviewMenu(r),
              icon: const Icon(Ph.dotsThree, size: 24, color: cGrey),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
                color: r.bg, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(r.icon, size: 12, color: r.fg),
              const SizedBox(width: 4),
              Text(r.label,
                  style: TextStyle(
                      color: r.fg,
                      fontSize: 11,
                      fontWeight: FontWeight.w700)),
            ]),
          ),
          if (r.dishName != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text('· ${r.dishName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: cGrey)),
            ),
          ],
        ]),
        if (r.comment != null && r.comment!.trim().isNotEmpty) ...[
          const SizedBox(height: 9),
          Text(r.comment!.trim(),
              textAlign: TextAlign.start,
              style: const TextStyle(
                  fontSize: 13, color: cDark, height: 1.65)),
        ],
      ]),
    );
  }

  String _ago(DateTime d) {
    final n = DateTime.now().difference(d).inDays;
    if (n <= 0) return 'اليوم';
    if (n == 1) return 'أمس';
    if (n < 30) return 'قبل $n يوماً';
    final m = (n / 30).floor();
    if (m < 12) return m == 1 ? 'قبل شهر' : 'قبل $m أشهر';
    final y = (m / 12).floor();
    return y == 1 ? 'قبل سنة' : 'قبل $y سنوات';
  }

  // ─────────── تبويب الموقع ───────────

  List<Widget> _locationTab(Map<String, dynamic> x) {
    final addr = (x['address'] as String?)?.trim();
    final hasPin = x['lat'] != null && x['lng'] != null;
    return [
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Ph.mapPin, size: 18, color: cGreen),
            const SizedBox(width: 8),
            const Text('العنوان',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: cDark)),
          ]),
          const SizedBox(height: 8),
          Text(
              (addr != null && addr.isNotEmpty)
                  ? addr
                  : (_p.branch ?? 'لم يُسجَّل عنوان لهذا المكان بعد'),
              textAlign: TextAlign.start,
              style: const TextStyle(
                  fontSize: 13.5, color: cDark, height: 1.7)),
          if (!hasPin) ...[
            const SizedBox(height: 10),
            const Text('لم يُحدَّد موقع دقيق — سيفتح البحث بالاسم والعنوان',
                style: TextStyle(fontSize: 11.5, color: cGrey)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () => _directions(x),
              icon: const Icon(Ph.navigationArrow, size: 19),
              label: const Text('الاتجاهات',
                  style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                  foregroundColor: cGreen,
                  side: const BorderSide(color: cGreen, width: 1.4),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28))),
            ),
          ),
        ]),
      ),
    ];
  }

  Widget _empty(IconData ic, String t) => Padding(
        padding: const EdgeInsets.fromLTRB(40, 24, 40, 10),
        child: Column(children: [
          Icon(ic, size: 34, color: cGrey),
          const SizedBox(height: 12),
          Text(t,
              textAlign: TextAlign.center,
              style: const TextStyle(color: cGrey, fontSize: 13, height: 1.6)),
        ]),
      );
}
