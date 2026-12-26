import 'package:flutter/material.dart';
import '../core.dart';
import '../ph.dart';
import '../ui.dart';
import 'details.dart';
import 'home.dart';

/// قسم أكل واحد، أو كل الأطباق الآمنة حين يكون [cat] فارغاً
class CategoryScreen extends StatefulWidget {
  final Cat? cat;
  final String city;
  const CategoryScreen(this.cat, {super.key, this.city = 'الكل'});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  late Future<CatalogData> _f = CatalogData.load(widget.city);
  bool _safe = false;

  void _open(Place p) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => DetailsScreen(p)));

  @override
  Widget build(BuildContext ctx) {
    final cat = widget.cat;
    final w = MediaQuery.of(ctx).size.width;
    final h = w * .85;
    final wide = cat == null || cat.banner.startsWith('b_');
    return Scaffold(
      backgroundColor: cBg,
      body: HeroPage(heroHeight: h, children: [
        LeafHero(
          height: h,
          shade: true,
          image: Image.asset(img(cat?.banner ?? 'share'),
              fit: BoxFit.cover,
              alignment: cat == null
                  ? Alignment.topCenter
                  : wide
                      ? Alignment.centerLeft
                      : Alignment.center),
          children: [
            PositionedDirectional(
              start: 6,
              top: MediaQuery.of(ctx).padding.top + 4,
              child: IconButton(
                  tooltip: 'رجوع',
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Ph.arrowRight,
                      size: 26, color: Colors.white)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(cat?.label ?? 'أطباق آمنة للسيلياك',
            textAlign: TextAlign.center, style: display(cat == null ? 34 : 44)),
        const SizedBox(height: 10),
        if (cat != null)
          SizedBox(
            height: 38,
            child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  PillChip('الكل', !_safe, () => setState(() => _safe = false)),
                  const SizedBox(width: 8),
                  PillChip('آمن للسيلياك', _safe,
                      () => setState(() => _safe = true)),
                ]),
          ),
        const SizedBox(height: 20),
        FutureBuilder<CatalogData>(
          future: _f,
          builder: (_, s) {
            if (s.connectionState == ConnectionState.waiting) {
              return const Padding(
                  padding: EdgeInsets.all(50),
                  child: Center(
                      child: CircularProgressIndicator(color: cGreen)));
            }
            if (s.hasError) {
              return Center(
                  child: TextButton(
                      onPressed: () => setState(
                          () => _f = CatalogData.load(widget.city)),
                      child: const Text('تعذّر الاتصال، اضغط للمحاولة')));
            }
            return _content(s.data!, w);
          },
        ),
      ]),
    );
  }

  Widget _content(CatalogData d, double w) {
    final cat = widget.cat;
    final dishes = cat == null
        ? d.safeDishes
        : d.dishes
            .where((x) =>
                cat.hit(
                    '${x.dish.nameAr} ${x.dish.nameEn ?? ''}'.toLowerCase(),
                    null) &&
                (!_safe || x.dish.isSafe))
            .toList();
    final places = cat == null
        ? <Place>[]
        : d.places
            .where((p) =>
                (cat.hit(p.searchText, p.type) ||
                    dishes.any((x) => x.place.id == p.id)) &&
                (!_safe || p.isSafe))
            .toList();
    if (dishes.isEmpty && places.isEmpty) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(40, 30, 40, 60),
        child: Text('ما فيه أماكن في هذا القسم حتى الآن',
            textAlign: TextAlign.center,
            style: TextStyle(color: cGrey, fontSize: 14)),
      );
    }
    final cw = (w - 32 - 14) / 2;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (dishes.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          child: Wrap(
              spacing: 14,
              runSpacing: 22,
              children: dishes
                  .map((x) =>
                      DishCard(x, width: cw, onTap: () => _open(x.place)))
                  .toList()),
        ),
      if (places.isNotEmpty) ...[
        SectionHead('أماكن في قسم ${cat!.label}'),
        ...places.map((p) => PlaceRow(p, onTap: () => _open(p))),
      ],
      SizedBox(height: MediaQuery.of(context).padding.bottom + 20),
    ]);
  }
}
