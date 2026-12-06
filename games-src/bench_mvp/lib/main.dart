import 'package:flutter/material.dart';

import 'config.dart';
import 'local/local_server.dart';
import 'screens/splash_screen.dart';
import 'screens/start_gate.dart';
import 'services/api_client.dart';
import 'services/app_settings.dart';
import 'services/network_guard.dart';
import 'services/session_store.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = await SessionStore.open();
  if (AppConfig.demoDeviceUuid.isNotEmpty) await session.useDevice(AppConfig.demoDeviceUuid);
  await AppSettings.load(); // 기기 캐시로 첫 화면 색·글자 크기를 먼저 맞춘다(깜빡임 방지)
  // 서버 없는 체험판: 서버 로직을 앱 안(LocalServer)에서 돌리고, 기록은 이 브라우저에만 저장한다.
  final local = await LocalServer.open();
  NetworkGuard.enabled = true;
  runApp(BenchMvpApp(api: ApiClient(baseUrl: LocalServer.baseUrl, session: session, client: local.client), splash: true));
}

class BenchMvpApp extends StatelessWidget {
  final ApiClient api;
  /// 실제 실행은 스플래시부터. 위젯 시험은 기존처럼 StartGate부터 검사한다.
  final bool splash;
  const BenchMvpApp({super.key, required this.api, this.splash = false});

  @override
  Widget build(BuildContext context) {
    // 화면 모드·글자 크기(필수 2·3)가 바뀌면 앱 전체를 다시 그린다
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppSettings.themeMode,
      builder: (context, mode, _) => ValueListenableBuilder<FontSize>(
        valueListenable: AppSettings.fontSize,
        builder: (context, font, _) => MaterialApp(
          title: '벤치에서 NBA MVP까지',
          debugShowCheckedModeBanner: false,
          navigatorKey: NetworkGuard.navigatorKey,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: mode,
          // 기기 글자 크기 설정 위에 앱 설정 배율을 곱한다
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final system = mq.textScaler.scale(1);
            return MediaQuery(data: mq.copyWith(textScaler: TextScaler.linear(system * font.scale)), child: child!);
          },
          home: splash ? SplashScreen(api: api) : StartGate(api: api),
        ),
      ),
    );
  }
}
