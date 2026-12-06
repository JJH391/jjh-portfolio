import 'package:flutter/material.dart';

import '../../models/format.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/art_image.dart';
import '../../widgets/common.dart';

/// N1 대표팀 발탁 풀스크린(SPEC N1, api-spec 13장 P26). 원형 국가 코드와 물결 링,
/// "소속팀에 집중"(false) / "대표팀 합류"(true)를 돌려준다. 뒤로 가기는 답하지 않은 것(null).
class NationalCallScreen extends StatefulWidget {
  final Map<String, dynamic> call;
  final String nickname;
  const NationalCallScreen({super.key, required this.call, required this.nickname});

  @override
  State<NationalCallScreen> createState() => _NationalCallScreenState();
}

class _NationalCallScreenState extends State<NationalCallScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _ring.stop();
    } else if (!_ring.isAnimating) {
      _ring.repeat();
    }
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final call = widget.call;
    final where = [call['host'] ?? '개최지 미정', call['dates'] ?? '세부 일정 미정'].join(' · ');
    return Scaffold(
      backgroundColor: c.card,
      body: SafeArea(
        child: MaxWidth(
          child: Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space6 * 2, AppSpace.space5, AppSpace.space5),
                children: [
                  SizedBox(
                    height: 160,
                    child: AnimatedBuilder(
                      animation: _ring,
                      builder: (context, _) => CustomPaint(
                        painter: _RingPainter(progress: _ring.value, color: c.blue),
                        child: Center(
                          child: CircleAvatar(
                            radius: 40,
                            backgroundColor: c.blue,
                            child: Text('${call['countryCode']}', style: AppText.title.copyWith(color: c.onBlue)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.space5),
                  Text('${call['countryName']} 국가대표', textAlign: TextAlign.center, style: AppText.bodySm.copyWith(color: c.g600)),
                  const SizedBox(height: AppSpace.space2),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${withJosa(widget.nickname, '가', '이')} '),
                      TextSpan(text: '대표팀에 발탁됐어요', style: TextStyle(color: c.blue)),
                    ]),
                    textAlign: TextAlign.center,
                    style: AppText.title.copyWith(color: c.g900),
                  ),
                  const SizedBox(height: AppSpace.space6),
                  AppCard(
                    child: Row(children: [
                      ArtImage('national_call', height: 56, fallback: Icon(Icons.public_rounded, color: c.blue, size: 32)),
                      const SizedBox(width: AppSpace.space3),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${call['name']}', style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
                          Text(where, style: AppText.caption.copyWith(color: c.g500)),
                          Text('예상 역할 · ${call['role']}', style: AppText.caption.copyWith(color: c.g600)),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: AppSpace.space3),
                  Text('합류하면 대회 기록이 커리어에 남아요. 거절하면 이번 대회에는 나가지 않아요.',
                      textAlign: TextAlign.center, style: AppText.caption.copyWith(color: c.g500)),
                ],
              ),
            ),
            BottomCta(
              child: Row(children: [
                Expanded(child: PrimaryButton(label: '소속팀에 집중', secondary: true, onPressed: () => Navigator.of(context).pop(false))),
                const SizedBox(width: AppSpace.space3),
                Expanded(child: PrimaryButton(label: '대표팀 합류', onPressed: () => Navigator.of(context).pop(true))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  _RingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final t = (progress + i / 3) % 1.0;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: (1 - t) * 0.35);
      canvas.drawCircle(center, 44 + t * 36, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.progress != progress || old.color != color;
}
