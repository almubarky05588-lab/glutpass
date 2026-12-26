def ed(p,*r):
    s=open(p).read()
    for a,b in r:
        assert a in s,(p,a); s=s.replace(a,b,1)
    open(p,'w').write(s)
open('lib/shot.dart','w').write('''
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core.dart';
import 'main.dart';
import 'screens/category.dart';
import 'screens/details.dart';
import 'screens/submit.dart';
import 'screens/vote.dart';
import 'ui.dart';
// المحاكي يقرأ ملفات الجهاز المضيف، ومتغيرات البيئة لا تصل إلى Dart على iOS
final _cfg = File('/private/tmp/glut_shot').readAsStringSync().trim().split(' ');
final shot = _cfg[0];
final off = double.parse(_cfg[1]);
const _bad = ['شاورما أسد', 'مطعم بريدة', 'مطعم دكستر', 'مطعم'];
class CleanClient extends http.BaseClient {
  final _c = http.Client();
  bool _drop(dynamic m) {
    if (m is! Map) return false;
    final n = '${m['name_ar'] ?? ''}'.trim();
    return _bad.contains(n) || n.contains('تجريبي') || n == 'ماء' || _drop(m['places']);
  }
  dynamic _fix(dynamic v) {
    if (v is List) return v.where((e) => !_drop(e)).map(_fix).toList();
    if (v is Map) {
      final m = v.map((k, x) => MapEntry(k, _fix(x)));
      for (final k in ['avg_rating', 'safe_experience_pct']) { if (m.containsKey(k)) m[k] = null; }
      if (m.containsKey('ratings_count')) m['ratings_count'] = 0;
      if (m.containsKey('dish_safety_status')) { m['dish_safety_status'] = 'UNKNOWN'; m['safety_votes_count'] = 0; }
      return m;
    }
    return v;
  }
  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) async {
    final s = await _c.send(r);
    if (!r.url.path.contains('/rest/v1/')) return s;
    final b = await s.stream.toBytes();
    List<int> o = b;
    try { o = utf8.encode(jsonEncode(_fix(jsonDecode(utf8.decode(b))))); } catch (_) {}
    final h = Map<String, String>.from(s.headers)..remove('content-length')..remove('content-encoding');
    return http.StreamedResponse(Stream.value(o), s.statusCode, contentLength: o.length, request: s.request, headers: h, reasonPhrase: s.reasonPhrase);
  }
}
Future<Place> _place(String n) async => Place.fromMap(await Supabase.instance.client.from('places').select(Place.cols).eq('name_ar', n).single());
class Shot extends StatefulWidget { const Shot({super.key}); @override State<Shot> createState() => _S(); }
class _S extends State<Shot> {
  @override void initState() { super.initState();
    shellTab.value = shot.startsWith('map') ? 1 : shot == 'login' ? 3 : 0;
    Future.delayed(const Duration(seconds: 9), () {
      if (shot == 'wheel') { pickCity(context, 'الرياض', withAll: true); return; }
      void walk(Element e) { if (e is StatefulElement && e.state is ScrollableState) { final s = e.state as ScrollableState; if (s.position.axis == Axis.vertical && off > 0) s.position.jumpTo(off); } e.visitChildren(walk); }
      WidgetsBinding.instance.rootElement!.visitChildren(walk);
    }); }
  @override Widget build(BuildContext c) {
    if (shot.startsWith('cat')) return CategoryScreen(kCats.firstWhere((x) => x.key == shot.substring(3)), city: 'الكل');
    if (shot == 'add') return const SubmitScreen();
    if (shot == 'place' || shot == 'vote') return FutureBuilder<Place>(future: _f, builder: (_, s) => !s.hasData ? const SizedBox() : shot == 'vote' ? VoteScreen(s.data!) : DetailsScreen(s.data!));
    return const Shell();
  }
  final _f = _place('بي إف تشانجز');
}
''')
ed('lib/main.dart',("  await Push.init();\n",""),("anonKey: kKey)","anonKey: kKey, httpClient: CleanClient())"),
 ("home: _onboarding\n","home: 1 < 2 ? const Shot() : _onboarding\n"),("import 'screens/submit.dart';","import 'shot.dart';\nimport 'screens/submit.dart';"))
ed('lib/screens/map.dart',("    if (_city != 'الكل') q","    q = q.eq('city', 'الرياض');\n    if (_city != 'الكل') q"),
 ("    _fit(pins);\n  }\n","    _fit(pins);\n    if (shot == 'mapcard') Future.delayed(const Duration(seconds: 6), () => _select(pins.firstWhere((e) => e.place.nameAr.contains('تشانجز'))));\n  }\n"),
 ("import 'details.dart';","import '../shot.dart';\nimport 'details.dart';"))
