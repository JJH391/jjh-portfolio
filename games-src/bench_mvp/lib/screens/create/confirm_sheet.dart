import 'package:flutter/material.dart';

import '../../models/creation.dart';
import '../../theme/app_theme.dart';
import '../../widgets/avatar_tile.dart';
import '../../widgets/common.dart';

/// C5 생성 확인 시트(SPEC C5, 부록 D C5). ×, 스크림 터치, "다시 보기"로 닫히고 선택은 유지된다.
class ConfirmSheet extends StatefulWidget {
  final CreationDraft draft;
  final Candidate candidate;
  final Future<void> Function(BuildContext sheetContext) onStart;
  const ConfirmSheet({super.key, required this.draft, required this.candidate, required this.onStart});

  @override
  State<ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<ConfirmSheet> {
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      await widget.onStart(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = widget.draft;
    final cand = widget.candidate;
    final focus = d.trainingTargets.map((a) => attributeLabels[a]).join(', ');
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space3, AppSpace.space6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AvatarTile(avatarId: d.avatarId, name: d.trimmedName, size: 56),
                const SizedBox(width: AppSpace.space4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpace.space2,
                        children: [
                          Text(d.trimmedName, style: AppText.title.copyWith(color: c.g900)),
                          PositionBadge(d.position),
                        ],
                      ),
                      const SizedBox(height: AppSpace.space1),
                      Text('${cand.styleName} · 등번호 ${d.jerseyOrDefault} · 16세', style: AppText.bodySm.copyWith(color: c.g600)),
                    ],
                  ),
                ),
                const SheetCloseButton(),
              ],
            ),
            const SizedBox(height: AppSpace.space5),
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.space2),
              child: Column(children: [
                _row(c, '소속', d.schoolName ?? ''),
                _row(c, '국적 · 주손', '${countryLabel(d.nationality)} · ${handLabels[d.hand]}'),
                _row(c, '능력치 합 · OVR', '${cand.total} · ${cand.ovr}'),
                _row(c, '집중 육성', focus),
              ]),
            ),
            const SizedBox(height: AppSpace.space5),
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.space2),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: PrimaryButton(
                      label: '다시 보기',
                      secondary: true,
                      onPressed: _busy ? null : () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: AppSpace.space3),
                  Expanded(flex: 3, child: PrimaryButton(label: '고1 시즌 시작', loading: _busy, onPressed: _start)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(AppColors c, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.space2),
        child: Row(
          children: [
            Text(label, style: AppText.body.copyWith(color: c.g600)),
            const SizedBox(width: AppSpace.space4),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.right, style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
}
