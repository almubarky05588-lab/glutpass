import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'core.dart';
import 'ph.dart';
import 'ui.dart';
import 'content.dart';
import 'push.dart';
import 'screens/home.dart';
import 'screens/account.dart';
import 'screens/saved.dart';
import 'screens/submit.dart';
import 'screens/map.dart';
import 'screens/onboarding.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: kUrl, anonKey: kKey);
  // الثلاثة تفشل بصمت ولا توقف الإقلاع
  await Content.load();
  await Cities.load();
  await Push.init();

  // عند فشل القراءة نفترض أنه رآها — تكرارها كل إقلاع أسوأ من تخطّيها
  bool seen = true;
  try {
    final p = await SharedPreferences.getInstance();
    seen = p.getBool(kOnboardingSeenKey) ?? false;
  } catch (_) {}

  runApp(App(showOnboarding: !seen));
}

class App extends StatefulWidget {
  final bool showOnboarding;
  const App({super.key, required this.showOnboarding});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late bool _onboarding = widget.showOnboarding;

  @override
  Widget build(BuildContext ctx) {
    final b = ThemeData(
      useMaterial3: true,
      fontFamily: 'ReadexPro',
      scaffoldBackgroundColor: cBg,
      colorScheme: ColorScheme.fromSeed(
          seedColor: cGreen, primary: cGreen, surface: Colors.white),
      appBarTheme:
          const AppBarTheme(systemOverlayStyle: SystemUiOverlayStyle.dark),
      bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)))),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              backgroundColor: cGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(56),
              textStyle: const TextStyle(
                  fontFamily: 'ReadexPro',
                  fontSize: 16,
                  fontWeight: FontWeight.w600),
              shape: const StadiumBorder())),
    );
    return MaterialApp(
      title: 'GlutPass',
      navigatorKey: navKey,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: b,
      builder: (_, c) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark,
          child: Directionality(textDirection: TextDirection.rtl, child: c!)),
      home: _onboarding
          ? OnboardingScreen(
              onFinish: () => setState(() => _onboarding = false))
          : const Shell(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  @override
  Widget build(BuildContext ctx) => ValueListenableBuilder<int>(
        valueListenable: shellTab,
        builder: (_, i, __) => Scaffold(
          backgroundColor: cBg,
          body: IndexedStack(index: i, children: const [
            HomeScreen(),
            MapScreen(),
            SavedScreen(),
            AccountScreen(),
          ]),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: cBorder))),
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).padding.bottom * .6),
            child: SizedBox(
              height: 66,
              child: Row(children: [
                _tab(i, 0, Ph.house, Ph.houseFill, 'الرئيسية'),
                _tab(i, 1, Ph.mapTrifold, Ph.mapTrifoldFill, 'الخريطة'),
                Expanded(
                  child: Center(
                    child: Semantics(
                      button: true,
                      label: 'أضف مكان',
                      child: Material(
                        color: cGreen,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.push(
                              ctx,
                              MaterialPageRoute(
                                  builder: (_) => const SubmitScreen())),
                          child: const SizedBox(
                              width: 54,
                              height: 54,
                              child: Icon(Ph.plus,
                                  color: Colors.white, size: 26)),
                        ),
                      ),
                    ),
                  ),
                ),
                _tab(i, 2, Ph.bookmarkSimple, Ph.bookmarkSimpleFill,
                    'المحفوظة'),
                _tab(i, 3, Ph.user, Ph.userFill, 'حسابي'),
              ]),
            ),
          ),
        ),
      );

  Widget _tab(int cur, int i, IconData ic, IconData fill, String t) {
    final on = cur == i;
    return Expanded(
      child: InkWell(
        onTap: () => shellTab.value = i,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(on ? fill : ic, size: 26, color: on ? cGreen : cGrey),
          const SizedBox(height: 2),
          Text(t,
              maxLines: 1,
              style: TextStyle(
                  fontSize: 11.5,
                  color: on ? cGreen : cGrey,
                  fontWeight: FontWeight.w500)),
        ]),
      ),
    );
  }
}

/// شاشة نص قانوني — تقرأ من لوحة التحكم
class LegalScreen extends StatelessWidget {
  final String title, bodyKey;
  const LegalScreen(this.title, this.bodyKey, {super.key});

  @override
  Widget build(BuildContext ctx) {
    final body = Content.t(bodyKey);
    return Scaffold(
      backgroundColor: cBg,
      body: SafeArea(
        child: Column(children: [
          TopBar(title),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      color: cTint, borderRadius: BorderRadius.circular(24)),
                  child: Text(
                      body.trim().isEmpty ? 'لم يُنشر هذا النص بعد.' : body,
                      textAlign: TextAlign.start,
                      style: const TextStyle(
                          fontSize: 14, color: cDark, height: 1.9)),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  void _snack(BuildContext ctx, String t) => ScaffoldMessenger.of(ctx)
      .showSnackBar(SnackBar(content: Text(t, style: const TextStyle(fontSize: 13))));

  Future<void> _open(BuildContext ctx, Uri uri, String fail) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && ctx.mounted) _snack(ctx, fail);
    } catch (_) {
      if (ctx.mounted) _snack(ctx, fail);
    }
  }

  /// صفحة التقييم في آبل. رقم التطبيق يُضبط من لوحة التحكم.
  Future<void> _rate(BuildContext ctx) async {
    final id = Content.t('app.ios_id').trim();
    if (id.isEmpty) {
      _snack(ctx, 'التقييم سيتاح بعد نشر التطبيق في المتجر');
      return;
    }
    await _open(
        ctx,
        Uri.parse('https://apps.apple.com/app/id$id?action=write-review'),
        'تعذّر فتح المتجر');
  }

  void _legal(BuildContext ctx, String titleKey, String bodyKey) {
    final t = Content.t(titleKey).split('\n').first.trim();
    Navigator.push(
        ctx, MaterialPageRoute(builder: (_) => LegalScreen(t, bodyKey)));
  }

  void _contact(BuildContext ctx) {
    final email = Content.t('contact.email').trim();
    final wa = Content.t('contact.whatsapp').replaceAll(RegExp(r'[^0-9]'), '');
    showModalBottomSheet<void>(
      context: ctx,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                    color: cBorder, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 18),
            const Text('تواصل مع الفريق',
                style: TextStyle(
                    fontFamily: 'Lalezar', height: 1.25, fontSize: 23, fontWeight: FontWeight.w400, color: cDark)),
            const SizedBox(height: 8),
            Text(Content.t('contact.body'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13, color: cGrey, height: 1.7)),
            const SizedBox(height: 18),
            if (wa.isNotEmpty)
              _sheetRow(sctx, Ph.whatsappLogo, 'واتساب', () {
                Navigator.pop(sctx);
                _open(
                    ctx,
                    Uri.parse('https://wa.me/$wa?text='
                        '${Uri.encodeComponent('مرحباً، بخصوص تطبيق GlutPass')}'),
                    'واتساب غير مثبّت على جهازك');
              }),
            if (email.isNotEmpty)
              _sheetRow(sctx, Ph.envelopeSimple, 'البريد الإلكتروني', () {
                Navigator.pop(sctx);
                _open(
                    ctx,
                    Uri.parse('mailto:$email?subject='
                        '${Uri.encodeComponent('ملاحظة على تطبيق GlutPass')}'),
                    'لا يوجد تطبيق بريد مُعدّ على جهازك');
              }),
            const SizedBox(height: 6),
            TextButton(
                onPressed: () => Navigator.pop(sctx),
                child: const Text('إغلاق',
                    style: TextStyle(color: cGrey, fontSize: 13.5))),
          ]),
        ),
      ),
    );
  }

  Widget _sheetRow(
          BuildContext ctx, IconData ic, String label, VoidCallback tap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
                color: cTint,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cBorder)),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: cSafeBg, borderRadius: BorderRadius.circular(11)),
                child: Icon(ic, size: 18, color: cGreen),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: cDark)),
              ),
              const Icon(Ph.caretLeft, size: 14, color: cGrey),
            ]),
          ),
        ),
      );

  /// صف في القائمة — الأيقونة يميناً والسهم يساراً كما في التصميم
  Widget _row(IconData ic, String label, VoidCallback tap) => InkWell(
        onTap: tap,
        child: Container(
          height: 60,
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: cBorder))),
          child: Row(children: [
            Icon(ic, size: 24, color: cGreen),
            const SizedBox(width: 14),
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: cDark)),
            ),
            const Icon(Ph.caretLeft, size: 18, color: cGrey),
          ]),
        ),
      );

  @override
  Widget build(BuildContext ctx) {
    final privacy = Content.t('legal.privacy').split('\n').first.trim();
    final terms = Content.t('legal.terms').split('\n').first.trim();
    return Scaffold(
      backgroundColor: cBg,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          const TopBar('عن التطبيق'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
              children: [
        const Center(child: GlutMark(width: 84)),
        const SizedBox(height: 12),
        Text('GlutPass', textAlign: TextAlign.center, style: display(34)),
        const Text('الإصدار 1.3.0',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: cGrey)),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(Content.t('about.body'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: cDark, height: 1.8)),
        ),
        const SizedBox(height: 26),
        _row(Ph.star, 'قيّم التطبيق في المتجر', () => _rate(ctx)),
        _row(Ph.shieldCheck,
            privacy.isEmpty ? 'سياسة الخصوصية' : privacy,
            () => _legal(ctx, 'legal.privacy', 'legal.privacy.body')),
        _row(Ph.fileText,
            terms.isEmpty ? 'شروط الاستخدام' : terms,
            () => _legal(ctx, 'legal.terms', 'legal.terms.body')),
        _row(Ph.whatsappLogo, 'تواصل مع الفريق', () => _contact(ctx)),
        const SizedBox(height: 22),
        const Text('صُنع بحب لمجتمع السيلياك في السعودية',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: cGrey)),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
