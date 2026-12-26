import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../content.dart';
import '../core.dart';
import '../ph.dart';
import '../social_auth.dart';
import '../ui.dart';
import '../push.dart';
import 'details.dart';
import '../main.dart' show AboutScreen, LegalScreen;

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  String _city = 'الرياض';
  bool _celiac = false;
  bool _signup = false;
  bool _busy = false;
  bool _pushBusy = false;
  String? _msg, _socialMsg;
  Map<String, dynamic>? _me;
  List<Place> _saved = [];

  @override
  void initState() {
    super.initState();
    _city = Cities.all.isNotEmpty ? Cities.all.first : 'الرياض';
    _load();
    Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final c = Supabase.instance.client;
    final u = c.auth.currentUser;
    if (u == null) {
      if (mounted) {
        setState(() {
          _me = null;
          _saved = [];
        });
      }
      return;
    }
    try {
      final p = await c
          .from('profiles')
          .select('full_name,city,is_celiac,gender,avatar_url')
          .eq('id', u.id)
          .maybeSingle();
      final v = await c.from('votes').select('id').eq('user_id', u.id);
      final subs = await c
          .from('place_submissions')
          .select('id')
          .eq('submitted_by', u.id);
      final sv = await c
          .from('saved_places')
          .select('places(${Place.cols})')
          .eq('user_id', u.id)
          .order('created_at', ascending: false);
      final list = (sv as List)
          .map((e) => e['places'])
          .whereType<Map<String, dynamic>>()
          .map(Place.fromMap)
          .toList();
      if (mounted) {
        setState(() {
          _saved = list;
          _me = {
            'name': p?['full_name'] ?? 'مستخدم',
            'city': p?['city'] ?? '',
            'celiac': p?['is_celiac'] ?? false,
            'gender': p?['gender'],
            'avatar': p?['avatar_url'],
            'votes': (v as List).length,
            'subs': (subs as List).length,
            'email': u.email ?? '',
          };
        });
      }
    } catch (e) {
      if (mounted) setState(() => _msg = '$e');
    }
  }

  /// رسائل Supabase إنجليزية، فنترجم الشائع منها
  static String _authError(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'البريد أو كلمة المرور غير صحيحة';
    if (m.contains('not confirmed')) {
      return 'حسابك ينتظر التأكيد، افتح الرابط اللي وصلك على البريد';
    }
    if (m.contains('already registered') || m.contains('already been')) {
      return 'هذا البريد مسجّل من قبل، سجّل الدخول';
    }
    if (m.contains('rate limit') || m.contains('security purposes')) {
      return 'محاولات كثيرة، انتظر دقيقة وحاول مرة ثانية';
    }
    if (m.contains('password')) return 'كلمة المرور ضعيفة، اكتب ٦ أحرف على الأقل';
    if (m.contains('email')) return 'تأكد من كتابة البريد بشكل صحيح';
    return 'تعذّر إكمال العملية، حاول مرة ثانية';
  }

  String? _invalid() {
    final mail = _email.text.trim();
    if (_signup && _name.text.trim().length < 2) return 'اكتب اسمك';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail)) {
      return 'اكتب بريدًا صحيحًا';
    }
    if (_pass.text.length < 6) return 'كلمة المرور ٦ أحرف على الأقل';
    return null;
  }

  Future<void> _submit() async {
    final bad = _invalid();
    if (bad != null) {
      setState(() => _msg = bad);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      final a = Supabase.instance.client.auth;
      if (_signup) {
        final r = await a.signUp(
          email: _email.text.trim(),
          password: _pass.text,
          data: {
            'full_name': _name.text.trim(),
            'city': _city,
            'is_celiac': _celiac,
          },
        );
        // بريد مسجّل من قبل: Supabase يرجّع مستخدمًا بلا هويات ولا يرسل شيئًا
        if (r.session == null && (r.user?.identities ?? const []).isEmpty) {
          setState(() => _msg = 'هذا البريد مسجّل من قبل، سجّل الدخول');
        } else if (r.session == null) {
          setState(() {
            _signup = false;
            _msg = 'أرسلنا رابط التأكيد إلى بريدك، افتحه ثم سجّل الدخول';
          });
        }
      } else {
        await a.signInWithPassword(
            email: _email.text.trim(), password: _pass.text);
      }
      await _load();
    } on AuthException catch (e) {
      setState(() => _msg = _authError(e));
    } catch (_) {
      setState(() => _msg = 'تعذّر الاتصال، تأكد من الإنترنت وحاول مرة ثانية');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ــــــــ حذف الحساب والمحظورون ــــــــ

  Future<void> _deleteAccount() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('حذف الحساب نهائيًا؟', style: display(26)),
        content: const Text(
            'ينحذف حسابك واسمك وصورتك وبريدك وتقييماتك ومحفوظاتك، '
            'وما تقدر ترجعها. الأماكن اللي أضفتها تبقى في الدليل بلا اسمك.',
            style: TextStyle(fontSize: 14, color: cDark, height: 1.8)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx, false),
              child: const Text('تراجع', style: TextStyle(color: cGrey))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cRed),
            onPressed: () => Navigator.pop(dctx, true),
            child: const Text('حذف الحساب'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    final c = Supabase.instance.client;
    try {
      final id = c.auth.currentUser!.id;
      try {
        await c.storage.from('avatars').remove(['$id/avatar.jpg']);
      } catch (_) {}
      await c.rpc('delete_my_account');
      try {
        await c.auth.signOut(scope: SignOutScope.local);
      } catch (_) {}
      _email.clear();
      _pass.clear();
      _name.clear();
      await _load();
      _toast('حُذف حسابك وبياناتك', ok: true);
    } on PostgrestException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('تعذّر حذف الحساب، حاول مرة ثانية');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _blocks() async {
    final c = Supabase.instance.client;
    List rows;
    try {
      rows = await c.rpc('my_blocks') as List;
    } catch (_) {
      _toast('تعذّر تحميل القائمة');
      return;
    }
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sctx) => StatefulBuilder(
        builder: (sctx, setS) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('المحظورون', style: display(26)),
              const SizedBox(height: 10),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('ما حظرت أحد',
                      style: TextStyle(fontSize: 14, color: cGrey)),
                ),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final b in List.of(rows))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${b['name']}',
                          style: const TextStyle(fontSize: 15, color: cDark)),
                      trailing: TextButton(
                        onPressed: () async {
                          try {
                            await c
                                .from('user_blocks')
                                .delete()
                                .eq('blocker_id', c.auth.currentUser!.id)
                                .eq('blocked_id', b['id'] as String);
                            setS(() => rows.remove(b));
                          } catch (_) {
                            _toast('تعذّر إلغاء الحظر');
                          }
                        },
                        child: const Text('إلغاء الحظر',
                            style: TextStyle(color: cGreen)),
                      ),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// إعادة تعيين كلمة المرور — يرسل Supabase رابطاً للبريد
  Future<void> _forgot() async {
    final ctl = TextEditingController(text: _email.text.trim());
    final go = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('استعادة كلمة المرور',
            style: TextStyle(fontFamily: 'Lalezar', height: 1.25, fontSize: 22, fontWeight: FontWeight.w400)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text(
              'اكتب بريدك المسجّل، وسيصلك رابط لتعيين كلمة مرور جديدة.',
              textAlign: TextAlign.start,
              style: TextStyle(fontSize: 12.5, color: cGrey, height: 1.7)),
          const SizedBox(height: 14),
          TextField(
            controller: ctl,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            textAlign: TextAlign.start,
            decoration: InputDecoration(
              hintText: 'example@email.com',
              hintStyle: const TextStyle(color: cGrey, fontSize: 13),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: cBorder)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: cGreen)),
            ),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx, false),
              child: const Text('إلغاء', style: TextStyle(color: cGrey))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cGreen),
            onPressed: () => Navigator.pop(dctx, true),
            child: const Text('إرسال'),
          ),
        ],
      ),
    );
    if (go != true) return;
    final mail = ctl.text.trim();
    if (mail.isEmpty || !mail.contains('@')) {
      _toast('اكتب بريداً صحيحاً');
      return;
    }
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(mail);
      // لا نكشف إن كان البريد مسجّلاً أم لا — حماية لخصوصية المستخدمين
      _toast('إن كان البريد مسجّلاً فسيصلك رابط الاستعادة', ok: true);
    } on AuthException catch (e) {
      _toast(_authError(e));
    } catch (_) {
      _toast('تعذّر الإرسال — حاول بعد قليل');
    }
  }

  Future<void> _out() async {
    await Supabase.instance.client.auth.signOut();
    _email.clear();
    _pass.clear();
    _name.clear();
    await _load();
  }

  void _toast(String t, {bool ok = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(t, style: const TextStyle(fontSize: 13)),
      backgroundColor: ok ? cGreen : cAmber,
      behavior: SnackBarBehavior.floating,
    ));
  }

  // ــــــــ الإشعارات ــــــــ

  Future<void> _pushTap() async {
    setState(() => _pushBusy = true);
    await Push.ensure();
    if (!mounted) return;
    setState(() => _pushBusy = false);
    if (Push.saved) {
      _toast('الإشعارات جاهزة', ok: true);
    } else {
      _showDiag();
    }
  }

  void _showDiag() {
    showDialog<void>(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('تشخيص الإشعارات',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: SingleChildScrollView(
          child: SelectableText(
            Push.report(),
            textAlign: TextAlign.start,
            style: const TextStyle(
                fontSize: 12.5, color: cDark, height: 1.8),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: Push.report()));
              Navigator.pop(dctx);
              _toast('نُسخ التقرير', ok: true);
            },
            child: const Text('نسخ', style: TextStyle(color: cGreen)),
          ),
          TextButton(
              onPressed: () => Navigator.pop(dctx),
              child: const Text('إغلاق', style: TextStyle(color: cGrey))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cGreen),
            onPressed: () {
              Navigator.pop(dctx);
              _pushTap();
            },
            child: const Text('إعادة المحاولة'),
          ),
        ],
      ),
    );
  }

  // ــــــــ إعدادات الحساب ــــــــ

  Future<void> _pickAvatar(ImageSource src) async {
    final c = Supabase.instance.client;
    final u = c.auth.currentUser;
    if (u == null) return;
    try {
      final x = await ImagePicker()
          .pickImage(source: src, maxWidth: 720, imageQuality: 82);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (bytes.lengthInBytes > 2 * 1024 * 1024) {
        _toast('الصورة أكبر من ٢ ميجابايت');
        return;
      }
      final path = '${u.id}/avatar.jpg';
      await c.storage.from('avatars').uploadBinary(path, bytes,
          fileOptions: const FileOptions(
              upsert: true, contentType: 'image/jpeg'));
      final base = c.storage.from('avatars').getPublicUrl(path);
      final url = '$base?v=${DateTime.now().millisecondsSinceEpoch}';
      await c.from('profiles').update({'avatar_url': url}).eq('id', u.id);
      await _load();
      _toast('تم تحديث الصورة', ok: true);
    } catch (e) {
      _toast('$e');
    }
  }

  Future<void> _removeAvatar() async {
    final c = Supabase.instance.client;
    final u = c.auth.currentUser;
    if (u == null) return;
    try {
      await c.storage.from('avatars').remove(['${u.id}/avatar.jpg']);
    } catch (_) {}
    try {
      await c.from('profiles').update({'avatar_url': null}).eq('id', u.id);
      await _load();
      _toast('حُذفت الصورة', ok: true);
    } catch (e) {
      _toast('$e');
    }
  }

  void _avatarSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                  color: cBorder, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 14),
          ListTile(
            leading: const Icon(Ph.image, color: cGreen),
            title: const Text('اختيار من الصور',
                style: TextStyle(fontSize: 14, color: cDark)),
            onTap: () {
              Navigator.pop(sctx);
              _pickAvatar(ImageSource.gallery);
            },
          ),
          ListTile(
            leading: const Icon(Ph.camera, color: cGreen),
            title: const Text('التقاط صورة',
                style: TextStyle(fontSize: 14, color: cDark)),
            onTap: () {
              Navigator.pop(sctx);
              _pickAvatar(ImageSource.camera);
            },
          ),
          if (_me?['avatar'] != null)
            ListTile(
              leading: const Icon(Ph.trash, color: cAmber),
              title: const Text('حذف الصورة',
                  style: TextStyle(fontSize: 14, color: cAmber)),
              onTap: () {
                Navigator.pop(sctx);
                _removeAvatar();
              },
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _setField(String key, dynamic val) async {
    final c = Supabase.instance.client;
    final u = c.auth.currentUser;
    if (u == null) return;
    try {
      await c.from('profiles').update({key: val}).eq('id', u.id);
      await _load();
      _toast('تم الحفظ', ok: true);
    } catch (e) {
      _toast('$e');
    }
  }

  Future<void> _editName() async {
    final ctl = TextEditingController(text: _me?['name'] as String? ?? '');
    final v = await _prompt('الاسم الكامل', ctl, 'اكتب اسمك');
    if (v == null || v.trim().isEmpty) return;
    await _setField('full_name', v.trim());
  }

  Future<void> _changeEmail() async {
    final ctl = TextEditingController();
    final v = await _prompt('البريد الجديد', ctl, 'example@email.com',
        note: 'سيصلك رابط تأكيد على البريدين القديم والجديد. '
            'لا يتغيّر البريد حتى تضغط الرابط.');
    if (v == null || v.trim().isEmpty) return;
    try {
      await Supabase.instance.client.auth
          .updateUser(UserAttributes(email: v.trim()));
      _toast('أُرسل رابط التأكيد — راجع بريدك', ok: true);
    } on AuthException catch (e) {
      _toast(_authError(e));
    } catch (e) {
      _toast('$e');
    }
  }

  Future<String?> _prompt(String title, TextEditingController ctl, String hint,
      {String? note}) {
    return showDialog<String>(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: ctl,
            autofocus: true,
            textAlign: TextAlign.start,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: cGrey, fontSize: 13),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: cBorder)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: cGreen)),
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: 12),
            Text(note,
                style: const TextStyle(
                    color: cGrey, fontSize: 11.5, height: 1.6)),
          ],
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx),
              child: const Text('إلغاء', style: TextStyle(color: cGrey))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cGreen),
            onPressed: () => Navigator.pop(dctx, ctl.text),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  /// ورقة اختيار المدينة — بحث وموقع تلقائي، ولا تنمو مهما كثرت المدن
  void _citySheet() {
    final search = TextEditingController();
    String picked = (_me?['city'] as String?) ?? '';
    bool locating = false;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sctx) => StatefulBuilder(
        builder: (sctx, setS) {
          final q = search.text.trim();
          final list = q.isEmpty
              ? Cities.all
              : Cities.all.where((c) => c.contains(q)).toList();

          Future<void> useLocation() async {
            setS(() => locating = true);
            try {
              if (!await Geolocator.isLocationServiceEnabled()) {
                _toast('خدمة الموقع مغلقة في جهازك');
                return;
              }
              var perm = await Geolocator.checkPermission();
              if (perm == LocationPermission.denied) {
                perm = await Geolocator.requestPermission();
              }
              if (perm == LocationPermission.denied ||
                  perm == LocationPermission.deniedForever) {
                _toast('أذن بالوصول للموقع من إعدادات الجهاز');
                return;
              }
              final p = await Geolocator.getCurrentPosition(
                locationSettings:
                    const LocationSettings(accuracy: LocationAccuracy.low),
              ).timeout(const Duration(seconds: 12));
              // نختار أقرب مدينة من قائمتك بإحداثياتها التقريبية
              final near = Cities.nearest(p.latitude, p.longitude);
              if (near == null) {
                _toast('لم نتعرّف على مدينتك — اخترها يدوياً');
                return;
              }
              setS(() => picked = near);
            } catch (_) {
              _toast('تعذّر تحديد موقعك');
            } finally {
              if (sctx.mounted) setS(() => locating = false);
            }
          }

          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(sctx).viewInsets.bottom),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                          color: cBorder,
                          borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 18),
                  const Text('اختر مدينتك',
                      style: TextStyle(
                          fontFamily: 'Lalezar', height: 1.25, fontSize: 24,
                          fontWeight: FontWeight.w400,
                          color: cDark)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                        color: cTint,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: cBorder)),
                    child: Row(children: [
                      const Icon(Ph.magnifyingGlass, size: 19, color: cGrey),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: search,
                          onChanged: (_) => setS(() {}),
                          textAlign: TextAlign.start,
                          decoration: const InputDecoration(
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding:
                                  EdgeInsets.symmetric(vertical: 14),
                              hintText: 'ابحث عن مدينة',
                              hintStyle:
                                  TextStyle(color: cGrey, fontSize: 13)),
                          style:
                              const TextStyle(fontSize: 14.5, color: cDark),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: locating ? null : useLocation,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 13),
                      decoration: BoxDecoration(
                          color: cSafeBg,
                          borderRadius: BorderRadius.circular(14)),
                      child: Row(children: [
                        if (locating)
                          const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                  color: cGreen, strokeWidth: 2.2))
                        else
                          const Icon(Ph.crosshairSimpleFill,
                              size: 18, color: cGreen),
                        const SizedBox(width: 9),
                        Text(
                            locating
                                ? 'جارِ تحديد موقعك…'
                                : 'استخدم موقعي الحالي',
                            style: const TextStyle(
                                color: cGreen,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(sctx).size.height * 0.38),
                    child: list.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 30),
                            child: Text('لا توجد مدينة بهذا الاسم',
                                style:
                                    TextStyle(color: cGrey, fontSize: 13)),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: list.length,
                            separatorBuilder: (_, __) => const Divider(
                                height: 1, color: cBorder),
                            itemBuilder: (_, i) {
                              final c = list[i];
                              final on = c == picked;
                              return InkWell(
                                onTap: () => setS(() => picked = c),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 14),
                                  child: Row(children: [
                                    Expanded(
                                      child: Text(c,
                                          style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: on
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: on ? cGreen : cDark)),
                                    ),
                                    if (on)
                                      const Icon(Ph.check,
                                          size: 18, color: cGreen),
                                  ]),
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: picked.isEmpty
                          ? null
                          : () {
                              Navigator.pop(sctx);
                              _setField('city', picked);
                            },
                      style: FilledButton.styleFrom(
                          backgroundColor: cGreen,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28))),
                      child: const Text('حفظ',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  /// يفتح شاشة نشاطي على التبويب المطلوب، ويحدّث الأرقام عند الرجوع
  Future<void> _openActivity(int tab) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => MyActivityScreen(tab)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext ctx) => _me == null ? _form() : _profile(ctx);

  Widget _avatar() {
    final url = _me?['avatar'] as String?;
    return GestureDetector(
      onTap: _avatarSheet,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          width: 92,
          height: 92,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: cGreen,
              shape: BoxShape.circle,
              image: url == null
                  ? null
                  : DecorationImage(
                      image: NetworkImage(url), fit: BoxFit.cover)),
          child: url == null
              ? const Icon(Ph.userFill, color: Colors.white, size: 42)
              : null,
        ),
        Positioned(
          bottom: 0,
          left: 0,
          child: Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: cBorder)),
            child: const Icon(Ph.camera,
                size: 16, color: cGreen),
          ),
        ),
      ]),
    );
  }

  Widget _profile(BuildContext ctx) {
    final w = MediaQuery.of(ctx).size.width;
    return HeroPage(heroHeight: w * .64, children: [
      SizedBox(
        height: w * .64 + 48,
        child: Stack(alignment: Alignment.topCenter, children: [
          LeafHero(
              height: w * .64,
              shade: true,
              image: appImg('share',
                  fit: BoxFit.cover, alignment: const Alignment(0, -.7))),
          Positioned(
            bottom: 0,
            child: Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                child: _avatar()),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_me!['name'] as String,
              textAlign: TextAlign.center, style: display(28)),
          Text(_me!['email'] as String,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: cGrey)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
                color: cTint, borderRadius: BorderRadius.circular(24)),
            child: Row(children: [
              _stat('${_me!['votes']}', 'تصويت', onTap: () => _openActivity(0)),
              _stat('${_me!['subs']}', 'أضفتها', onTap: () => _openActivity(1)),
              _stat('${_saved.length}', 'محفوظة',
                  onTap: () => shellTab.value = 2),
            ]),
          ),
          const SizedBox(height: 14),
          if (_me!['celiac'] == true)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: cSafeBg, borderRadius: BorderRadius.circular(14)),
              child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Ph.sealCheckFill, color: cGreen, size: 16),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text('مصاب بحساسية القمح — أصواتك بوزن مضاعف',
                          style: TextStyle(color: cGreen, fontSize: 12)),
                    ),
                  ]),
            ),
          const SizedBox(height: 24),
          const Row(children: [
            Text('إعدادات الحساب',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700, color: cDark)),
          ]),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cBorder)),
            child: Column(children: [
              _tile(Ph.user, 'الاسم',
                  _me!['name'] as String, _editName),
              _sep(),
              _tile(Ph.envelopeSimple, 'البريد الإلكتروني',
                  _me!['email'] as String, _changeEmail),
              // صف الإشعارات يظهر فقط حين يفشل التسجيل — وإلا فهو ضجيج
              if (!Push.saved) ...[
                _sep(),
                _pushRow(),
              ],
              _sep(),
              _genderRow(),
              _sep(),
              _cityRow(),
            ]),
          ),
          const SizedBox(height: 24),
          _link(Ph.info, 'عن التطبيق', () async {
            await Navigator.push(
                ctx, MaterialPageRoute(builder: (_) => const AboutScreen()));
          }),
          _link(Ph.prohibit, 'المحظورون', _blocks),
          _link(Ph.signOut, 'تسجيل الخروج', _out),
          _link(Ph.trash, 'حذف الحساب', _busy ? () {} : _deleteAccount,
              color: cRed),
        ]),
      ),
    ]);
  }

  Widget _link(IconData ic, String t, VoidCallback tap,
          {Color color = cGreen}) =>
      InkWell(
        onTap: tap,
        child: Container(
          height: 58,
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: cBorder))),
          child: Row(children: [
            Icon(ic, size: 24, color: color),
            const SizedBox(width: 14),
            Expanded(
                child: Text(t,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: color == cRed ? cRed : cDark))),
            const Icon(Ph.caretLeft, size: 18, color: cGrey),
          ]),
        ),
      );

  Widget _sep() =>
      const Divider(height: 1, color: cBorder, indent: 14, endIndent: 14);

  Widget _tile(IconData ic, String label, String val, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(children: [
            Icon(ic, size: 19, color: cGrey),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: const TextStyle(fontSize: 11, color: cGrey)),
                    const SizedBox(height: 2),
                    Text(val,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5,
                            color: cDark,
                            fontWeight: FontWeight.w600)),
                  ]),
            ),
            const Icon(Ph.pencilSimple, size: 16, color: cGreen),
          ]),
        ),
      );

  /// لا يظهر إلا عند فشل التسجيل — الإشعارات إجبارية وتُدار من إعدادات الجهاز
  Widget _pushRow() => InkWell(
        onTap: _pushBusy ? null : _pushTap,
        onLongPress: _showDiag,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(children: [
            const Icon(Ph.bellSlash, size: 19, color: cAmber),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('الإشعارات',
                        style: TextStyle(fontSize: 11, color: cGrey)),
                    const SizedBox(height: 2),
                    Text(
                        _pushBusy
                            ? 'جارِ التسجيل…'
                            : 'غير مكتملة — اضغط للمحاولة',
                        style: const TextStyle(
                            fontSize: 13.5,
                            color: cDark,
                            fontWeight: FontWeight.w600)),
                    if (!_pushBusy) ...[
                      const SizedBox(height: 2),
                      Text(Push.step,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              const TextStyle(fontSize: 10.5, color: cAmber)),
                    ],
                  ]),
            ),
            if (_pushBusy)
              const SizedBox(
                  width: 18,
                  height: 18,
                  child:
                      CircularProgressIndicator(color: cGreen, strokeWidth: 2))
            else
              const Icon(Ph.arrowsClockwise, size: 18, color: cGrey),
          ]),
        ),
      );

  Widget _genderRow() {
    final g = _me?['gender'] as String?;
    Widget opt(String key, String label, IconData ic) {
      final on = g == key;
      return Expanded(
        child: GestureDetector(
          onTap: () => _setField('gender', key),
          child: Container(
            margin: const EdgeInsetsDirectional.only(end: 8),
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: on ? cSafeBg : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: on ? cGreen : cBorder)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(ic, size: 16, color: on ? cGreen : cGrey),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      color: on ? cGreen : cDark,
                      fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
            ]),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Icon(Ph.genderIntersex, size: 19, color: cGrey),
              SizedBox(width: 10),
              Text('الجنس', style: TextStyle(fontSize: 11, color: cGrey)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              opt('male', 'ذكر', Ph.genderMale),
              opt('female', 'أنثى', Ph.genderFemale),
            ]),
          ]),
    );
  }

  /// صف واحد ثابت الارتفاع — لا ينمو مهما بلغ عدد المدن
  Widget _cityRow() {
    final city = (_me?['city'] as String?) ?? '';
    return InkWell(
      onTap: _citySheet,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(children: [
          const Icon(Ph.buildings, size: 19, color: cGrey),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('مدينتي',
                      style: TextStyle(fontSize: 11, color: cGrey)),
                  const SizedBox(height: 2),
                  Text(city.isEmpty ? 'لم تُحدَّد' : city,
                      style: TextStyle(
                          fontSize: 13.5,
                          color: city.isEmpty ? cGrey : cDark,
                          fontWeight: FontWeight.w600)),
                ]),
          ),
          const Text('تغيير',
              style: TextStyle(
                  fontSize: 12.5,
                  color: cGreen,
                  fontWeight: FontWeight.w700)),
          const SizedBox(width: 6),
          const Icon(Ph.caretLeft, size: 13, color: cGrey),
        ]),
      ),
    );
  }

  /// البطاقة قابلة للضغط حين يكون لها قائمة تُفتح — وإلا فهي عرض فقط
  Widget _stat(String a, String b, {VoidCallback? onTap}) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Column(children: [
            Text(a, style: display(26, color: cGreen)),
            Text(b, style: const TextStyle(color: cGrey, fontSize: 12)),
          ]),
        ),
      );

  // ــــــــ شاشة الدخول ــــــــ

  Future<void> _social(Future<bool> Function() signIn, String who) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _socialMsg = null;
    });
    try {
      if (await signIn()) await _load();
    } catch (_) {
      if (mounted) {
        setState(() => _socialMsg = 'تعذّر الدخول عبر $who، حاول مرة ثانية');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _providerBtn(
          String label, Widget icon, Color fg, Color bg, VoidCallback onTap,
          {Color? border}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Opacity(
          opacity: _busy ? .5 : 1,
          child: GestureDetector(
            onTap: _busy ? null : onTap,
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(27),
                  border: border == null ? null : Border.all(color: border)),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                icon,
                const SizedBox(width: 10),
                Text(label,
                    style: TextStyle(
                        color: fg,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      );

  Widget _form() {
    final w = MediaQuery.of(context).size.width;
    return HeroPage(heroHeight: w * .74, children: [
      LeafHero(
          height: w * .74,
          image: appImg('hero',
              fit: BoxFit.cover, alignment: const Alignment(0, .62))),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_signup ? 'انضم إلى مجتمع GlutPass' : 'مرحبًا بعودتك',
              textAlign: TextAlign.center, style: display(34)),
          const SizedBox(height: 4),
          Text(
              _signup
                  ? 'أنشئ حسابك وابدأ بالمساهمة خلال دقيقة'
                  : 'سجّل دخولك لمتابعة مساهماتك في المجتمع',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: cGrey)),
          const SizedBox(height: 22),

          // ── المزوّدون ──
          _providerBtn(
              'المتابعة عبر Apple',
              const Icon(Ph.appleLogoFill, size: 22, color: Colors.white),
              Colors.white,
              Colors.black,
              () => _social(SocialAuth.apple, 'Apple')),
          _providerBtn(
              'المتابعة عبر Google',
              Image.asset('assets/img/google.png', width: 20, height: 20),
              cDark,
              Colors.white,
              () => _social(SocialAuth.google, 'Google'),
              border: cBorder),
          if (_socialMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 6),
              child: Text(_socialMsg!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: cRed)),
            ),
          const SizedBox(height: 6),
          Row(children: [
            const Expanded(child: Divider(color: cBorder)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('أو بالبريد الإلكتروني',
                  style: const TextStyle(fontSize: 11.5, color: cGrey)),
            ),
            const Expanded(child: Divider(color: cBorder)),
          ]),
          const SizedBox(height: 18),

          if (_signup) ...[
            _field(_name, 'الاسم الكامل', 'اكتب اسمك', kind: TextInputType.name),
            const SizedBox(height: 14),
          ],
          _field(_email, 'البريد الإلكتروني', 'example@email.com'),
          const SizedBox(height: 14),
          _field(_pass, 'كلمة المرور', '٦ أحرف على الأقل', hide: true),
          if (!_signup) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: GestureDetector(
                onTap: _forgot,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Text('نسيت كلمة المرور؟',
                      style: TextStyle(
                          color: cGreen,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ],
          if (_signup) ...[
            const SizedBox(height: 14),
            const Row(children: [
              Text('المدينة',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: cDark)),
            ]),
            const SizedBox(height: 6),
            CityField(_city, (c) => setState(() => _city = c)),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: () => setState(() => _celiac = !_celiac),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: _celiac ? cSafeBg : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _celiac ? cGreen : cBorder)),
                child: Row(children: [
                  Icon(
                      _celiac
                          ? Ph.checkSquare
                          : Ph.square,
                      color: _celiac ? cGreen : cGrey,
                      size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(Content.t('auth.signup.celiac_label'),
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: cDark)),
                          const Text('لعرض تنبيهات الأمان بشكل أوضح',
                              style: TextStyle(fontSize: 11, color: cGrey)),
                        ]),
                  ),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 18),
          _consent(),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(
                backgroundColor: cGreen,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28))),
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : Text(_signup ? 'إنشاء الحساب' : 'تسجيل الدخول',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          if (_msg != null) ...[
            const SizedBox(height: 12),
            Text(_msg!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: cAmber, fontSize: 12)),
          ],
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => setState(() {
              _signup = !_signup;
              _msg = null;
            }),
            child: Text(
                _signup
                    ? 'لديك حساب؟ سجّل الدخول'
                    : 'ليس لديك حساب؟ أنشئ حساباً جديداً',
                style: const TextStyle(
                    color: cGreen, fontSize: 14, fontWeight: FontWeight.w700)),
          ),
          _link(Ph.info, 'عن التطبيق', () async {
            await Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AboutScreen()));
          }),
          const SizedBox(height: 40),
        ]),
      ),
    ]);
  }

  /// الموافقة تشمل كل طرق الدخول لأن أول دخول عبر Apple أو Google ينشئ حسابًا
  Widget _consent() {
    Widget doc(String t, String key) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => LegalScreen(t, key))),
          child: Text(t,
              style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.9,
                  color: cGreen,
                  fontWeight: FontWeight.w700)),
        );
    const s = TextStyle(fontSize: 12.5, height: 1.9, color: cGrey);
    return Wrap(alignment: WrapAlignment.center, children: [
      const Text('بمتابعتك توافق على ', style: s),
      doc('شروط الاستخدام', 'legal.terms.body'),
      const Text(' و', style: s),
      doc('سياسة الخصوصية', 'legal.privacy.body'),
    ]);
  }

  Widget _field(TextEditingController c, String label, String hint,
          {bool hide = false, TextInputType? kind}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, color: cDark)),
        const SizedBox(height: 6),
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          decoration: BoxDecoration(
              color: cTint, borderRadius: BorderRadius.circular(20)),
          child: TextField(
            controller: c,
            obscureText: hide,
            textAlign: TextAlign.start,
            keyboardType: kind ??
                (hide ? TextInputType.text : TextInputType.emailAddress),
            autocorrect: false,
            decoration: InputDecoration(
                border: InputBorder.none,
                hintText: hint,
                hintStyle: const TextStyle(color: cGrey, fontSize: 13)),
            style: const TextStyle(fontSize: 15, color: cDark),
          ),
        ),
      ]);
}

// ══════════════ نشاطي ══════════════

/// تصويتاتي والأماكن التي أضفتها — تُفتح من بطاقات الإحصاء
class MyActivityScreen extends StatefulWidget {
  final int initialTab;
  const MyActivityScreen(this.initialTab, {super.key});
  @override
  State<MyActivityScreen> createState() => _MyActivityScreenState();
}

class _MyActivityScreenState extends State<MyActivityScreen> {
  late int _tab = widget.initialTab;
  late Future<Map<String, dynamic>> _f;

  @override
  void initState() {
    super.initState();
    _f = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final c = Supabase.instance.client;
    final u = c.auth.currentUser;
    if (u == null) return {'votes': [], 'subs': []};

    List votes = [];
    List subs = [];
    try {
      votes = await c
          .from('votes')
          .select('id,safety_experience,star_rating,comment,visited_at,'
              'created_at,dishes(name_ar,image_url),places(${Place.cols})')
          .eq('user_id', u.id)
          .order('created_at', ascending: false);
    } catch (_) {}
    try {
      subs = await c
          .from('place_submissions')
          .select('id,name,city,place_type,status,created_at,logo_url,'
              'resulting_place_id')
          .eq('submitted_by', u.id)
          .order('created_at', ascending: false);
    } catch (_) {}
    return {'votes': votes, 'subs': subs};
  }

  void _refresh() => setState(() => _f = _load());

  void _snack(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(t, style: const TextStyle(fontSize: 13)),
      backgroundColor: cAmber,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _openPlace(Place p) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => DetailsScreen(p)));
    if (mounted) _refresh();
  }

  /// المساهمة تفتح المكان الناتج إن نُشر — وإلا نوضّح لماذا لا تُفتح
  Future<void> _openSubmission(Map<String, dynamic> s) async {
    final pid = s['resulting_place_id'] as String?;
    if (pid == null) {
      _snack('لم يُنشر هذا المكان بعد');
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('places')
          .select(Place.cols)
          .eq('id', pid)
          .maybeSingle();
      if (row == null) {
        _snack('المكان لم يعد متاحاً');
        return;
      }
      await _openPlace(Place.fromMap(row));
    } catch (_) {
      _snack('تعذّر فتح المكان');
    }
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

  @override
  Widget build(BuildContext ctx) {
    return Scaffold(
      backgroundColor: cBg,
      body: SafeArea(
        child: Column(children: [
          const TopBar('نشاطي'),
          FutureBuilder<Map<String, dynamic>>(
            future: _f,
            builder: (ctx, s) {
              final votes = (s.data?['votes'] ?? []) as List;
              final subs = (s.data?['subs'] ?? []) as List;
              final loading = s.connectionState == ConnectionState.waiting;
              return Expanded(
                child: Column(children: [
                  _tabs(votes.length, subs.length),
                  const SizedBox(height: 12),
                  Expanded(
                    child: loading
                        ? const Center(
                            child:
                                CircularProgressIndicator(color: cGreen))
                        : _tab == 0
                            ? _votesList(votes)
                            : _subsList(subs),
                  ),
                ]),
              );
            },
          ),
        ]),
      ),
    );
  }

  Widget _tabs(int nv, int ns) {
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
        seg(0, nv == 0 ? 'تصويتاتي' : 'تصويتاتي ($nv)'),
        seg(1, ns == 0 ? 'أضفتها' : 'أضفتها ($ns)'),
      ]),
    );
  }

  Widget _empty(IconData ic, String t) => Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(40, 0, 40, 60),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(ic, size: 38, color: cGrey),
            const SizedBox(height: 14),
            Text(t,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(color: cGrey, fontSize: 13, height: 1.7)),
          ]),
        ),
      );

  // ── تصويتاتي ──

  Widget _votesList(List votes) {
    if (votes.isEmpty) {
      return _empty(Ph.thumbsUp,
          'لم تصوّت بعد — شارك تجربتك مع أي مطعم أو طبق');
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      itemCount: votes.length,
      itemBuilder: (_, i) => _voteCard(votes[i] as Map<String, dynamic>),
    );
  }

  Widget _voteCard(Map<String, dynamic> v) {
    final pm = v['places'];
    if (pm is! Map<String, dynamic>) return const SizedBox.shrink();
    final p = Place.fromMap(pm);
    final dm = v['dishes'];
    final dishName = dm is Map ? dm['name_ar'] as String? : null;
    final dishImg = dm is Map ? dm['image_url'] as String? : null;
    final exp = (v['safety_experience'] as String?) ?? '';
    final stars = (v['star_rating'] as num?)?.toInt();
    final cm = (v['comment'] as String?)?.trim();
    final when = DateTime.tryParse('${v['visited_at'] ?? v['created_at']}');

    final isSafe = exp == 'SAFE_NO_SYMPTOMS';
    final isMild = exp == 'MILD_SYMPTOMS';
    final fg = isSafe ? cGreen : (isMild ? cAmber : cRed);
    final bg =
        isSafe ? cSafeBg : (isMild ? cAmberBg : cRedBg);
    final label = isSafe
        ? 'آمن — بلا أعراض'
        : isMild
            ? Content.t('vote.option.mild')
            : Content.t('vote.option.unsafe');
    final icon = isSafe
        ? Ph.checkCircleFill
        : isMild
            ? Ph.warningFill
            : Ph.warningCircleFill;

    return GestureDetector(
      onTap: () => _openPlace(p),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cBorder)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                // صورة الطبق إن كان التصويت على طبق، وإلا شعار المكان
                if (dishName != null)
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cTint,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: cBorder),
                      image: (dishImg != null && dishImg.trim().isNotEmpty)
                          ? DecorationImage(
                              image: NetworkImage(dishImg),
                              fit: BoxFit.cover)
                          : null,
                    ),
                    child: (dishImg != null && dishImg.trim().isNotEmpty)
                        ? null
                        : const Icon(Ph.forkKnife,
                            color: cGrey, size: 20),
                  )
                else
                  PlaceAvatar(p, size: 48),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(dishName ?? p.nameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: cDark)),
                        const SizedBox(height: 2),
                        Text(
                            dishName == null
                                ? '${p.cuisine ?? ''} · ${p.branch ?? ''}'
                                : p.nameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11.5, color: cGrey)),
                      ]),
                ),
                if (stars != null) ...[
                  const SizedBox(width: 6),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Ph.starFill,
                        size: 13, color: cGold),
                    const SizedBox(width: 3),
                    Text('$stars',
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: cDark)),
                  ]),
                ],
              ]),
              const SizedBox(height: 11),
              Row(children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                      color: bg, borderRadius: BorderRadius.circular(12)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, size: 12, color: fg),
                    const SizedBox(width: 4),
                    Text(label,
                        style: TextStyle(
                            color: fg,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ]),
                ),
                const Spacer(),
                if (when != null)
                  Text(_ago(when),
                      style: const TextStyle(fontSize: 11, color: cGrey)),
              ]),
              if (cm != null && cm.isNotEmpty) ...[
                const SizedBox(height: 9),
                Text(cm,
                    textAlign: TextAlign.start,
                    style: const TextStyle(
                        fontSize: 12.5, color: cDark, height: 1.65)),
              ],
            ]),
      ),
    );
  }

  // ── أضفتها ──

  Widget _subsList(List subs) {
    if (subs.isEmpty) {
      return _empty(Ph.mapPinPlus,
          'لم تضف مكاناً بعد — اضغط زر الإضافة وأضف مكاناً جرّبته');
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      itemCount: subs.length,
      itemBuilder: (_, i) => _subCard(subs[i] as Map<String, dynamic>),
    );
  }

  Widget _subCard(Map<String, dynamic> s) {
    final status = (s['status'] as String?) ?? 'pending';
    final logo = s['logo_url'] as String?;
    final when = DateTime.tryParse('${s['created_at']}');
    final types = {
      'restaurant': 'مطعم',
      'cafe': 'مقهى',
      'bakery': 'مخبز',
    };

    late final String label;
    late final Color fg;
    late final Color bg;
    late final IconData icon;
    switch (status) {
      case 'published':
        label = 'منشور';
        fg = cGreen;
        bg = cSafeBg;
        icon = Ph.checkCircleFill;
        break;
      case 'rejected':
        label = 'مرفوض';
        fg = cRed;
        bg = cRedBg;
        icon = Ph.xCircle;
        break;
      case 'archived':
        label = 'مؤرشف';
        fg = cGrey;
        bg = cBg;
        icon = Ph.package;
        break;
      default:
        label = 'قيد المراجعة';
        fg = cAmber;
        bg = cAmberBg;
        icon = Ph.clock;
    }

    return GestureDetector(
      onTap: () => _openSubmission(s),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cBorder)),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cBg,
              border: Border.all(color: cBorder),
              image: (logo != null && logo.trim().isNotEmpty)
                  ? DecorationImage(
                      image: NetworkImage(logo), fit: BoxFit.cover)
                  : null,
            ),
            child: (logo != null && logo.trim().isNotEmpty)
                ? null
                : const Icon(Ph.storefront,
                    color: cGrey, size: 22),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${s['name']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: cDark)),
                  const SizedBox(height: 2),
                  Text(
                      '${types[s['place_type']] ?? ''} · ${s['city'] ?? ''}'
                      '${when == null ? '' : ' · ${_ago(when)}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: cGrey)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                        color: bg, borderRadius: BorderRadius.circular(12)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, size: 12, color: fg),
                      const SizedBox(width: 4),
                      Text(label,
                          style: TextStyle(
                              color: fg,
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ]),
          ),
          if (s['resulting_place_id'] != null) ...[
            const SizedBox(width: 6),
            const Icon(Ph.caretLeft, size: 14, color: cGrey),
          ],
        ]),
      ),
    );
  }
}
