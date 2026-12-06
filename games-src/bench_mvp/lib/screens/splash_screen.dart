import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/app_settings.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../widgets/art_image.dart';
import 'start_gate.dart';

/// 스플래시(필수 1, api-spec 16장): 로고·앱 이름을 보여 주는 동안 게스트 시작과 설정(서버 값) 불러오기를 한다.
/// 서버에 연결하지 못하면 ApiClient가 NetworkGuard로 안내 후 종료한다. 그 밖의 오류(설정 표가 아직 없는 DB 등)는
/// 기기에 캐시한 설정으로 계속한다.
class SplashScreen extends StatefulWidget {
  final ApiClient api;
  final Duration minimum;

  /// 첫 프레임이 화면에 나타난 시점. 위젯 시험에서는 래스터 신호가 없으므로 바꿔 끼운다.
  @visibleForTesting
  static Future<void> Function() firstShown = () => WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  const SplashScreen({super.key, required this.api, this.minimum = const Duration(milliseconds: 1500)});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  /// 로고가 실제 화면에 그려진 뒤부터 최소 1.5초(필수 1). 게스트 시작·설정 불러오기가 끝나기 전에는 넘어가지 않는다.
  /// 디버그 첫 실행처럼 안드로이드가 첫 화면을 늦게 띄우면(에뮬레이터 +3.8초) Dart 시계만으로 세면
  /// 네이티브 첫 화면에 가려 1.5초가 지나가 버린다. 그래서 첫 프레임이 화면에 래스터된 뒤부터 센다.
  Future<void> _start() async {
    final firstFrame = Future<void>(() async {
      await SplashScreen.firstShown();
      await WidgetsBinding.instance.endOfFrame; // 로고 그림이 디코딩돼 그려진 다음 프레임까지
      await Future<void>.delayed(widget.minimum);
    }).timeout(const Duration(seconds: 4), onTimeout: () {}); // 웹 체험판: 탭이 가려져 프레임이 멈춰도 넘어가게
    var networkDown = false;
    try {
      await widget.api.ensureGuest();
      await AppSettings.syncFromServer(widget.api);
    } on ApiException catch (e) {
      networkDown = e.code == ApiException.network || e.code == ApiException.timeout;
    } catch (_) {}
    await firstFrame;
    // 연결이 안 되면 안내 다이얼로그(종료)만 남기고 다음 화면으로 가지 않는다(기능이 막힌 채 남지 않게)
    if (!mounted || networkDown) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: AppMotion.reduced(context) ? Duration.zero : const Duration(milliseconds: 250),
      pageBuilder: (_, _, _) => StartGate(api: widget.api),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bg,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Semantics(
            label: '앱 로고',
            child: ArtImage('splash_logo', height: 120, fallback: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: c.blue, borderRadius: BorderRadius.circular(AppRadius.radiusCard)),
              child: Icon(Icons.sports_basketball_rounded, size: 56, color: c.onBlue),
            )),
          ),
          const SizedBox(height: AppSpace.space5),
          Text('벤치에서\nNBA MVP까지', textAlign: TextAlign.center, style: AppText.title.copyWith(color: c.g900)),
          const SizedBox(height: AppSpace.space2),
          Text('고교 1학년, 벤치 끝자리에서 시작해요', style: AppText.bodySm.copyWith(color: c.g700)),
        ]),
      ),
    );
  }
}
