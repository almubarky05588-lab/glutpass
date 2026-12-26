import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core.dart';
import '../ph.dart';
import '../ui.dart';
import 'details.dart';

/// تبويب المحفوظة
class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});
  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  List<Place>? _list;
  bool _signedIn = false, _failed = false;
  StreamSubscription<AuthState>? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = Supabase.instance.client.auth.onAuthStateChange
        .listen((_) => _load());
    // الحفظ يحصل في صفحة المطعم، فنحدّث كل ما فُتح التبويب
    shellTab.addListener(_onTab);
  }

  @override
  void dispose() {
    _sub?.cancel();
    shellTab.removeListener(_onTab);
    super.dispose();
  }

  void _onTab() {
    if (shellTab.value == 2) _load();
  }

  Future<void> _load() async {
    final c = Supabase.instance.client;
    final u = c.auth.currentUser;
    if (u == null) {
      if (mounted) {
        setState(() {
          _signedIn = false;
          _list = [];
        });
      }
      return;
    }
    try {
      final r = await c
          .from('saved_places')
          .select('places(${Place.cols})')
          .eq('user_id', u.id)
          .order('created_at', ascending: false);
      final l = (r as List)
          .map((e) => e['places'])
          .whereType<Map<String, dynamic>>()
          .map(Place.fromMap)
          .toList();
      if (mounted) {
        setState(() {
          _signedIn = true;
          _failed = false;
          _list = l;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _signedIn = true;
          _failed = true;
          _list ??= [];
        });
      }
    }
  }

  @override
  Widget build(BuildContext ctx) {
    final l = _list;
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Text('أماكني المحفوظة', style: display(34))),
        Expanded(
          child: l == null
              ? const Center(child: CircularProgressIndicator(color: cGreen))
              : l.isEmpty
                  ? _empty()
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 14,
                              childAspectRatio: .8),
                      itemCount: l.length,
                      itemBuilder: (_, i) => _card(l[i]),
                    ),
        ),
      ]),
    );
  }

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(40, 0, 40, 60),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Ph.bookmarkSimple, size: 44, color: cGreen),
            const SizedBox(height: 14),
            Text(
                _failed
                    ? 'تعذّر تحميل المحفوظة'
                    : _signedIn
                        ? 'لم تحفظ أي مكان بعد. افتح أي مطعم واضغط أيقونة الحفظ.'
                        : 'سجّل دخولك عشان تحفظ أماكنك وترجع لها بسرعة.',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(color: cGrey, fontSize: 14, height: 1.7)),
            const SizedBox(height: 20),
            FilledButton(
              style:
                  FilledButton.styleFrom(minimumSize: const Size(200, 52)),
              onPressed: () => _failed
                  ? _load()
                  : shellTab.value = _signedIn ? 0 : 3,
              child: Text(_failed
                  ? 'إعادة المحاولة'
                  : _signedIn
                      ? 'تصفّح المطاعم'
                      : 'تسجيل الدخول'),
            ),
          ]),
        ),
      );

  Widget _card(Place p) => GestureDetector(
        onTap: () async {
          await Navigator.push(
              context, MaterialPageRoute(builder: (_) => DetailsScreen(p)));
          _load();
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: cTint, borderRadius: BorderRadius.circular(24)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PlaceAvatar(p, size: 76),
              const Spacer(),
              const Icon(Ph.bookmarkSimpleFill, size: 22, color: cGreen),
            ]),
            const Spacer(),
            Text(p.nameAr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: cDark)),
            Text(p.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: cGrey)),
            const SizedBox(height: 8),
            Row(children: [
              GlutMark(width: 16, color: p.safe.fg, level: p.safe.level),
              const SizedBox(width: 7),
              Expanded(
                child: Text(p.safe.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: p.safe.fg)),
              ),
            ]),
          ]),
        ),
      );
}
