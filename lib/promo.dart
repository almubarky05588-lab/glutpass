import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'content.dart';
import 'core.dart';
import 'ph.dart';
import 'screens/details.dart';
import 'ui.dart';

/// مساحة إعلانية شاغرة تدعو أصحاب المتاجر للإعلان — نصوصها من لوحة التحكم
class _Slot {
  final String image;
  final int n;
  final Color ink;
  const _Slot(this.image, this.n, [this.ink = Colors.white]);
  String get title => Content.t('ads.$n.title');
  String get sub => Content.t('ads.$n.sub');
}

List<_Slot> get _slots => Content.on('ads.show')
    ? const [
        _Slot('b_ad_store', 1),
        _Slot('b_ad_product', 2, cDark),
        _Slot('b_burger', 3),
      ]
    : const [];

/// الشريط الإعلاني المتحرك أعلى الشاشة الرئيسية.
/// إعلانات لوحة التحكم النشطة أولًا، ثم المساحات الشاغرة.
/// يقرأ من جدول banners — وسياسات الحماية تُظهر النشط ضمن فترته فقط.
class PromoBanner extends StatefulWidget {
  const PromoBanner({super.key});
  @override
  State<PromoBanner> createState() => _PromoBannerState();
}

class _PromoBannerState extends State<PromoBanner> {
  final _pc = PageController();
  List<Map<String, dynamic>> _b = [];
  int _i = 0;
  Timer? _timer;

  int get _n => _b.length + _slots.length;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pc.hasClients || _n < 2) return;
      _pc.animateToPage((_i + 1) % _n,
          duration: const Duration(milliseconds: 420), curve: Curves.easeOut);
    });
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Supabase.instance.client
          .from('banners')
          .select('id,title_ar,image_url,place_id,link_type,link_value')
          .order('sort_order', ascending: true);
      if (!mounted) return;
      setState(() => _b = (r as List).cast<Map<String, dynamic>>());
      if (_b.isNotEmpty) _track(0);
    } catch (_) {
      // فشل شبكة — تبقى المساحات الشاغرة ظاهرة
    }
  }

  final _seen = <String>{};

  /// عدّاد الظهور (مرة لكل فتح) والنقرات — يظهر في لوحة التحكم
  void _track(int i, {bool click = false}) {
    if (i >= _b.length) return;
    final id = _b[i]['id'] as String;
    if (!click && !_seen.add(id)) return;
    Supabase.instance.client
        .rpc('track_banner', params: {'p_id': id, 'p_click': click})
        .then((_) {}, onError: (_) {});
  }

  Future<void> _tap(int i) async {
    _track(i, click: true);
    final b = _b[i];
    final v = b['link_value'] as String?;
    if (b['link_type'] == 'url' && v != null && v.startsWith('https://')) {
      try {
        await launchUrl(Uri.parse(v), mode: LaunchMode.externalApplication);
      } catch (_) {}
      return;
    }
    if (b['link_type'] == 'place') await _open(b['place_id'] as String?);
  }

  Future<void> _open(String? placeId) async {
    if (placeId == null) return;
    try {
      final row = await Supabase.instance.client
          .from('places')
          .select(Place.cols)
          .eq('id', placeId)
          .single();
      if (!mounted) return;
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => DetailsScreen(Place.fromMap(row))));
    } catch (_) {}
  }

  Future<void> _advertise() async {
    final wa = Content.t('contact.whatsapp').replaceAll(RegExp(r'[^0-9]'), '');
    final mail = Content.t('contact.email').trim();
    final msg = Content.t('ads.message');
    final uri = wa.isNotEmpty
        ? Uri.parse('https://wa.me/$wa?text=${Uri.encodeComponent(msg)}')
        : Uri.parse('mailto:$mail?subject=${Uri.encodeComponent(msg)}');
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر فتح المحادثة')));
    }
  }

  Widget _slot(_Slot a) => GestureDetector(
        onTap: _advertise,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(fit: StackFit.expand, children: [
            appImg(a.image),
            PositionedDirectional(
              start: 18,
              top: 0,
              bottom: 0,
              width: 186,
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(a.title, style: display(25, color: a.ink))),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(a.sub,
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: a.ink)),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Ph.whatsappLogo, size: 17, color: cGreen),
                        const SizedBox(width: 6),
                        Text(Content.t('ads.button'),
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: cGreen)),
                      ]),
                    ),
                  ]),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_n == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 32),
      child: Column(children: [
      SizedBox(
        height: 135,
        child: PageView.builder(
          controller: _pc,
          itemCount: _n,
          onPageChanged: (i) {
            setState(() => _i = i);
            _track(i);
          },
          itemBuilder: (_, i) {
            if (i >= _b.length) {
              return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _slot(_slots[i - _b.length]));
            }
            final b = _b[i];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GestureDetector(
                onTap: () => _tap(i),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.network(
                    b['image_url'] as String,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    loadingBuilder: (_, child, p) =>
                        p == null ? child : Container(color: cBorder),
                    errorBuilder: (_, __, ___) => Container(
                      color: cGreen,
                      alignment: Alignment.center,
                      child: Text(b['title_ar'] as String? ?? '',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      if (_n > 1) ...[
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _n,
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _i ? 16 : 6,
              height: 6,
              decoration: BoxDecoration(
                  color: i == _i ? cGreen : cBorder,
                  borderRadius: BorderRadius.circular(3)),
            ),
          ),
        ),
      ],
    ]));
  }
}
