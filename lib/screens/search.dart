import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core.dart';
import '../ph.dart';
import '../ui.dart';
import 'details.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _c = TextEditingController();
  String _q = '';
  bool _safe = false;
  late Future<List<Place>> _f;
  String? _tip;

  @override
  void initState() {
    super.initState();
    _f = _load();
    _loadTip();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _loadTip() async {
    try {
      final r = await Supabase.instance.client
          .from('community_tips')
          .select('body_ar')
          .eq('is_active', true)
          .order('sort_order', ascending: true)
          .limit(1);
      if ((r as List).isNotEmpty && mounted) {
        setState(() => _tip = r.first['body_ar'] as String);
      }
    } catch (_) {}
  }

  Future<List<Place>> _load() async {
    final db = Supabase.instance.client;
    var q = db.from('places').select(Place.cols).eq('status', 'published');
    // الفواصل والأقواس تكسر صيغة الفلتر في الخادم
    final s = _q.trim().replaceAll(RegExp(r'[,()%*\\]'), ' ').trim();
    if (s.isNotEmpty) {
      // نبحث في أسماء الأطباق أيضاً — الحقل يعد بـ«مطعم أو طبق»
      var ids = <String>[];
      try {
        final d = await db
            .from('dishes')
            .select('place_id')
            .eq('status', 'published')
            .or('name_ar.ilike.%$s%,name_en.ilike.%$s%')
            .limit(60);
        ids = (d as List).map((e) => e['place_id'] as String).toSet().toList();
      } catch (_) {}
      q = q.or('name_ar.ilike.%$s%,name_en.ilike.%$s%,'
          'cuisine.ilike.%$s%,short_note.ilike.%$s%'
          '${ids.isEmpty ? '' : ',id.in.(${ids.join(',')})'}');
    }
    if (_safe) q = q.eq('effective_safety_status', 'SEPARATE_PREP');
    final r = await q.order('safety_votes_count', ascending: false);
    return (r as List)
        .map((e) => Place.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  void _run() => setState(() => _f = _load());

  void _open(Place p) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => DetailsScreen(p)));

  @override
  Widget build(BuildContext ctx) {
    return Scaffold(
      backgroundColor: cBg,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          const TopBar('البحث'),
          Container(
            height: 54,
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            padding: const EdgeInsetsDirectional.only(start: 18, end: 6),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(27),
                border: Border.all(color: cGreen, width: 2)),
            child: Row(children: [
              const Icon(Ph.magnifyingGlass, size: 22, color: cGreen),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _c,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) {
                    _q = v;
                    _run();
                  },
                  decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      hintText: 'ابحث عن مطعم أو طبق',
                      hintStyle: TextStyle(color: cGrey, fontSize: 14)),
                  style: const TextStyle(fontSize: 16, color: cDark),
                ),
              ),
              if (_q.isNotEmpty)
                IconButton(
                    tooltip: 'مسح',
                    onPressed: () {
                      _c.clear();
                      _q = '';
                      _run();
                    },
                    icon: const Icon(Ph.x, size: 20, color: cGrey)),
            ]),
          ),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                PillChip('الأعلى تصويتًا', !_safe, () {
                  _safe = false;
                  _run();
                }),
                const SizedBox(width: 8),
                PillChip('آمن للسيلياك', _safe, () {
                  _safe = true;
                  _run();
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: FutureBuilder<List<Place>>(
              future: _f,
              builder: (ctx, s) {
                if (s.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator(color: cGreen));
                }
                if (s.hasError) {
                  return Center(
                      child: TextButton(
                          onPressed: _run,
                          child: const Text('تعذّر البحث، اضغط للمحاولة')));
                }
                final ps = s.data ?? [];
                return ListView(
                  padding: const EdgeInsets.only(bottom: 40),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(ps.length == 1 ? 'نتيجة واحدة' : '${ps.length} نتيجة',
                          style: const TextStyle(color: cGrey, fontSize: 12)),
                    ),
                    if (ps.isEmpty)
                      const Padding(
                          padding: EdgeInsets.all(40),
                          child: Text('لا توجد نتائج مطابقة',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: cGrey))),
                    ...ps.map((p) => PlaceRow(p, onTap: () => _open(p))),
                    if (_tip != null) _tipBox(_tip!),
                  ],
                );
              },
            ),
          ),
        ]),
      ),
    );
  }

  Widget _tipBox(String t) => Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: cTint, borderRadius: BorderRadius.circular(20)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Ph.info, size: 24, color: cGreen),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('نصيحة المجتمع',
                  style: TextStyle(
                      color: cGreen,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(t,
                  style: const TextStyle(
                      color: cDark, fontSize: 12, height: 1.6)),
            ]),
          ),
        ]),
      );
}
