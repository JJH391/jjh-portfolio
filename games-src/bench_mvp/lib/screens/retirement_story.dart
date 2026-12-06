import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../widgets/art_image.dart';
import '../widgets/common.dart';

/// Z1 은퇴 스토리(SPEC Z1, api-spec 14장): 위쪽 5칸 진행 막대, 우상단 ×, 슬라이드 5장과 "다음".
/// ① 기간·은퇴 나이·등번호 ② 프로 통산 ③ 트로피 ④ 개인상 ⑤ 닮은 선수 + "요약 보기".
class RetirementStory extends StatefulWidget {
  final Map<String, dynamic> summary;
  const RetirementStory({super.key, required this.summary});

  /// 처음 은퇴 요약을 열 때 한 번만 자동으로 보여 준다(기기에 본 기록 저장).
  static final _opened = <Object?>{};

  static Future<void> showOnce(BuildContext context, Map<String, dynamic> summary) async {
    if (!_opened.add(summary['careerId'])) return; // 다시 그려져도 한 번만
    final key = 'retireStorySeen:${summary['careerId']}';
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool(key) == true) return;
      await p.setBool(key, true);
    } catch (_) {
      return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => RetirementStory(summary: summary)));
  }

  @override
  State<RetirementStory> createState() => _RetirementStoryState();
}

class _RetirementStoryState extends State<RetirementStory> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = widget.summary;
    final pro = r['proTotals'] as Map<String, dynamic>;
    final trophies = (r['trophies'] as List).cast<String>();
    final awards = (r['awards'] as List).cast<String>();
    final similar = r['similarPlayer'] as Map<String, dynamic>?;
    final best = similar?['best'] as Map<String, dynamic>?;
    final name = r['nickname'] as String;
    final slides = <Widget>[
      _Slide(art: "story_1_farewell", icon: Icons.sports_basketball_rounded,
          top: "${r["period"]} · ${r["retiredAge"]}세 은퇴", title: "$name 선수의 ${r["seasons"]}년 농구 인생이 끝났어요",
          stats: [("등번호", "${r["jerseyNumber"]}"), ("시즌", "${r["seasons"]}"), ("은퇴 나이", "${r["retiredAge"]}")]),
      _Slide(art: "story_2_stats", icon: Icons.bar_chart_rounded,
        top: "프로 통산",
        title: pro["games"] == 0 ? "프로 무대에는 서지 못했어요" : "${pro["games"]}경기에 나서 ${pro["points"]}득점 ${pro["assists"]}어시스트를 기록했어요",
        stats: [("평균 평점", "${pro["avgRating"] ?? "-"}"), ("최고 능력치", "${r["peakOvr"]}"), ("최고 시즌", "${r["peakOvrYear"] ?? "-"}")],
      ),
      // 트로피가 없으면 빈 받침대 그림(큰 트로피 그림과 "못했어요" 문구가 어긋나지 않게)
      _Slide(art: trophies.isEmpty ? "empty_trophy" : "story_3_trophy", icon: Icons.emoji_events_rounded,
          top: "트로피", title: trophies.isEmpty ? "트로피는 들지 못했어요" : "트로피를 ${trophies.length}번 들어 올렸어요", lines: trophies),
      _Slide(art: "story_4_award", icon: Icons.military_tech_rounded,
          top: "개인상", title: awards.isEmpty ? "개인상은 받지 못했어요" : "개인상을 ${awards.length}번 받았어요", lines: awards),
      _Slide(art: "story_5_lookalike", icon: Icons.people_alt_rounded,
        top: "닮은 선수",
        title: best == null ? "" : "$name 선수와 가장 닮은 선수는\n${best["name"]} · ${best["title"]}",
        body: best == null ? null : best["text"] as String?,
        stats: best == null ? const [] : [("닮은 정도", "${best["percent"]}%")],
      ),
    ];
    final last = _page == slides.length - 1;
    return Scaffold(
      backgroundColor: c.card,
      body: SafeArea(
        child: MaxWidth(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space3, AppSpace.space2, 0),
              child: Row(children: [
                for (var i = 0; i < slides.length; i++)
                  Expanded(
                    child: Container(
                      height: 4,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(color: i <= _page ? c.blue : c.g200, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                IconButton(tooltip: '닫기', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
              ]),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.step,
                child: KeyedSubtree(key: ValueKey(_page), child: slides[_page]),
              ),
            ),
            BottomCta(
              child: PrimaryButton(
                label: last ? '요약 보기' : '다음',
                onPressed: () => last ? Navigator.of(context).pop() : setState(() => _page++),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  final String art;
  final IconData icon;
  final String top;
  final String title;
  final String? body;
  final List<(String, String)> stats;
  final List<String> lines;
  const _Slide({required this.art, required this.icon, required this.top, required this.title, this.body,
      this.stats = const [], this.lines = const []});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final h = MediaQuery.sizeOf(context).height;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space5, AppSpace.space5, AppSpace.space5),
      children: [
        // 그림(사용자 준비, docs/image-prompts.md). 없으면 큰 아이콘 원
        Rise(index: 0, child: ArtImage(art, height: (h * .32).clamp(160.0, 300.0), icon: icon, semanticLabel: top)),
        const SizedBox(height: AppSpace.space5),
        Text(top, style: AppText.bodySm.copyWith(color: c.blueInk, fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpace.space2),
        Text(title, style: AppText.title.copyWith(color: c.g900)),
        if (body != null) ...[
          const SizedBox(height: AppSpace.space3),
          Text(body!, style: AppText.body.copyWith(color: c.g700)),
        ],
        if (stats.isNotEmpty) ...[
          const SizedBox(height: AppSpace.space4),
          Rise(
            index: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.space4, horizontal: AppSpace.space3),
              decoration: BoxDecoration(color: c.g50, borderRadius: BorderRadius.circular(AppRadius.radiusLg)),
              child: Row(children: [
                for (final s in stats)
                  Expanded(
                    child: Column(children: [
                      Text(s.$2, style: AppText.numberXl.copyWith(color: c.g900)),
                      const SizedBox(height: 2),
                      Text(s.$1, style: AppText.caption.copyWith(color: c.g600)),
                    ]),
                  ),
              ]),
            ),
          ),
        ],
        const SizedBox(height: AppSpace.space3),
        for (final (i, l) in lines.indexed)
          Rise(
            index: 2 + i,
            child: Container(
              margin: const EdgeInsets.only(bottom: AppSpace.space2),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.space4, vertical: AppSpace.space3),
              decoration: BoxDecoration(color: c.gold50, borderRadius: BorderRadius.circular(AppRadius.radiusSm)),
              child: Row(children: [
                Icon(icon, color: c.gold, size: 22),
                const SizedBox(width: AppSpace.space3),
                Expanded(child: Text(l, style: AppText.body.copyWith(color: c.g800, fontWeight: FontWeight.w600))),
              ]),
            ),
          ),
      ],
    );
  }
}
