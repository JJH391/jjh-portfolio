import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../theme/app_theme.dart';

/// SPEC_UI 1-5 ErrorState, 3-1 문구. 서버 message는 화면에 그대로 쓰지 않는다.
class ErrorState extends StatelessWidget {
  final String title;
  final String description;
  final VoidCallback onRetry;

  const ErrorState({super.key, required this.title, required this.description, required this.onRetry});

  factory ErrorState.fromError(Object? error, {required VoidCallback onRetry}) {
    if (error is ApiException && error.code == ApiException.network) {
      return ErrorState(title: '인터넷에 연결되지 않았어요', description: '연결을 확인하고 다시 시도해 주세요.', onRetry: onRetry);
    }
    if (error is ApiException && error.code == ApiException.timeout) {
      return ErrorState(
          title: '응답이 늦어지고 있어요', description: '잠시 후 다시 시도해 주세요.', onRetry: onRetry);
    }
    return ErrorState(title: '일시적인 문제가 생겼어요', description: '잠시 후 다시 시도해 주세요.', onRetry: onRetry);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.space5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, size: 48, color: c.g400, semanticLabel: '오류'),
            const SizedBox(height: AppSpace.space4),
            Text(title, style: AppText.subtitle.copyWith(color: c.g900), textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.space2),
            Text(description, style: AppText.bodySm.copyWith(color: c.g600), textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.space5),
            SizedBox(
              height: 44,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: c.blue,
                  foregroundColor: c.onBlue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.radiusSm)),
                ),
                onPressed: onRetry,
                child: const Text('다시 시도'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
