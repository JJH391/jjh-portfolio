import 'package:flutter/material.dart';

/// 모션 토큰(SPEC 4장, design-system README "상태와 모션").
/// OS의 "애니메이션 제거"가 켜져 있으면 움직임 대신 바로 최종 상태를 보여 준다(SPEC_UI 2-10).
class AppMotion {
  static const ease = Cubic(.16, 1, .3, 1); // m-ease
  static const out = Cubic(.25, 1, .5, 1); // m-out
  static const sheet = Cubic(.3, .9, .3, 1);

  static const sheetIn = Duration(milliseconds: 320); // t-sheet-in
  static const rise = Duration(milliseconds: 550); // t-rise
  static const fill = Duration(milliseconds: 700); // ability-report-fill
  static const step = Duration(milliseconds: 280); // m-step-in / m-step-back
  static const select = Duration(milliseconds: 220); // m-select
  static const press = Duration(milliseconds: 120);
  static const stagger = Duration(milliseconds: 70); // 행마다 지연
  static const countUp = Duration(milliseconds: 900); // result-ovr-up

  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// 아래에서 올라오며 나타남(t-rise). index만큼 늦게 시작한다.
class Rise extends StatefulWidget {
  final Widget child;
  final int index;
  const Rise({super.key, required this.child, this.index = 0});

  @override
  State<Rise> createState() => _RiseState();
}

class _RiseState extends State<Rise> with SingleTickerProviderStateMixin {
  late final Duration _delay = AppMotion.stagger * widget.index;
  late final AnimationController _c = AnimationController(vsync: this, duration: AppMotion.rise + _delay);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 모션 줄이기가 켜지거나(연출 건너뛰기 포함) 이미 켜져 있으면 바로 최종 상태.
    if (AppMotion.reduced(context)) {
      _c.stop();
      _c.value = 1;
      return;
    }
    if (_c.isAnimating || _c.isCompleted) return;
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 지연은 타이머 대신 Interval로(시험에서 남는 타이머가 없게).
    final start = _delay.inMilliseconds / (AppMotion.rise + _delay).inMilliseconds;
    final t = CurvedAnimation(parent: _c, curve: Interval(start, 1, curve: AppMotion.ease));
    return FadeTransition(
      opacity: t,
      child: SlideTransition(position: Tween(begin: const Offset(0, .06), end: Offset.zero).animate(t), child: widget.child),
    );
  }
}

/// 숫자 카운트업(result-ovr-up). from → to.
class CountUp extends StatelessWidget {
  final int from;
  final int to;
  final TextStyle style;
  final Duration delay;
  final bool instant;
  const CountUp({super.key, required this.from, required this.to, required this.style, this.delay = Duration.zero, this.instant = false});

  @override
  Widget build(BuildContext context) {
    if (instant || AppMotion.reduced(context)) return Text('$to', style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: from.toDouble(), end: to.toDouble()),
      duration: AppMotion.countUp + delay,
      curve: Interval(delay.inMilliseconds / (AppMotion.countUp + delay).inMilliseconds, 1, curve: AppMotion.out),
      builder: (_, v, _) => Text('${v.round()}', style: style),
    );
  }
}

/// 선택 체크가 톡 커지며 나타남(m-select).
class SelectPop extends StatelessWidget {
  final bool selected;
  final Widget child;
  const SelectPop({super.key, required this.selected, required this.child});

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(selected),
      tween: Tween(begin: selected ? .6 : 1, end: 1),
      duration: AppMotion.select,
      curve: Curves.easeOutBack,
      builder: (_, s, c) => Transform.scale(scale: s, child: c),
      child: child,
    );
  }
}
