import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'core.dart';
import 'ph.dart';
import 'ui.dart';

/// خريطة قوقل تقبل الدبابيس كصور فقط، فنرسم شعار المكان على دبوس ملوّن.
final _cache = <String, BitmapDescriptor>{};

Future<ui.Image?> _load(ImageProvider p) {
  final done = Completer<ui.Image?>();
  final stream = p.resolve(ImageConfiguration.empty);
  late final ImageStreamListener l;
  void end(ui.Image? i) {
    if (!done.isCompleted) done.complete(i);
    stream.removeListener(l);
  }

  l = ImageStreamListener((i, _) => end(i.image), onError: (_, __) => end(null));
  stream.addListener(l);
  return done.future
      .timeout(const Duration(seconds: 8), onTimeout: () => null);
}

Future<BitmapDescriptor> placePin(Place p, {required bool on}) async {
  final key = '${p.id}|${p.logoUrl}|${p.badgeFg.toARGB32()}|$on';
  final hit = _cache[key];
  if (hit != null) return hit;

  const r = 3.0; // كثافة الرسم
  final box = on ? 52.0 : 42.0;
  const tail = 9.0, pad = 4.0;
  final w = box + pad * 2, h = box + tail + pad * 2;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)..scale(r);

  final outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(pad, pad, box, box), Radius.circular(box * .3));
  final shape = Path()
    ..addRRect(outer)
    ..moveTo(w / 2 - 8, pad + box - 1)
    ..lineTo(w / 2, pad + box + tail)
    ..lineTo(w / 2 + 8, pad + box - 1)
    ..close();
  c.drawShadow(shape, Colors.black, 3, true);
  c.drawPath(shape, Paint()..color = p.badgeFg);

  final inner = outer.deflate(3);
  c.drawRRect(inner, Paint()..color = Colors.white);
  final logo = p.logo == null ? null : await _load(p.logo!);
  final cat = catOf(p.searchText, p.type);
  final art = logo ??
      (cat == null ? null : await _load(AssetImage(img('c_${cat.key}'))));
  if (art != null) {
    c.save();
    c.clipRRect(inner);
    paintImage(
        canvas: c,
        rect: logo == null ? inner.outerRect.deflate(3) : inner.outerRect,
        image: art,
        fit: logo == null ? BoxFit.contain : BoxFit.cover,
        filterQuality: FilterQuality.medium);
    c.restore();
  } else {
    final t = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
            text: String.fromCharCode(Ph.forkKnife.codePoint),
            style: TextStyle(
                fontFamily: Ph.forkKnife.fontFamily,
                fontSize: box * .48,
                color: cGreen)))
      ..layout();
    t.paint(c, inner.center - Offset(t.width / 2, t.height / 2));
  }

  final out =
      await rec.endRecording().toImage((w * r).round(), (h * r).round());
  final data = await out.toByteData(format: ui.ImageByteFormat.png);
  final d = BitmapDescriptor.bytes(data!.buffer.asUint8List(),
      width: w, height: h);
  // شعار تعذّر تحميله لا يُحفظ، فيُعاد المحاولة لاحقًا
  if (p.logo == null || logo != null) _cache[key] = d;
  return d;
}
