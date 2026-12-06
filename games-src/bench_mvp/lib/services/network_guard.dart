import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 네트워크 접속 불가(필수 4, api-spec 16장): 서버에 연결하지 못하면(시작 시·요청 중 모두)
/// "인터넷에 연결되지 않았어요" 다이얼로그를 한 번 띄우고, 확인을 누르면 앱을 종료한다(Android).
/// main()에서만 켠다(위젯 시험은 꺼진 채로 기존 오류 화면을 검사한다).
class NetworkGuard {
  NetworkGuard._();

  static final navigatorKey = GlobalKey<NavigatorState>();
  static bool enabled = false;
  static bool _showing = false;

  /// 시험에서 바꿀 수 있는 종료 동작.
  static Future<void> Function() exitApp = () => SystemNavigator.pop();

  static void report() {
    if (!enabled || _showing) return;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    _showing = true;
    showDialog<void>(
      context: ctx,
      barrierDismissible: false,
      builder: (dialog) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('인터넷에 연결되지 않았어요'),
          content: const Text('서버에 연결할 수 없어 앱을 종료합니다. 연결을 확인한 뒤 다시 실행해 주세요.'),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.of(dialog).pop();
                _showing = false;
                await exitApp();
              },
              child: const Text('확인'),
            ),
          ],
        ),
      ),
    );
  }
}
