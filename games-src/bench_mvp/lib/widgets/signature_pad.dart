import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 서명 영역(SPEC F1, SPEC_UI 4-5): 점선 박스 최소 높이 160, 손가락/마우스로 그린다.
/// 획 길이가 너무 짧으면(점 몇 개) 서명으로 보지 않는다.
class SignatureController extends ChangeNotifier {
  final List<List<Offset>> strokes = [];
  Size size = Size.zero;

  static const minLength = 60.0; // 논리 픽셀. 짧은 점·톡 찍기는 서명이 아님

  double get totalLength {
    var sum = 0.0;
    for (final s in strokes) {
      for (var i = 1; i < s.length; i++) {
        sum += (s[i] - s[i - 1]).distance;
      }
    }
    return sum;
  }

  bool get isSigned => totalLength >= minLength;

  void start(Offset p) {
    strokes.add([p]);
    notifyListeners();
  }

  void extend(Offset p) {
    if (strokes.isEmpty) return start(p);
    strokes.last.add(p);
    notifyListeners();
  }

  void clear() {
    strokes.clear();
    notifyListeners();
  }

  /// PNG data URL(api-spec 4-5: PNG, 200KB 이하). 투명 배경 + 검은 선.
  Future<String> toPngDataUrl() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    _paintStrokes(canvas, strokes, const Color(0xFF000000));
    final w = size.width.ceil().clamp(1, 2000);
    final h = size.height.ceil().clamp(1, 2000);
    final image = await recorder.endRecording().toImage(w, h);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return 'data:image/png;base64,${base64Encode(bytes!.buffer.asUint8List())}';
  }
}

void _paintStrokes(Canvas canvas, List<List<Offset>> strokes, Color color) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  for (final s in strokes) {
    if (s.length == 1) {
      canvas.drawCircle(s.first, 1.5, paint..style = PaintingStyle.fill);
      paint.style = PaintingStyle.stroke;
      continue;
    }
    final path = Path()..moveTo(s.first.dx, s.first.dy);
    for (final p in s.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, paint);
  }
}

/// 서명 다시 보기: 그린 순서대로 선이 다시 그려진다(계약 완료 연출).
class SignatureReplay extends StatefulWidget {
  final List<List<Offset>> strokes;
  final Size size;
  final bool background;
  const SignatureReplay({super.key, required this.strokes, required this.size, this.background = true});

  @override
  State<SignatureReplay> createState() => _SignatureReplayState();
}

class _SignatureReplayState extends State<SignatureReplay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = 1;
    } else if (!_c.isAnimating && !_c.isCompleted) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// 서명이 그려진 부분만 잘라 가운데에 맞춘다(빈 여백 때문에 작게 보이지 않게).
  late final (List<List<Offset>>, Size) _cropped = () {
    final pts = widget.strokes.expand((s) => s);
    if (pts.isEmpty) return (widget.strokes, widget.size);
    var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
    for (final p in pts) {
      if (p.dx < l) l = p.dx;
      if (p.dy < t) t = p.dy;
      if (p.dx > r) r = p.dx;
      if (p.dy > b) b = p.dy;
    }
    const pad = 6.0;
    final origin = Offset(l - pad, t - pad);
    return (
      [for (final s in widget.strokes) [for (final p in s) p - origin]],
      Size((r - l) + pad * 2, (b - t) + pad * 2),
    );
  }();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (strokes, size) = _cropped;
    final art = FittedBox(
      child: SizedBox.fromSize(size: size, child: CustomPaint(painter: _ReplayPainter(strokes, _c, c.g900))),
    );
    return Semantics(
      label: '서명',
      image: true,
      child: widget.background
          ? Container(
              height: 120,
              padding: const EdgeInsets.all(AppSpace.space3),
              decoration: BoxDecoration(color: c.g50, borderRadius: BorderRadius.circular(AppRadius.radiusLg)),
              child: art,
            )
          : art,
    );
  }
}

class _ReplayPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final Animation<double> t;
  final Color ink;
  _ReplayPainter(this.strokes, this.t, this.ink) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    var total = 0.0;
    for (final s in strokes) {
      for (var i = 1; i < s.length; i++) {
        total += (s[i] - s[i - 1]).distance;
      }
    }
    var budget = total * Curves.easeInOut.transform(t.value);
    final paint = Paint()
      ..color = ink
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (budget <= 0) break;
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (var i = 1; i < s.length && budget > 0; i++) {
        final seg = (s[i] - s[i - 1]).distance;
        if (seg <= budget) {
          path.lineTo(s[i].dx, s[i].dy);
        } else {
          final p = Offset.lerp(s[i - 1], s[i], budget / seg)!;
          path.lineTo(p.dx, p.dy);
        }
        budget -= seg;
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_ReplayPainter old) => old.strokes != strokes || old.ink != ink;
}

class SignaturePad extends StatelessWidget {
  final SignatureController controller;
  final bool error;
  const SignaturePad({super.key, required this.controller, this.error = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '서명 영역',
      child: SizedBox(
        height: 160,
        child: LayoutBuilder(builder: (context, box) {
          controller.size = Size(box.maxWidth, 160);
          // 서명 칸 안에서 손가락을 대면 바로 서명이 이긴다(시트 스크롤이 위아래 획을 가져가던 문제, 2026-11-11 에뮬레이터)
          return RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              _ImmediatePan: GestureRecognizerFactoryWithHandlers<_ImmediatePan>(
                _ImmediatePan.new,
                (r) => r
                  ..onStart = ((d) => controller.start(d.localPosition))
                  ..onUpdate = ((d) => controller.extend(d.localPosition)),
              ),
            },
            child: CustomPaint(
              painter: _PadPainter(controller, border: error ? c.red : c.g300, ink: c.g900),
              child: ListenableBuilder(
                listenable: controller,
                builder: (_, _) => controller.strokes.isEmpty
                    ? Center(child: Text('여기에 서명해 주세요', style: AppText.body.copyWith(color: c.g500)))
                    : const SizedBox.expand(),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _PadPainter extends CustomPainter {
  final SignatureController controller;
  final Color border;
  final Color ink;
  _PadPainter(this.controller, {required this.border, required this.ink}) : super(repaint: controller);

  @override
  void paint(Canvas canvas, Size size) {
    // 점선 테두리
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppRadius.radiusLg));
    final dash = Paint()
      ..color = border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), dash);
      }
    }
    canvas.save();
    canvas.clipRRect(rrect);
    _paintStrokes(canvas, controller.strokes, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PadPainter old) => old.border != border || old.ink != ink;
}

/// 누르는 순간 경쟁에서 이기는 끌기 인식기(바깥 스크롤보다 서명이 먼저).
class _ImmediatePan extends PanGestureRecognizer {
  _ImmediatePan({super.debugOwner});

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
