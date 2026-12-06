import 'package:flutter/material.dart';

import '../../models/creation.dart';
import '../../theme/app_theme.dart';
import '../../widgets/avatar_tile.dart';
import '../../widgets/common.dart';

/// 아바타 선택(SPEC C1, 부록 D C1: 25개, 4열, 간격 8, 모서리 16, 선택은 파란 테두리 2px, 기본 1번).
/// 사용자 결정에 따라 마지막 단계에 두고, 버튼을 누르면 확인 시트(C5)를 연다.
class AvatarStep extends StatefulWidget {
  final CreationDraft draft;
  final VoidCallback onNext;
  const AvatarStep({super.key, required this.draft, required this.onNext});

  @override
  State<AvatarStep> createState() => _AvatarStepState();
}

class _AvatarStepState extends State<AvatarStep> {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = widget.draft;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.space5),
            children: [
              Text('나의 농구 인생을 시작해요', style: AppText.bodySm.copyWith(color: c.g600)),
              const SizedBox(height: AppSpace.space1),
              Text('선수의 모습을 골라 주세요', style: AppText.title.copyWith(color: c.g900)),
              const SizedBox(height: AppSpace.space5),
              Center(
                child: Column(children: [
                  AvatarTile(avatarId: d.avatarId, name: d.trimmedName, size: 112),
                  const SizedBox(height: AppSpace.space2),
                  Text('내 선수의 모습', style: AppText.caption.copyWith(color: c.g600)),
                ]),
              ),
              const SizedBox(height: AppSpace.space5),
              GridView.count(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var id = 1; id <= avatarCount; id++)
                    GestureDetector(
                      onTap: () => setState(() => d.avatarId = id),
                      child: Semantics(
                        selected: id == d.avatarId,
                        button: true,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.radiusLg),
                            border: Border.all(color: id == d.avatarId ? c.blue : Colors.transparent, width: 2),
                          ),
                          child: LayoutBuilder(
                            builder: (_, box) => AvatarTile(avatarId: id, name: d.trimmedName, size: box.maxWidth, showNumber: true),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        BottomCta(child: PrimaryButton(label: '이 아바타로 할게요', onPressed: widget.onNext)),
      ],
    );
  }
}
