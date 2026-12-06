import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/art_image.dart';
import '../../widgets/common.dart';

/// "시즌 보내기"를 누른 뒤의 진행 연출(풀스크린).
/// 서버 요청(season/advance)과 동시에 단계 문구·진행 막대를 보여 주고, 둘 다 끝나면 닫힌다.
/// "건너뛰기"는 연출만 건너뛴다(응답이 아직이면 "시즌을 보내는 중이에요…"). 뒤로가기로 닫을 수 없다(SPEC_UI 2-12).
/// 결과: 성공이면 true, 실패면 ApiException을 돌려준다.
class SeasonPlayScreen extends StatefulWidget {
  final ApiClient api;
  final String header; // 예: "2027 시즌 · 용산고등학교"
  final bool pro;
  const SeasonPlayScreen({super.key, required this.api, required this.header, required this.pro});

  static const schoolPhases = [
    '새 시즌을 준비하고 있어요',
    '전반기 리그를 치르고 있어요',
    '후반기 리그를 치르고 있어요',
    '전국 대회에 나섰어요',
    '마지막 경기를 기다리고 있어요',
  ];
  static const proPhases = [
    '새 시즌 훈련 캠프에 들어갔어요',
    '정규리그 전반을 치르고 있어요',
    '주전 경쟁을 하고 있어요',
    '정규리그 후반을 치르고 있어요',
    '플레이오프를 기다리고 있어요',
  ];

  @override
  State<SeasonPlayScreen> createState() => _SeasonPlayScreenState();
}

class _SeasonPlayScreenState extends State<SeasonPlayScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  Object? _result; // true 또는 ApiException
  bool _closed = false;

  static const _art = [
    ("play_1_training", Icons.fitness_center_rounded),
    ("play_2_game", Icons.sports_basketball_rounded),
    ("play_3_drive", Icons.directions_run_rounded),
    ("play_4_tournament", Icons.stadium_rounded),
    ("play_5_waiting", Icons.hourglass_bottom_rounded),
  ];

  List<String> get _phases => widget.pro ? SeasonPlayScreen.proPhases : SeasonPlayScreen.schoolPhases;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _maybeClose();
    });
    unawaited(_request());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating && !_c.isCompleted) {
      _c.forward();
    }
  }

  Future<void> _request() async {
    try {
      await widget.api.post('/api/career/season/advance');
      _result = true;
    } on ApiException catch (e) {
      _result = e;
    }
    if (!mounted) return;
    // 오류는 연출을 기다리지 않고 바로 알린다.
    if (_result is ApiException) _c.value = 1;
    setState(() {});
    _maybeClose();
  }

  void _maybeClose() {
    if (_closed || _result == null || !_c.isCompleted || !mounted) return;
    _closed = true;
    Navigator.of(context).pop(_result);
  }

  void _skip() {
    _c.stop();
    _c.value = 1;
    setState(() {});
    _maybeClose();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: c.card,
        body: SafeArea(
          child: MaxWidth(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final v = _c.value;
                final waiting = v >= 1 && _result == null;
                final phase = (v * _phases.length).floor().clamp(0, _phases.length - 1);
                final title = waiting ? '시즌을 보내는 중이에요…' : _phases[phase];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space6, AppSpace.space5, 0),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(widget.header, style: AppText.caption.copyWith(color: c.g600)),
                        const SizedBox(height: AppSpace.space1),
                        AnimatedSwitcher(
                          duration: AppMotion.step,
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: SlideTransition(
                                position: Tween(begin: const Offset(0, .35), end: Offset.zero).animate(a), child: child),
                          ),
                          layoutBuilder: (cur, prev) => Stack(alignment: Alignment.centerLeft, children: [...prev, ?cur]),
                          child: Text(title, key: ValueKey(title), style: AppText.subtitle.copyWith(color: c.g900)),
                        ),
                        const SizedBox(height: AppSpace.space4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: v, // 단계 문구와 같은 속도로 차오른다
                            minHeight: 6,
                            backgroundColor: c.g100,
                            color: c.blue,
                            semanticsLabel: '시즌 진행',
                          ),
                        ),
                        const SizedBox(height: AppSpace.space2),
                        Text('${(v * 100).round()}%', style: AppText.caption.copyWith(color: c.g500)),
                      ]),
                    ),
                    // 단계마다 바뀌는 그림(사용자 준비, docs/image-prompts.md). 없으면 아이콘 원
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpace.space5),
                        child: AnimatedSwitcher(
                          duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.step,
                          child: ArtImage(_art[phase].$1, key: ValueKey(phase), icon: _art[phase].$2, semanticLabel: title),
                        ),
                      ),
                    ),
                    BottomCta(
                      child: PrimaryButton(label: '건너뛰기', secondary: true, onPressed: v >= 1 ? null : _skip),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
