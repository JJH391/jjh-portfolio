import 'package:flutter/material.dart';

import '../../models/creation.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/common.dart';

/// C4 집중 육성(SPEC C4, 부록 D C4, SPEC_UI 4-1). 1~2개, 3번째를 누르면 가장 먼저 고른 것이 해제된다.
class FocusStep extends StatefulWidget {
  final CreationDraft draft;
  final Candidate candidate;
  final VoidCallback onNext;
  const FocusStep({super.key, required this.draft, required this.candidate, required this.onNext});

  @override
  State<FocusStep> createState() => _FocusStepState();
}

/// 선택 규칙만 따로 둬서 시험한다.
List<String> toggleFocus(List<String> current, String attr) {
  if (current.contains(attr)) return [...current]..remove(attr);
  final next = [...current, attr];
  return next.length > 2 ? next.sublist(next.length - 2) : next;
}

class _FocusStepState extends State<FocusStep> {
  CreationDraft get d => widget.draft;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cand = widget.candidate;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.space5),
            children: [
              Text('${cand.styleName} · OVR ${cand.ovr}', style: AppText.bodySm.copyWith(color: c.g600)),
              const SizedBox(height: AppSpace.space1),
              Text('집중해서 키울 능력치를 골라 주세요', style: AppText.title.copyWith(color: c.g900)),
              const SizedBox(height: AppSpace.space2),
              Text('최대 2개까지 고를 수 있어요. 고른 능력치가 훨씬 빨리 자라고, 커리어 중 전환점에서 바꿀 수 있어요.',
                  style: AppText.bodySm.copyWith(color: c.g600)),
              const SizedBox(height: AppSpace.space5),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.space2),
                child: Column(
                  children: [
                    for (final a in attributes)
                      _FocusRow(
                        label: attributeLabels[a]!,
                        value: cand.attributes[a] ?? 0,
                        selected: d.trainingTargets.contains(a),
                        onTap: () => setState(() => d.trainingTargets = toggleFocus(d.trainingTargets, a)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.space3),
              Text(attributeHint, style: AppText.caption.copyWith(color: c.g600)),
            ],
          ),
        ),
        BottomCta(child: PrimaryButton(label: '다음', onPressed: d.trainingTargets.isEmpty ? null : widget.onNext)),
      ],
    );
  }
}

class _FocusRow extends StatelessWidget {
  final String label;
  final int value;
  final bool selected;
  final VoidCallback onTap;
  const _FocusRow({required this.label, required this.value, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      checked: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.select,
          height: 56,
          color: selected ? c.blue50 : c.card,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.spaceCardX),
          child: Row(
            children: [
              Expanded(child: Text(label, style: AppText.body.copyWith(color: c.g800, fontWeight: FontWeight.w600))),
              Text('$value', style: AppText.body.copyWith(color: selected ? c.blue : c.g700, fontWeight: FontWeight.w700)),
              const SizedBox(width: AppSpace.space4),
              SelectPop(
                selected: selected,
                child: Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    color: selected ? c.blue : c.g300, size: 24),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
