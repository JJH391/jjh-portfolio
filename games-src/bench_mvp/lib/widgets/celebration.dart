import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/motion.dart';

/// 번들 C: 은퇴 등급·카드 테두리 반짝임·폭죽, MVP 수상 효과(SPEC 4장 retired-card-border-shine,
/// retirement-grade-arrive). 모든 연출은 정해진 횟수만 돌고 멈춘다. "동작 줄이기"면 마지막 모습만 보여 준다.

/// 커리어 등급(앱에서 은퇴 요약 값으로 계산, 서버·DB 변경 없음).
/// S 레전드: MVP를 받았거나 최고 OVR 90 이상 / A 올스타: 최고 OVR 82 이상 또는 개인상 3개 이상
/// B 주전급: 최고 OVR 72 이상 또는 프로 200경기 이상 / C 롤 플레이어: 프로 경기 출전 / D 유망주: 프로 무대에 서지 못함
(String, String) careerGrade(Map<String, dynamic> r) {
  final peak = (r['peakOvr'] as num?)?.toInt() ?? 0;
  final awards = (r['awards'] as List? ?? []).map((a) => '$a').toList();
  final proGames = ((r['proTotals'] as Map?)?['games'] as num?)?.toInt() ?? 0;
  if (awards.any((a) => a.contains('MVP')) || peak >= 90) return ('S', '레전드');
  if (peak >= 82 || awards.length >= 3) return ('A', '올스타');
  if (peak >= 72 || proGames >= 200) return ('B', '주전급');
  if (proGames > 0) return ('C', '롤 플레이어');
  return ('D', '유망주');
}

/// 카드 테두리를 따라 빛이 3바퀴 돈다.
class ShineBorder extends StatefulWidget {
  final Widget child;
  final double radius;
  final Color color;
  const ShineBorder({super.key, required this.child, required this.radius, required this.color});

  @override
  State<ShineBorder> createState() => _ShineBorderState();
}

class _ShineBorderState extends State<ShineBorder> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _c.value = 1;
    } else {
      _c.repeat(count: 3).whenComplete(() {
        if (mounted) _c.value = 1;
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => CustomPaint(
        foregroundPainter: _ShinePainter(t: _c.value, radius: widget.radius, color: widget.color, done: !_c.isAnimating),
        child: child,
      ),
      child: widget.child,
    );
  }
}

class _ShinePainter extends CustomPainter {
  final double t;
  final double radius;
  final Color color;
  final bool done;
  _ShinePainter({required this.t, required this.radius, required this.color, required this.done});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1.5);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    if (done) {
      paint.color = color.withValues(alpha: .7);
    } else {
      paint.shader = SweepGradient(
        transform: GradientRotation(t * 2 * math.pi),
        colors: [color.withValues(alpha: 0), color, color.withValues(alpha: 0), color.withValues(alpha: 0)],
        stops: const [0, .08, .2, 1],
      ).createShader(rect);
    }
    canvas.drawRRect(rr, paint);
  }

  @override
  bool shouldRepaint(covariant _ShinePainter old) => old.t != t || old.done != done || old.color != color;
}

/// 등급 배지: 커지며 도착한다(retirement-grade-arrive).
class GradeBadge extends StatelessWidget {
  final String letter;
  final String label;
  const GradeBadge({super.key, required this.letter, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final high = letter == 'S' || letter == 'A';
    final badge = Semantics(
      label: '커리어 등급 $letter, $label',
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: high ? c.gold : c.g700, shape: BoxShape.circle),
            child: Text(letter, style: AppText.title.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: AppSpace.space2),
          Text(label, style: AppText.subtitle.copyWith(color: high ? c.gold : c.g300)),
        ]),
      ),
    );
    if (AppMotion.reduced(context)) return badge;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.elasticOut,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.scale(scale: 1.8 - .8 * v, alignment: Alignment.centerLeft, child: child),
      ),
      child: badge,
    );
  }
}

/// 폭죽: 한 번 터지고 사라진다. 누르는 데 방해되지 않는다.
class Fireworks extends StatefulWidget {
  final int seed;
  const Fireworks({super.key, this.seed = 9});

  @override
  State<Fireworks> createState() => _FireworksState();
}

class _FireworksState extends State<Fireworks> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  late final List<_Spark> _sparks = _make();
  bool _started = false;

  List<_Spark> _make() {
    final r = math.Random(widget.seed);
    final out = <_Spark>[];
    for (var burst = 0; burst < 3; burst++) {
      final center = Offset(.2 + r.nextDouble() * .6, .15 + r.nextDouble() * .35);
      final delay = burst * .18;
      for (var i = 0; i < 18; i++) {
        final a = i / 18 * 2 * math.pi + r.nextDouble() * .3;
        out.add(_Spark(center, a, .12 + r.nextDouble() * .1, delay, r.nextInt(3)));
      }
    }
    return out;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!AppMotion.reduced(context)) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return const SizedBox.shrink();
    final c = context.colors;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => _c.isCompleted
              ? const SizedBox.shrink()
              : CustomPaint(size: Size.infinite, painter: _FireworksPainter(_sparks, _c.value, [c.gold, c.blue, c.red])),
        ),
      ),
    );
  }
}

class _Spark {
  final Offset center;
  final double angle;
  final double reach;
  final double delay;
  final int color;
  _Spark(this.center, this.angle, this.reach, this.delay, this.color);
}

class _FireworksPainter extends CustomPainter {
  final List<_Spark> sparks;
  final double t;
  final List<Color> colors;
  _FireworksPainter(this.sparks, this.t, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    for (final s in sparks) {
      final local = ((t - s.delay) / (1 - s.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final ease = Curves.easeOutCubic.transform(local);
      final d = s.reach * size.shortestSide * ease;
      final pos = Offset(s.center.dx * size.width + math.cos(s.angle) * d,
          s.center.dy * size.height + math.sin(s.angle) * d + 30 * local * local);
      p.color = colors[s.color].withValues(alpha: (1 - local).clamp(0.0, 1.0));
      canvas.drawCircle(pos, 3.2 * (1 - local * .5), p);
    }
  }

  @override
  bool shouldRepaint(covariant _FireworksPainter old) => old.t != t;
}
