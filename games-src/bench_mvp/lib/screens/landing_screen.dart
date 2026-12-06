import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../widgets/career_exists_sheet.dart';
import '../widgets/common.dart';
import 'create/create_flow.dart';
import 'info/info_screens.dart';
import 'ranking_screen.dart';
import 'battle/battle_screens.dart';
import 'start_gate.dart';

/// L1 랜딩(SPEC 3장 L1). 랭킹 Top3는 2차 4묶음. 푸터 링크·공지는 6묶음.
class LandingScreen extends StatelessWidget {
  final ApiClient api;
  const LandingScreen({super.key, required this.api});

  static const _milestones = ['벤치', '데뷔', '첫 20득점', '우승', 'MVP'];
  static const _scenes = [
    '벤치 끝자리에서 첫 시즌을 기다리는 중',
    '드디어 코트에 첫발을 내디뎠어요',
    '첫 20득점, 이름이 알려지기 시작해요',
    '팀을 우승으로 이끌었어요',
    '시즌 MVP에 올랐어요',
  ];

  /// 진행 중 커리어가 있으면 4단계를 입력하기 전에 바로 알린다(CAREER_EXISTS 시트).
  /// 확인 요청이 실패하면 그대로 들어가고, 마지막 단계에서 서버가 다시 막는다.
  Future<void> _start(BuildContext context) async {
    var exists = false;
    try {
      await api.get('/api/career');
      exists = true;
    } on ApiException {
      exists = false;
    }
    if (!context.mounted) return;
    if (exists) return showCareerExistsSheet(context, api);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateFlow(api: api)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: MaxWidth(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space2, AppSpace.space5, AppSpace.space5),
                  children: [
                    // 번들 A: 원작처럼 랜딩 위쪽에도 공지·설정(진행 중 커리어가 없으므로 은퇴 항목은 없음)
                    TopActions(
                      api: api,
                      active: false,
                      onRestart: () => Navigator.of(context)
                          .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => StartGate(api: api)), (_) => false),
                    ),
                    Text('고교 1학년, 벤치 끝자리에서 시작해요', style: AppText.bodySm.copyWith(color: c.blueInk, fontWeight: FontWeight.w600)),
                    const SizedBox(height: AppSpace.space3),
                    Text('벤치에서\nNBA MVP까지', style: AppText.hero.copyWith(color: c.g900)),
                    const SizedBox(height: AppSpace.space3),
                    Text('한 시즌의 활약과 선택이 쌓여 커리어가 돼요. 데뷔, 국가대표, MVP까지 도전해 보세요.',
                        style: AppText.body.copyWith(color: c.g600)),
                    const SizedBox(height: AppSpace.space6),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 랜딩 히어로(SPEC 4장): 5단계 장면이 바뀌며 반복되고 진행선이 채워진다.
                          // 픽셀 그림이 아직 없어 테마 색·아이콘으로 그린다.
                          const _HeroStory(labels: _milestones, scenes: _scenes),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.space3),
                    TodayTopCard(api: api),
                    const SizedBox(height: AppSpace.space5),
                    _Footer(api: api),
                  ],
                ),
              ),
              BottomCta(
                child: PrimaryButton(
                  label: '새로운 인생 시작하기',
                  onPressed: () => _start(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroStory extends StatefulWidget {
  final List<String> labels;
  final List<String> scenes;
  const _HeroStory({required this.labels, required this.scenes});

  @override
  State<_HeroStory> createState() => _HeroStoryState();
}

class _HeroStoryState extends State<_HeroStory> with SingleTickerProviderStateMixin {
  // 단계마다 2.3초씩 장면이 바뀌고, 마지막(MVP) 뒤에는 처음(벤치)으로 돌아가 반복한다.
  // 모션 줄이기면 움직임 없이 마지막 단계만 보여 준다.
  static const _perStage = 2300;
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(milliseconds: _perStage * widget.labels.length));

  bool _precached = false;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 장면 그림 5장을 미리 읽어 둔다(처음 보일 때 빈칸이 생기지 않게). Image.asset과 같은 크기 키를 쓴다.
    if (!_precached) {
      _precached = true;
      final loads = [
        for (final f in _Scene.files)
          precacheImage(ResizeImage(AssetImage(f), height: _Scene.decodeHeight), context, onError: (_, _) {}),
      ];
      // 첫 장면(벤치) 그림이 준비된 뒤에 순환을 시작한다(웹 첫 실행에서 빈칸으로 시간이 흐르지 않게).
      // 3초 안에 못 읽으면 그냥 시작한다.
      // 모션 줄이기면 순환하지 않으므로 기다릴 필요가 없다.
      if (AppMotion.reduced(context)) {
        _ready = true;
      } else {
        loads.first.timeout(const Duration(seconds: 3), onTimeout: () {}).whenComplete(() {
          if (!mounted) return;
          _ready = true;
          if (!AppMotion.reduced(context) && !_c.isAnimating) _c.repeat();
        });
      }
    }
    if (AppMotion.reduced(context)) {
      _c.stop();
      _c.value = (widget.labels.length - 1) / widget.labels.length;
    } else if (_ready && !_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// 단계(점·이름)를 누르면 그 장면으로 바로 가고, 거기서부터 다시 자동으로 이어진다. 그림을 누르면 다음 장면.
  void _jump(int i) {
    final n = widget.labels.length;
    _c.value = (i % n) / n;
    if (!AppMotion.reduced(context)) _c.repeat();
  }

  int get _stage => (_c.value * widget.labels.length).floor().clamp(0, widget.labels.length - 1);

  /// 손가락으로 누르기 쉽게 주변까지 누름 영역을 넓힌다.
  Widget _tap(int i, Widget child) => Semantics(
        button: true,
        label: '${widget.labels[i]} 장면 보기',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _jump(i),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10), child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = widget.labels.length;
    final reduced = AppMotion.reduced(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final progress = _c.value * n; // 0 → n
        final stage = progress.floor().clamp(0, n - 1);
        final local = reduced ? 1.0 : progress - stage; // 단계 안의 진행(0~1)
        return Column(
          children: [
            SizedBox(
              // 그림 176 + 간격 + 문구 두 줄 자리. 글자 크기 설정(최대 1.3배)에 맞춰 늘어난다(필수 3)
              height: 184 + MediaQuery.textScalerOf(context).scale(15) * 1.467 * 2,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 380),
                switchInCurve: AppMotion.ease,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(a), child: child),
                ),
                child: GestureDetector(
                  key: ValueKey(stage),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _jump(_stage + 1),
                  child: _Scene(stage: stage, t: local, caption: widget.scenes[stage]),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.space2),
            Row(
              children: [
                for (var i = 0; i < n; i++) ...[
                  if (i > 0)
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(1),
                        child: LinearProgressIndicator(
                          // 지난 구간은 꽉 차 있고, 지금 단계로 오는 구간은 단계 시작 0.35 동안 차오른다.
                          value: i < stage ? 1 : (i == stage ? (local / .35).clamp(0, 1).toDouble() : 0),
                          minHeight: 2,
                          backgroundColor: c.g200,
                          color: c.blue,
                        ),
                      ),
                    ),
                  _tap(i, AnimatedContainer(
                    duration: AppMotion.select,
                    width: i == stage ? 14 : 10,
                    height: i == stage ? 14 : 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i <= stage ? c.blue : c.g200,
                      border: i == stage ? Border.all(color: c.blue50, width: 3) : null,
                    ),
                  )),
                ],
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < n; i++)
                  _tap(
                    i,
                    Text(widget.labels[i],
                        style: AppText.label.copyWith(
                            color: i == stage ? c.g900 : c.g500, fontWeight: i == stage ? FontWeight.w800 : FontWeight.w600)),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// 단계별 장면. assets/images/landing의 픽셀 그림을 단계에 맞게 살짝 움직인다. t(0~1)는 단계 안의 진행.
/// 그림을 못 읽으면 테마 색·아이콘 그림으로 대신한다.
class _Scene extends StatelessWidget {
  final int stage;
  final double t;
  final String caption;
  const _Scene({required this.stage, required this.t, required this.caption});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wave = math.sin(t * math.pi * 4); // 단계 안에서 두 번 오르내림
    final art = _picture(context, wave, _iconArt(context, wave));
    return Column(
      children: [
        Expanded(child: FittedBox(child: SizedBox(height: 176, width: 220, child: Center(child: art)))),
        const SizedBox(height: AppSpace.space2),
        Text(caption, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: AppText.body.copyWith(color: c.g800, fontWeight: FontWeight.w700)),
      ],
    );
  }

  static const decodeHeight = 528;
  static const files = [
    'assets/images/landing/landing_1_bench.png',
    'assets/images/landing/landing_2_debut.png',
    'assets/images/landing/landing_3_score20.png',
    'assets/images/landing/landing_4_champion.png',
    'assets/images/landing/landing_5_mvp.png',
  ];

  /// 단계별 움직임: 벤치는 살짝 흔들림, 데뷔는 드리블하듯 통통, 슛은 점프, 우승은 들썩, MVP는 숨 쉬듯 커졌다 작아짐.
  Widget _picture(BuildContext context, double wave, Widget fallback) {
    final image = Image.asset(
      files[stage],
      height: 176,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium, // 큰 원본을 줄여 보여 주므로 none이면 계단이 생긴다
      cacheHeight: decodeHeight,
      semanticLabel: caption,
      errorBuilder: (_, _, _) => fallback,
    );
    return switch (stage) {
      0 => Transform.rotate(angle: wave * .02, alignment: Alignment.bottomCenter, child: image),
      1 => Transform.translate(offset: Offset(wave * 3, -wave.abs() * 5), child: image),
      2 => Transform.translate(offset: Offset(0, -wave.abs() * 10), child: image),
      3 => Transform.translate(offset: Offset(0, -wave.abs() * 7), child: Transform.scale(scale: 1 + wave.abs() * .03, child: image)),
      _ => Transform.scale(scale: 1 + wave * .035, child: image),
    };
  }

  Widget _iconArt(BuildContext context, double wave) {
    final c = context.colors;
    return switch (stage) {
      // 벤치: 의자에 앉아 살짝 흔들림
      0 => Transform.rotate(
          angle: wave * .04,
          child: Stack(alignment: Alignment.center, children: [
            Icon(Icons.event_seat_rounded, size: 76, color: c.g400),
            Positioned(
              top: 6,
              child: _Jersey(color: c.inkNavy, ink: c.gold),
            ),
          ]),
        ),
      // 데뷔: 공이 튀어 오른다
      1 => Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          Transform.translate(
            offset: Offset(0, -wave.abs() * 34),
            child: Icon(Icons.sports_basketball_rounded, size: 52, color: c.gold),
          ),
          Container(width: 44 - wave.abs() * 14, height: 6, decoration: BoxDecoration(color: c.g200, borderRadius: BorderRadius.circular(3))),
        ]),
      // 첫 20득점: 숫자가 톡 커지고 불꽃
      2 => Row(mainAxisSize: MainAxisSize.min, children: [
          Transform.scale(
            scale: 1 + (1 - Curves.easeOutBack.transform((t * 3).clamp(0, 1).toDouble())) * -.4,
            child: Text('20', style: AppText.hero.copyWith(fontSize: 56, color: c.blue)),
          ),
          Transform.translate(
            offset: Offset(0, wave * 4),
            child: Icon(Icons.local_fire_department_rounded, size: 40, color: c.red),
          ),
        ]),
      // 우승: 트로피 위로 색종이가 떨어진다
      3 => Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          for (var i = 0; i < 9; i++)
            Positioned(
              left: 18.0 + i * 13,
              top: -10 + ((t * 120 + i * 37) % 110),
              child: Transform.rotate(
                angle: t * 6 + i,
                child: Container(width: 6, height: 10, color: [c.blue, c.red, c.gold][i % 3]),
              ),
            ),
          Transform.translate(offset: Offset(0, -wave.abs() * 6), child: Icon(Icons.emoji_events_rounded, size: 84, color: c.gold)),
        ]),
      // MVP: 후광이 돌고 별이 빛난다
      _ => Stack(alignment: Alignment.center, children: [
          Transform.rotate(
            angle: t * math.pi,
            child: Icon(Icons.wb_sunny_outlined, size: 112, color: c.gold50),
          ),
          Transform.scale(scale: 1 + wave * .06, child: Icon(Icons.workspace_premium_rounded, size: 72, color: c.gold)),
        ]),
    };
  }
}

class _Jersey extends StatelessWidget {
  final Color color;
  final Color ink;
  const _Jersey({required this.color, required this.ink});

  @override
  Widget build(BuildContext context) => Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        child: Text('9', style: AppText.button.copyWith(color: ink)),
      );
}
/// 랜딩 푸터(SPEC L1, D-5): 서비스 링크와 권리 문구.
class _Footer extends StatelessWidget {
  final ApiClient api;
  const _Footer({required this.api});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: AppSpace.space1, children: [
        TextButton(onPressed: () => go(RankingScreen(api: api)), child: const Text('랭킹')),
        TextButton(onPressed: () => openBattle(context, api), child: const Text('대결')),
        TextButton(onPressed: () => go(ContentPageScreen(api: api, slug: 'about', title: '서비스 소개')), child: const Text('서비스 소개')),
        TextButton(onPressed: () => go(GameGuideScreen(api: api)), child: const Text('게임 가이드')),
        TextButton(onPressed: () => go(GuideListScreen(api: api)), child: const Text('공략')),
        TextButton(onPressed: () => showNoticesSheet(context, api), child: const Text('패치노트')),
        TextButton(onPressed: () => go(ContentPageScreen(api: api, slug: 'privacy', title: '개인정보처리방침')), child: const Text('개인정보처리방침')),
        TextButton(onPressed: () => go(ContentPageScreen(api: api, slug: 'terms', title: '이용약관')), child: const Text('이용약관')),
        TextButton(onPressed: () => go(ContentPageScreen(api: api, slug: 'contact', title: '문의')), child: const Text('문의')),
      ]),
      Text('구단·대회 명칭과 로고의 권리는 각 권리자에게 있습니다.', style: AppText.caption.copyWith(color: c.g600)),
    ]);
  }
}
