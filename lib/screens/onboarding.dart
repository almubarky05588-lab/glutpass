import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../content.dart';
import '../core.dart';
import '../ui.dart';

const kOnboardingSeenKey = 'onboarding_seen_v1';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinish;
  const OnboardingScreen({super.key, required this.onFinish});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _photos = ['interior', 'share'];
  final PageController _ctrl = PageController();
  int _i = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(kOnboardingSeenKey, true);
    } catch (_) {
      // فشل الحفظ لا يحبس المستخدم خارج التطبيق
    }
    widget.onFinish();
  }

  void _next() {
    if (_i < _photos.length - 1) {
      _ctrl.nextPage(
          duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext ctx) {
    final mq = MediaQuery.of(ctx);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(children: [
          Column(children: [
            Expanded(
              child: PageView.builder(
                controller: _ctrl,
                itemCount: _photos.length,
                onPageChanged: (v) => setState(() => _i = v),
                itemBuilder: (_, i) => LayoutBuilder(
                  builder: (_, box) => SingleChildScrollView(
                    child: Column(children: [
                      LeafHero(
                          height: box.maxHeight * .76,
                          shade: true,
                          image: Image.asset(img(_photos[i]),
                              fit: BoxFit.cover,
                              alignment: i == 0
                                  ? Alignment.bottomCenter
                                  : Alignment.topCenter)),
                      const SizedBox(height: 14),
                      Text(Content.t('onboarding.${i + 1}.title'),
                          textAlign: TextAlign.center, style: display(34)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(36, 8, 36, 12),
                        child: Text(Content.t('onboarding.${i + 1}.body'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 14, height: 1.7, color: cGrey)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                  _photos.length,
                  (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _i ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                            color: i == _i ? cGreen : cBorder,
                            borderRadius: BorderRadius.circular(4)),
                      )),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 22, 16, mq.padding.bottom + 16),
              child: FilledButton(
                  onPressed: _next,
                  child:
                      Text(_i == _photos.length - 1 ? 'ابدأ الآن' : 'التالي')),
            ),
          ]),
          PositionedDirectional(
            end: 16,
            top: mq.padding.top + 10,
            height: 38,
            child: PillChip('تخطي', false, _finish, off: Colors.white),
          ),
        ]),
      ),
    );
  }
}
