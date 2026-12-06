import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/motion.dart';

/// SPEC_UI 1-5 공통 컴포넌트. 색은 모두 app_theme 토큰으로만 쓴다.

/// 콘텐츠 최대 너비 480, 넓으면 가운데 정렬(SPEC_UI 1-6).
class MaxWidth extends StatelessWidget {
  final Widget child;
  const MaxWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: child));
}

/// 높이 56, 모서리 16, 비활성 투명도 .4, 로딩 중 스피너(눌러도 무반응).
/// 눌림: blue-press 색 + 0.98로 살짝 축소(SPEC_UI 1-5).
class PrimaryButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool secondary;
  const PrimaryButton({super.key, required this.label, this.onPressed, this.loading = false, this.secondary = false});

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _down = false;

  void _setDown(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onPressed != null && !widget.loading;
    final pressed = _down && enabled;
    final bg = widget.secondary ? (pressed ? c.g200 : c.g100) : (pressed ? c.bluePress : c.blue);
    final fg = widget.secondary ? c.g800 : c.onBlue;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        onTapDown: enabled ? (_) => _setDown(true) : null,
        onTapUp: enabled ? (_) => _setDown(false) : null,
        onTapCancel: () => _setDown(false),
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedOpacity(
          duration: AppMotion.press,
          opacity: widget.onPressed == null && !widget.loading ? .4 : 1,
          child: AnimatedScale(
            scale: pressed && !AppMotion.reduced(context) ? .98 : 1,
            duration: AppMotion.press,
            curve: AppMotion.out,
            child: AnimatedContainer(
              duration: AppMotion.press,
              height: 56,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.radiusLg)),
              child: widget.loading
                  ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
                  : Text(widget.label, style: AppText.button.copyWith(color: fg)),
            ),
          ),
        ),
      ),
    );
  }
}

/// 화면 하단 고정 버튼 영역(좌우 20, 아래 안전영역 + 16).
class BottomCta extends StatelessWidget {
  final Widget child;
  const BottomCta({super.key, required this.child});

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space2, AppSpace.space5, AppSpace.space4),
          child: child,
        ),
      );
}

/// 생성 위자드 상단 4칸 막대. 현재 단계까지 파랑.
class StepIndicator extends StatelessWidget {
  final int current; // 1~4
  final int total;
  const StepIndicator({super.key, required this.current, this.total = 4});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '$total단계 중 $current단계',
      child: Row(
        children: [
          for (var i = 1; i <= total; i++) ...[
            if (i > 1) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: i <= current ? c.blue : c.g200,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 배경 card, 모서리 22, 안쪽 24/22. 처음 나타날 때 올라오며 페이드(t-rise), index만큼 늦게.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final int index;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpace.spaceCardX, vertical: AppSpace.space6),
    this.index = 0,
  });

  @override
  Widget build(BuildContext context) => Rise(
        index: index,
        child: Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(color: context.colors.card, borderRadius: BorderRadius.circular(AppRadius.radiusCard)),
          child: child,
        ),
      );
}

/// 트랙 높이 6, 모서리 3. 집중 육성(또는 강조)은 파랑.
/// 0에서 값까지 차오른다(ability-report-fill). index만큼 늦게 시작, instant면 바로 최종 상태.
class StatBar extends StatelessWidget {
  final String label;
  final int value;
  final bool highlight;
  final int index;
  final bool instant;
  const StatBar({super.key, required this.label, required this.value, this.highlight = false, this.index = 0, this.instant = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final target = (value / 100).clamp(0, 1).toDouble();
    final delay = AppMotion.stagger * index;
    final total = AppMotion.fill + delay;
    Widget bar(double v) => ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: v,
            minHeight: 6,
            backgroundColor: c.g100,
            color: highlight ? c.blue : c.g400,
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 56, child: Text(label, style: AppText.bodySm.copyWith(color: c.g700))),
          Expanded(
            child: instant || AppMotion.reduced(context)
                ? bar(target)
                : TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: target),
                    duration: total,
                    curve: Interval(delay.inMilliseconds / total.inMilliseconds, 1, curve: AppMotion.ease),
                    builder: (_, v, _) => bar(v),
                  ),
          ),
          SizedBox(
            width: 40,
            child: Text('$value', textAlign: TextAlign.right, style: AppText.body.copyWith(color: c.g800, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

/// 포지션 뱃지: blue-50 배경 + blue-ink 글씨, 높이 24, 모서리 8.
class PositionBadge extends StatelessWidget {
  final String text;
  const PositionBadge(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.space2),
        decoration: BoxDecoration(color: context.colors.blue50, borderRadius: BorderRadius.circular(AppRadius.radiusXs)),
        child: Center(widthFactor: 1, child: Text(text, style: AppText.label.copyWith(fontSize: 12, color: context.colors.blueInk))),
      );
}

/// g100 박스 + 은은한 반짝임(SPEC_UI 1-5 Skeleton).
class SkeletonBox extends StatefulWidget {
  final double height;
  const SkeletonBox({super.key, required this.height});

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!AppMotion.reduced(context) && !_c.isAnimating) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final x = _c.value * 3 - 1.5; // -1.5 → 1.5
        return Container(
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.radiusCard),
            gradient: LinearGradient(
              begin: Alignment(x - 1, 0),
              end: Alignment(x + 1, 0),
              colors: [c.g100, c.g50, c.g100],
            ),
          ),
        );
      },
    );
  }
}

/// 모서리 16, 2.5초 후 사라짐, toast 배경.
void showToast(BuildContext context, String message, {bool error = false}) {
  final c = context.colors;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    duration: const Duration(milliseconds: 2500),
    backgroundColor: c.toast,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.radiusLg)),
    content: Row(
      children: [
        Icon(error ? Icons.error_rounded : Icons.check_circle_rounded, color: error ? c.red : c.onBlue, size: 20),
        const SizedBox(width: AppSpace.space2),
        Expanded(child: Text(message, style: AppText.body.copyWith(color: c.onBlue))),
      ],
    ),
  ));
}

/// 위 모서리 28, 최대 높이 88%, 우상단 ×. 스크림 터치·뒤로가기로 닫힘.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) {
  final c = context.colors;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    backgroundColor: c.sheet,
    barrierColor: c.scrim,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88, maxWidth: 480),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.radiusSheet))),
    // t-sheet-in: .32s 아래에서 슬라이드 업
    sheetAnimationStyle: AppMotion.reduced(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(duration: AppMotion.sheetIn, curve: AppMotion.sheet, reverseDuration: Duration(milliseconds: 220)),
    builder: builder,
  );
}

/// 시트 우상단 × 버튼(44×44, 접근성 라벨 "닫기").
class SheetCloseButton extends StatelessWidget {
  const SheetCloseButton({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 44,
        height: 44,
        child: IconButton(
          tooltip: '닫기',
          icon: Icon(Icons.close_rounded, color: context.colors.g600),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      );
}
