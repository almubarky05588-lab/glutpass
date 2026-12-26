import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'content.dart';
import 'core.dart';
import 'ph.dart';

/// تبويب الهيكل الحالي — يغيّره أي مكان في التطبيق (مثل جرس الرئيسية)
final shellTab = ValueNotifier<int>(0);

const kDisplay = 'Lalezar';

TextStyle display(double size, {Color color = cDark}) => TextStyle(
    fontFamily: kDisplay,
    fontSize: size,
    fontWeight: FontWeight.w400,
    color: color,
    height: 1.25);

String img(String n) => 'assets/img/$n.jpg';

/// صورة من لوحة التحكم إن رُفعت، وإلا المدمجة في التطبيق
Widget appImg(String n,
    {BoxFit fit = BoxFit.cover,
    AlignmentGeometry alignment = Alignment.center,
    double? width,
    double? height}) {
  Widget local() => Image.asset(img(n),
      fit: fit, alignment: alignment, width: width, height: height);
  final u = Content.t('img.$n').trim();
  if (!u.startsWith('https://')) return local();
  return Image.network(u,
      fit: fit,
      alignment: alignment,
      width: width,
      height: height,
      errorBuilder: (_, __, ___) => local());
}

/// عدد التجارب بصيغة عربية سليمة
String votesText(int n) {
  if (n <= 0) return 'بلا تجارب بعد';
  if (n == 1) return 'تجربة واحدة';
  if (n == 2) return 'تجربتان';
  if (n <= 10) return '$n تجارب';
  return '$n تجربة';
}

// ─────────── الورقة: الشعار ومقياس الأمان ───────────

/// شعار GlutPass مرسوماً بالمسارات. [level] عدد الورقات الممتلئة من الأسفل:
/// ٤ تحضير منفصل · ٢ تحضير مشترك · ٠ لم يؤكده المجتمع بعد.
class GlutMark extends StatelessWidget {
  final double width;
  final Color color;
  final int level;
  const GlutMark(
      {super.key, this.width = 110, this.color = cLeaf, this.level = 4});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * 600.0 / 480.0,
        child: CustomPaint(painter: _MarkPainter(color, level)),
      );
}

class _MarkPainter extends CustomPainter {
  final Color color;
  final int level;
  const _MarkPainter(this.color, this.level);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 480.0, size.height / 600.0);
    for (int i = 0; i < 4; i++) {
      final o = 116.0 * i;
      final p = Path()
        ..moveTo(0, o)
        ..cubicTo(113.333, o + 10.6667, 193.333, o + 44, 240, o + 100)
        ..cubicTo(286.667, o + 44, 366.667, o + 10.6667, 480, o);
      if (i < 3) {
        p
          ..lineTo(480, o + 92)
          ..cubicTo(366.667, o + 102.667, 286.667, o + 136, 240, o + 192)
          ..cubicTo(193.333, o + 136, 113.333, o + 102.667, 0, o + 92);
      } else {
        p
          ..lineTo(480, 404)
          ..cubicTo(480, 544, 374, 600, 240, 600)
          ..cubicTo(106, 600, 0, 544, 0, 404);
      }
      p.close();
      canvas.drawPath(
          p,
          Paint()
            ..color = i >= 4 - level ? color : color.withValues(alpha: 0.24)
            ..isAntiAlias = true);
    }
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) =>
      old.color != color || old.level != level;
}

/// يقصّ أسفل الصورة بنفس انحناءة ورقة الشعار
class LeafClipper extends CustomClipper<Path> {
  final double depth;
  const LeafClipper(this.depth);

  @override
  Path getClip(Size s) {
    final y = s.height - depth;
    final w = s.width;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, y)
      ..cubicTo(w * .764, y + depth * .107, w * .597, y + depth * .44, w / 2,
          y + depth)
      ..cubicTo(
          w * .403, y + depth * .44, w * .236, y + depth * .107, 0, y)
      ..close();
  }

  @override
  bool shouldReclip(covariant LeafClipper old) => old.depth != depth;
}

/// واجهة تصويرية بحافة الورقة
class LeafHero extends StatelessWidget {
  final double height;
  final Widget image;
  final List<Widget> children;
  final bool shade;
  const LeafHero(
      {super.key,
      required this.height,
      required this.image,
      this.children = const [],
      this.shade = false});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(children: [
          Positioned.fill(
            child: ClipPath(
              clipper: LeafClipper(MediaQuery.of(context).size.width * .16),
              child: Stack(fit: StackFit.expand, children: [
                image,
                if (shade)
                  const DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment(0, -.35),
                            colors: [Color(0x99000000), Color(0x00000000)])),
                  ),
              ]),
            ),
          ),
          ...children,
        ]),
      );
}

/// صفحة تبدأ بصورة خلف شريط الحالة: أيقونات الشريط بيضاء فوق الصورة،
/// وبعد تجاوزها يظهر شريط أبيض وتصير الأيقونات داكنة.
class HeroPage extends StatefulWidget {
  final double heroHeight;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  const HeroPage(
      {super.key,
      required this.heroHeight,
      required this.children,
      this.onRefresh});

  @override
  State<HeroPage> createState() => _HeroPageState();
}

class _HeroPageState extends State<HeroPage> {
  bool _past = false;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    Widget list = ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: widget.children);
    if (widget.onRefresh != null) {
      list = RefreshIndicator(
          color: cGreen, onRefresh: widget.onRefresh!, child: list);
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _past ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Stack(children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.axis != Axis.vertical || n.depth != 0) return false;
            final p = n.metrics.pixels > widget.heroHeight - top - 60;
            if (p != _past) setState(() => _past = p);
            return false;
          },
          child: list,
        ),
        if (_past)
          Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: top,
              child: const ColoredBox(color: Colors.white)),
      ]),
    );
  }
}

// ─────────── التصنيفات والصور ───────────

class Cat {
  final String key, banner;
  final List<String> words;
  final String? type;
  const Cat(this.key, this.banner, this.words, {this.type});

  String get label => Content.t('cat.$key');

  bool hit(String text, String? placeType) =>
      (type != null && placeType == type) || words.any(text.contains);
}

const kCats = <Cat>[
  Cat('burger', 'b_burger', ['برجر', 'برغر', 'burger', 'شاك', 'هرفي', 'ماكدونالدز']),
  Cat('asian', 'b_asian',
      ['آسيوي', 'اسيوي', 'نودلز', 'سوشي', 'صيني', 'أرز مقلي', 'asian', 'noodle', 'sushi']),
  Cat('grill', 'b_grill',
      ['مشوي', 'مشاوي', 'ستيك', 'كباب', 'أرمني', 'لحم', 'steak', 'grill']),
  Cat('pizza', 'b_pizza', ['بيتزا', 'pizza', 'سيزر', 'إيطالي']),
  Cat('shawarma', 'd_shawarma', ['شاورما', 'shawarma']),
  Cat('saudi', 'd_bukhari',
      ['بخاري', 'كبسة', 'مندي', 'بروست', 'البيك', 'شعبي', 'سعودي', 'دجاج']),
  Cat('bakery', 'b_bakery', ['مخبز', 'مخابز', 'خبز', 'كيك', 'bakery'],
      type: 'bakery'),
  Cat('coffee', 'b_bakery', ['مقهى', 'كافيه', 'قهوة', 'coffee', 'cafe'],
      type: 'cafe'),
];

Cat? catOf(String text, [String? placeType]) {
  final t = text.toLowerCase();
  for (final c in kCats) {
    if (c.hit(t, placeType)) return c;
  }
  return null;
}

/// صورة توضيحية قريبة من اسم الطبق — لا تُعرض إلا ومعها وسم «صورة توضيحية»
String? dishPhoto(String name) {
  final n = name.toLowerCase();
  const map = <String, List<String>>{
    'd_friedrice': ['أرز مقلي', 'fried rice'],
    'd_noodles': ['نودلز', 'noodle'],
    'd_lemonchicken': ['بالليمون'],
    'd_steak': ['ستيك', 'steak', 'بدون خبز'],
    'd_gfburger': ['برجر', 'برغر', 'burger'],
    'd_kebab': ['مشوي', 'كباب', 'kebab'],
    'd_pizza': ['بيتزا', 'pizza'],
    'd_shawarma': ['شاورما', 'shawarma'],
    'd_broast': ['بروست'],
    'd_bukhari': ['بخاري', 'كبسة', 'مندي'],
  };
  for (final e in map.entries) {
    if (e.value.any(n.contains)) return e.key;
  }
  return null;
}

/// أيقونة صورية محايدة على خلفية فاتحة، أو شوكة وسكين حين لا نعرف النوع
Widget catArt(Cat? c, double size) => c == null
    ? Icon(Ph.forkKnife, size: size * .4, color: cGreen)
    : Padding(
        padding: EdgeInsets.all(size * .08),
        child: appImg('c_${c.key}', fit: BoxFit.contain));

class PhotoNote extends StatelessWidget {
  const PhotoNote({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
            color: const Color(0x8C000000),
            borderRadius: BorderRadius.circular(8)),
        child: const Text('صورة توضيحية',
            style: TextStyle(fontSize: 9.5, color: Colors.white)),
      );
}

const _fade = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    stops: [0, .8],
    colors: [Color(0xE80D0F0A), Color(0x000D0F0A)]);

/// بطاقة صورة عريضة لمطعم
class PlaceFeature extends StatelessWidget {
  final Place place;
  final VoidCallback onTap;
  const PlaceFeature(this.place, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 210,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24)),
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(img(placeScene(place)), fit: BoxFit.cover),
            const DecoratedBox(decoration: BoxDecoration(gradient: _fade)),
            PositionedDirectional(
                top: 16, start: 16, child: PlaceAvatar(place, size: 56)),
            const PositionedDirectional(top: 14, end: 14, child: PhotoNote()),
            PositionedDirectional(
              start: 16,
              end: 16,
              bottom: 14,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(place.nameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: display(26, color: Colors.white)),
                        Text(place.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: Colors.white)),
                      ]),
                ),
                const SizedBox(width: 8),
                Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      SafetyBadge(place),
                      const SizedBox(height: 4),
                      Text(votesText(place.votes),
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white)),
                    ]),
              ]),
            ),
          ]),
        ),
      );
}

/// مشهد عام لنوع المطعم — ليس صورة الفرع نفسه
String placeScene(Place p) {
  final c = catOf(p.searchText, p.type);
  if (c?.key == 'asian') return 'd_in_asian';
  if (c?.key == 'burger') return 'd_in_burger';
  return 'interior';
}

/// سطر مطعم — يُستخدم في الرئيسية والبحث والأقسام
class PlaceRow extends StatelessWidget {
  final Place place;
  final VoidCallback onTap;
  const PlaceRow(this.place, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Row(children: [
            PlaceAvatar(place, size: 92),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(place.nameAr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: cDark)),
                    if (place.subtitle.isNotEmpty)
                      Text(place.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: cGrey)),
                    const SizedBox(height: 7),
                    Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SafetyBadge(place),
                          Text(place.proof,
                              style: const TextStyle(
                                  fontSize: 12, color: cGrey)),
                        ]),
                  ]),
            ),
          ]),
        ),
      );
}

/// عنوان قسم بخط العناوين
class SectionHead extends StatelessWidget {
  final String title;
  final VoidCallback? onAll;
  const SectionHead(this.title, {super.key, this.onAll});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Row(children: [
          Expanded(child: Text(title, style: display(26))),
          if (onAll != null)
            InkWell(
              onTap: onAll,
              borderRadius: BorderRadius.circular(12),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('الكل',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: cGreen)),
                  SizedBox(width: 2),
                  Icon(Ph.caretLeft, size: 15, color: cGreen),
                ]),
              ),
            ),
        ]),
      );
}

/// بنر قسم بصورة أكل، النص في الجهة الخالية من الصورة
class PhotoBanner extends StatelessWidget {
  final String image, title, sub;
  final Color ink;
  final VoidCallback onTap;
  const PhotoBanner(this.image, this.title, this.sub,
      {super.key, this.ink = Colors.white, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 153,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24)),
          child: Stack(fit: StackFit.expand, children: [
            Transform.scale(
                scale: 1.1,
                alignment: Alignment.centerRight,
                child: appImg(image)),
            PositionedDirectional(
              start: 18,
              top: 0,
              bottom: 0,
              width: 162,
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: display(26, color: ink)),
                    const SizedBox(height: 3),
                    Text(sub,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: ink)),
                  ]),
            ),
          ]),
        ),
      );
}

/// ترويسة الشاشات الداخلية
class TopBar extends StatelessWidget {
  final String title;
  const TopBar(this.title, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 58,
        child: Row(children: [
          const SizedBox(width: 6),
          IconButton(
              tooltip: 'رجوع',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Ph.arrowRight, size: 26, color: cDark)),
          Expanded(
              child: Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: display(26))),
          const SizedBox(width: 54),
        ]),
      );
}

class PillChip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  final Color off;
  const PillChip(this.label, this.on, this.onTap,
      {super.key, this.off = cTint});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
              color: on ? cGreen : off,
              borderRadius: BorderRadius.circular(20)),
          child: Text(label,
              style: TextStyle(
                  color: on ? Colors.white : cDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w600)),
        ),
      );
}

/// عجلة اختيار المدينة — تفتح من الأسفل وترجع المدينة المختارة
Future<String?> pickCity(BuildContext context, String current,
    {bool withAll = false}) {
  final list = [if (withAll) 'الكل', ...Cities.all];
  var i = list.indexOf(current);
  if (i < 0) i = 0;
  final ctl = FixedExtentScrollController(initialItem: i);
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (sctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: StatefulBuilder(
          builder: (sctx, setS) => Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                    color: cBorder, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 14),
            Text('اختر المدينة', style: display(26)),
            const SizedBox(height: 8),
            SizedBox(
              height: 220,
              child: Stack(alignment: Alignment.center, children: [
                Container(
                    height: 48,
                    decoration: BoxDecoration(
                        color: cTint, borderRadius: BorderRadius.circular(18))),
                ListWheelScrollView.useDelegate(
                  controller: ctl,
                  itemExtent: 48,
                  diameterRatio: 1.7,
                  physics: const FixedExtentScrollPhysics(),
                  onSelectedItemChanged: (v) {
                    HapticFeedback.selectionClick();
                    setS(() => i = v);
                  },
                  childDelegate: ListWheelChildBuilderDelegate(
                    childCount: list.length,
                    builder: (_, k) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => ctl.animateToItem(k,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut),
                      child: Center(
                        child: Text(
                            list[k] == 'الكل' ? 'كل المدن' : list[k],
                            style: TextStyle(
                                fontSize: k == i ? 20 : 17,
                                fontWeight:
                                    k == i ? FontWeight.w600 : FontWeight.w400,
                                color: k == i ? cGreen : cGrey)),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: () => Navigator.pop(sctx, list[i]),
                  child: const Text('تم')),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// حقل المدينة: سطر واحد يفتح العجلة
class CityField extends StatelessWidget {
  final String city;
  final bool withAll;
  final ValueChanged<String> onChanged;
  const CityField(this.city, this.onChanged, {super.key, this.withAll = false});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () async {
          FocusScope.of(context).unfocus();
          final c = await pickCity(context, city, withAll: withAll);
          if (c != null) onChanged(c);
        },
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
              color: cTint, borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            const Icon(Ph.mapPin, size: 21, color: cGreen),
            const SizedBox(width: 10),
            Expanded(
                child: Text(city == 'الكل' ? 'كل المدن' : city,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: cDark))),
            const Icon(Ph.caretDown, size: 18, color: cGrey),
          ]),
        ),
      );
}
