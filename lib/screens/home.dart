import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core.dart';
import '../ph.dart';
import '../promo.dart';
import '../ui.dart';
import 'category.dart';
import 'details.dart';
import 'search.dart';
import 'submit.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<CatalogData> _f;
  String _city = 'الكل';

  @override
  void initState() {
    super.initState();
    _f = CatalogData.load(_city);
  }

  void _reload() => setState(() => _f = CatalogData.load(_city));

  void _push(Widget w) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  void _cat(String key) => _push(
      CategoryScreen(kCats.firstWhere((c) => c.key == key), city: _city));

  void _citySheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (sctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(children: [
            Text('اختر المدينة', style: display(26)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: ['الكل', ...Cities.all]
                  .map((c) => SizedBox(
                        height: 42,
                        child: IntrinsicWidth(
                          child: PillChip(c, c == _city, () {
                            Navigator.pop(sctx);
                            _city = c;
                            _reload();
                          }),
                        ),
                      ))
                  .toList(),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext ctx) {
    final w = MediaQuery.of(ctx).size.width;
    final heroH = w * 1.5;
    return FutureBuilder<CatalogData>(
      future: _f,
      builder: (ctx, s) {
        final d = s.data;
        final wait = s.connectionState == ConnectionState.waiting;
        return HeroPage(
          heroHeight: heroH,
          onRefresh: () async {
            _reload();
            await _f.then((_) {}, onError: (_) {});
          },
          children: [
            _hero(heroH),
            const SizedBox(height: 10),
            _cats(w),
            const SizedBox(height: 32),
            if (wait)
              const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                      child: CircularProgressIndicator(color: cGreen)))
            else if (s.hasError)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Column(children: [
                  const Text('تعذّر الاتصال، تأكد من الإنترنت',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cGrey, fontSize: 14)),
                  TextButton(
                      onPressed: _reload, child: const Text('إعادة المحاولة')),
                ]),
              )
            else
              ..._body(d!),
          ],
        );
      },
    );
  }

  List<Widget> _body(CatalogData d) {
    final safe = d.safeDishes;
    final top = d.places.take(4).toList();
    final brands = d.places.where((p) => p.logo != null).take(6).toList();
    return [
      if (safe.isNotEmpty) ...[
        SectionHead('أطباق آمنة للسيلياك',
            onAll: () => _push(CategoryScreen(null, city: _city))),
        SizedBox(
          height: 296,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: safe.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, i) => DishCard(safe[i],
                width: 200, onTap: () => _push(DetailsScreen(safe[i].place))),
          ),
        ),
        const SizedBox(height: 20),
      ],
      const PromoBanner(),
      PhotoBanner('b_burger', 'برجر بخبز بدون جلوتين', 'شوف مين يقدّمه',
          onTap: () => _cat('burger')),
      const SizedBox(height: 18),
      SectionHead('الأكثر تصويتًا',
          onAll: () => _push(const SearchScreen())),
      if (top.isEmpty)
        Padding(
            padding: const EdgeInsets.fromLTRB(32, 8, 32, 32),
            child: Text(
                _city == 'الكل'
                    ? 'لا توجد أماكن بعد'
                    : 'لا توجد أماكن في $_city بعد',
                textAlign: TextAlign.center,
                style: const TextStyle(color: cGrey)))
      else ...[
        PlaceFeature(top.first, onTap: () => _push(DetailsScreen(top.first))),
        ...top.skip(1).map(
            (p) => PlaceRow(p, onTap: () => _push(DetailsScreen(p)))),
      ],
      const SizedBox(height: 14),
      PhotoBanner('b_grill', 'ستيك ومشويات', 'من الجمر لطاولتك',
          onTap: () => _cat('grill')),
      PhotoBanner('b_asian', 'المطبخ الآسيوي', 'نودلز أرز وأطباق مقلية',
          onTap: () => _cat('asian')),
      const SizedBox(height: 18),
      const SectionHead('كيف تقرأ مستوى الأمان'),
      _guide(),
      const SizedBox(height: 32),
      if (brands.isNotEmpty) ...[
        SectionHead('تصفّح حسب المطعم',
            onAll: () => _push(const SearchScreen())),
        _brands(brands),
        const SizedBox(height: 28),
      ],
      PhotoBanner('b_bakery', 'مخابز ومقاهي', 'حلا وقهوة على راحتك',
          ink: cDark, onTap: () => _cat('bakery')),
      _addPlace(),
      const SizedBox(height: 24),
    ];
  }

  Widget _hero(double h) {
    final top = MediaQuery.of(context).padding.top;
    return LeafHero(
      height: h,
      image: Image.asset(img('hero'), fit: BoxFit.cover),
      children: [
        Positioned(
          top: top + 6,
          left: 20,
          right: 20,
          child: Column(children: [
            Row(children: [
              const GlutMark(width: 25, color: Colors.white),
              const SizedBox(width: 10),
              const Text('GlutPass',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w600)),
              const Spacer(),
              IconButton(
                  tooltip: 'الإشعارات',
                  onPressed: () => shellTab.value = 3,
                  icon: const Icon(Ph.bell, color: Colors.white, size: 26)),
            ]),
            const SizedBox(height: 6),
            FittedBox(
                child: Text('وين ناكل اليوم؟',
                    style: display(46, color: Colors.white))),
            const SizedBox(height: 2),
            const Text('مطاعم وأطباق جرّبها مجتمع السيلياك قبلك',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 14)),
            const SizedBox(height: 14),
            Container(
              height: 56,
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(28)),
              child: Row(children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _push(const SearchScreen()),
                    child: const Row(children: [
                      SizedBox(width: 18),
                      Icon(Ph.magnifyingGlass, size: 22, color: cDark),
                      SizedBox(width: 10),
                      Flexible(
                        child: Text('ابحث عن مطعم أو طبق',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: cGrey, fontSize: 14)),
                      ),
                    ]),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _citySheet,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 14),
                    child: Row(children: [
                      const Icon(Ph.mapPin, size: 18, color: cGreen),
                      const SizedBox(width: 4),
                      Text(_city == 'الكل' ? 'كل المدن' : _city,
                          style: const TextStyle(
                              color: cGreen,
                              fontSize: 14,
                              fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _cats(double w) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          children: [
            for (var r = 0; r < 2; r++)
              Padding(
                padding: EdgeInsets.only(top: r * 14),
                child: Row(children: [
                  for (final c in kCats.skip(r * 4).take(4))
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _push(CategoryScreen(c, city: _city)),
                        child: Column(children: [
                          Image.asset(img('c_${c.key}'),
                              width: w * .21, height: w * .21),
                          const SizedBox(height: 2),
                          Text(c.label,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: cDark)),
                        ]),
                      ),
                    ),
                ]),
              ),
          ],
        ),
      );

  Widget _guide() {
    Widget one(String s, String title, String sub) {
      final f = Safety.of(s);
      return Row(children: [
        GlutMark(width: 36, color: f.fg, level: f.level),
        const SizedBox(width: 16),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: f.fg)),
            Text(sub, style: const TextStyle(fontSize: 12, color: cGrey)),
          ]),
        ),
      ]);
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: cTint, borderRadius: BorderRadius.circular(24)),
      child: Column(children: [
        one('SEPARATE_PREP', 'آمن للسيلياك', 'منطقة تحضير منفصلة'),
        const SizedBox(height: 18),
        one('SHARED_PREP', 'تحقّق قبل الطلب', 'تحضير مشترك واحتمال تلوث'),
        const SizedBox(height: 18),
        one('UNKNOWN', 'غير مؤكد', 'ما كفت التجارب، اسأل أولًا'),
      ]),
    );
  }

  Widget _brands(List<Place> ps) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: LayoutBuilder(builder: (_, box) {
          final w = (box.maxWidth - 28) / 3;
          return Wrap(
            spacing: 14,
            runSpacing: 14,
            children: ps
                .map((p) => GestureDetector(
                      onTap: () => _push(DetailsScreen(p)),
                      child: SizedBox(
                        width: w,
                        child: Column(children: [
                          PlaceAvatar(p, size: w),
                          const SizedBox(height: 6),
                          Text(p.nameAr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: cDark)),
                        ]),
                      ),
                    ))
                .toList(),
          );
        }),
      );

  Widget _addPlace() => GestureDetector(
        onTap: () => _push(const SubmitScreen()),
        child: Container(
          height: 230,
          margin: const EdgeInsets.symmetric(horizontal: 16),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24)),
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(img('share'),
                fit: BoxFit.cover, alignment: const Alignment(0, -.38)),
            const DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        stops: [
                  0,
                  .75
                ],
                        colors: [
                  Color(0xF5144D0D),
                  Color(0x00144D0D)
                ]))),
            PositionedDirectional(
              start: 18,
              end: 18,
              bottom: 18,
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('جرّبت مكان؟ ضيفه',
                            style: display(26, color: Colors.white)),
                        const Text('تجربتك تفيد غيرك',
                            style:
                                TextStyle(fontSize: 12, color: Colors.white)),
                      ]),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24)),
                  child: const Text('أضف مكان',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: cGreen)),
                ),
              ]),
            ),
          ]),
        ),
      );
}

/// أماكن وأطباق مدينة واحدة (أو الكل) — تُقرأ مرة وتُصفّى محلياً
class CatalogData {
  final List<Place> places;
  final List<DishHit> dishes;
  const CatalogData(this.places, this.dishes);

  List<DishHit> get safeDishes =>
      dishes.where((d) => d.dish.isSafe && d.dish.votes > 0).toList();

  static Future<CatalogData> load(String city) async {
    final c = Supabase.instance.client;
    var q = c.from('places').select(Place.cols).eq('status', 'published');
    if (city != 'الكل') q = q.eq('city', city);
    final r = await q.order('safety_votes_count', ascending: false);
    final places = (r as List)
        .map((e) => Place.fromMap(e as Map<String, dynamic>))
        .toList();
    final by = {for (final p in places) p.id: p};
    final hits = <DishHit>[];
    try {
      final d = await c
          .from('dishes')
          .select('place_id,${Dish.cols}')
          .eq('status', 'published')
          .order('safe_experience_pct', ascending: false, nullsFirst: false);
      for (final e in (d as List).cast<Map<String, dynamic>>()) {
        final p = by[e['place_id']];
        if (p != null) hits.add(DishHit(Dish.fromMap(e), p));
      }
    } catch (_) {
      // الأماكن تكفي لعرض الشاشة إن تعذّرت الأطباق
    }
    return CatalogData(places, hits);
  }
}
