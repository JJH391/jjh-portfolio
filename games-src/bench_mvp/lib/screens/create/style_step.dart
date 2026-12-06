import 'package:flutter/material.dart';

import '../../models/creation.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/common.dart';
import '../../widgets/error_state.dart';

/// C3 플레이 스타일(SPEC C3, 부록 D C3, SPEC_UI 4-1).
/// 후보는 서버가 만든 묶음을 그대로 보여 주고, 뒤로 갔다 와도 같은 후보와 선택을 유지한다.
class StyleStep extends StatefulWidget {
  final ApiClient api;
  final CreationDraft draft;
  final CandidateBatch? batch;
  final bool forceNew;
  final ValueChanged<CandidateBatch> onBatch;
  final VoidCallback onNext;

  const StyleStep({
    super.key,
    required this.api,
    required this.draft,
    required this.batch,
    required this.forceNew,
    required this.onBatch,
    required this.onNext,
  });

  @override
  State<StyleStep> createState() => _StyleStepState();
}

class _StyleStepState extends State<StyleStep> {
  CandidateBatch? _batch;
  Object? _error;
  bool _loading = false;

  CreationDraft get d => widget.draft;

  @override
  void initState() {
    super.initState();
    final b = widget.batch;
    if (b != null && !widget.forceNew && b.position == d.position && !b.expired) {
      _batch = b;
      _select(keep: true);
    } else {
      _load(fresh: widget.forceNew, expiredBefore: b != null && b.expired);
    }
  }

  /// fresh면 새로 뽑고(POST), 아니면 마지막 묶음(GET)을 먼저 본다. 없거나 만료·다른 포지션이면 새로 뽑는다.
  Future<void> _load({bool fresh = false, bool expiredBefore = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    if (expiredBefore && mounted) showToast(context, '후보가 만료됐어요. 다시 뽑을게요', error: true);
    try {
      CandidateBatch? b;
      if (!fresh) {
        try {
          final got = CandidateBatch.fromJson(await widget.api.get('/api/career/candidates') as Map<String, dynamic>);
          if (got.position == d.position && !got.expired) b = got;
        } on ApiException catch (e) {
          if (e.code != 'CANDIDATE_EXPIRED') rethrow;
        }
      }
      b ??= CandidateBatch.fromJson(
          await widget.api.post('/api/career/candidates', {'position': d.position}) as Map<String, dynamic>);
      if (!mounted) return;
      _batch = b;
      widget.onBatch(b);
      _select(keep: !fresh);
    } catch (e) {
      if (mounted) _error = e;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 처음엔 첫 번째 후보가 선택된다. keep이면 이전 선택이 이 묶음에 있을 때 유지.
  void _select({required bool keep}) {
    final list = _batch!.candidates;
    final current = keep ? list.where((c) => c.id == d.candidateId).firstOrNull : null;
    _choose(current ?? list.first);
  }

  void _choose(Candidate c) {
    if (d.candidateId != c.id) d.trainingTargets = [];
    d.candidateId = c.id;
    d.styleName = c.styleName;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = _batch;
    return Column(
      children: [
        Expanded(
          child: _error != null && !_loading
              ? ErrorState.fromError(_error, onRetry: () => _load())
              : ListView(
                  padding: const EdgeInsets.all(AppSpace.space5),
                  children: [
                    Text('${d.trimmedName} · ${positions[d.position]}', style: AppText.bodySm.copyWith(color: c.g600)),
                    const SizedBox(height: AppSpace.space1),
                    Text('플레이 스타일을 골라 주세요', style: AppText.title.copyWith(color: c.g900)),
                    const SizedBox(height: AppSpace.space2),
                    Text('세 후보 모두 능력치 합은 240이고, 분포만 달라요.', style: AppText.bodySm.copyWith(color: c.g600)),
                    const SizedBox(height: AppSpace.space5),
                    if (_loading || b == null)
                      for (var i = 0; i < 3; i++) ...[
                        const SkeletonBox(height: 110),
                        const SizedBox(height: AppSpace.space3),
                      ]
                    else
                      for (final cand in b.candidates) ...[
                        _CandidateCard(
                          candidate: cand,
                          selected: cand.id == d.candidateId,
                          onTap: () => setState(() => _choose(cand)),
                        ),
                        const SizedBox(height: AppSpace.space3),
                      ],
                    Center(
                      child: TextButton(
                        onPressed: _loading ? null : () => _load(fresh: true),
                        child: Text('다른 후보 보기', style: AppText.body.copyWith(color: c.g600, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
        ),
        BottomCta(
          child: PrimaryButton(
            label: '이 스타일로 할게요',
            onPressed: !_loading && b != null && d.candidateId != null ? widget.onNext : null,
          ),
        ),
      ],
    );
  }
}

/// 펼침/접힘 크기 변화. 모션 줄이기면 AnimatedSize 없이 바로 바꾼다(길이 0 AnimatedSize는 레이아웃 오류).
class _Expand extends StatelessWidget {
  final Widget child;
  const _Expand({required this.child});

  @override
  Widget build(BuildContext context) => AppMotion.reduced(context)
      ? child
      : AnimatedSize(duration: AppMotion.step, curve: AppMotion.ease, alignment: Alignment.topCenter, child: child);
}

/// 카드 하나가 라디오 버튼. 선택된 카드만 능력치 막대 6개를 펼친다(막대는 전부 파랑).
class _CandidateCard extends StatelessWidget {
  final Candidate candidate;
  final bool selected;
  final VoidCallback onTap;
  const _CandidateCard({required this.candidate, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      label: candidate.styleName,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.spaceCardX, vertical: AppSpace.space5),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(AppRadius.radiusCard),
            border: Border.all(color: selected ? c.blue : Colors.transparent, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(candidate.styleName, style: AppText.subtitle.copyWith(color: c.g900)),
                        const SizedBox(height: AppSpace.space1),
                        Text(candidate.keywords.join(' · '), style: AppText.bodySm.copyWith(color: c.g600)),
                      ],
                    ),
                  ),
                  SelectPop(
                    selected: selected,
                    child: Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                        color: selected ? c.blue : c.g300, size: 28),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.space3),
              // 선택된 카드만 펼쳐진다(아코디언). 펼칠 때 막대가 차오른다.
              _Expand(
                child: selected
                    ? Column(key: ValueKey('open${candidate.id}'), children: [
                        Divider(height: 1, color: c.g100),
                        const SizedBox(height: AppSpace.space2),
                        for (var i = 0; i < attributes.length; i++)
                          StatBar(
                              label: attributeLabels[attributes[i]]!,
                              value: candidate.attributes[attributes[i]] ?? 0,
                              highlight: true,
                              index: i),
                      ])
                    : _chips(c),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chips(AppColors c) {
    return Align(
      alignment: Alignment.centerLeft,
      child:
          Wrap(
            spacing: AppSpace.space2,
            children: [
              for (final a in candidate.topAttributes.take(2))
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.space3, vertical: 6),
                  decoration: BoxDecoration(color: c.blue50, borderRadius: BorderRadius.circular(AppRadius.radiusXs)),
                  child: Text('${attributeLabels[a]} ${candidate.attributes[a]}',
                      style: AppText.bodySm.copyWith(color: c.blueInk, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
    );
  }
}
