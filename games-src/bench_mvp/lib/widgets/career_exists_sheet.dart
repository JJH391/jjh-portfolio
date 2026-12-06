import 'package:flutter/material.dart';

import '../screens/start_gate.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// CAREER_EXISTS(SPEC_UI 3-3): "이미 진행 중인 커리어가 있어요." 시트 + "이어하기".
/// 이어하기는 시작 화면 판정으로 돌아가 진행 중인 커리어 화면을 연다(개발용 FORCE_LANDING도 무시).
Future<void> showCareerExistsSheet(BuildContext context, ApiClient api) {
  return showAppSheet<void>(
    context,
    builder: (sheet) {
      final c = sheet.colors;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space5, AppSpace.space6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('이미 진행 중인 커리어가 있어요.', style: AppText.subtitle.copyWith(color: c.g900)),
              const SizedBox(height: AppSpace.space2),
              Text('새 커리어는 지금 커리어를 은퇴한 뒤에 시작할 수 있어요.', style: AppText.body.copyWith(color: c.g600)),
              const SizedBox(height: AppSpace.space6),
              Row(children: [
                Expanded(child: PrimaryButton(label: '닫기', secondary: true, onPressed: () => Navigator.of(sheet).pop())),
                const SizedBox(width: AppSpace.space3),
                Expanded(
                  child: PrimaryButton(
                    label: '이어하기',
                    onPressed: () => Navigator.of(sheet).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => StartGate(api: api, allowForceLanding: false)), (_) => false),
                  ),
                ),
              ]),
            ],
          ),
        ),
      );
    },
  );
}
