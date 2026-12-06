/// 서버 주소는 이 한 곳에서만 정한다(SPEC 5-17).
/// Android 에뮬레이터: flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8092
/// Chrome: 기본값 http://127.0.0.1:8092
class AppConfig {
  static const String apiBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: 'http://127.0.0.1:8092');

  /// 개발 확인용: 진행 중 커리어가 있어도 시작 화면을 랜딩으로 연다(디버그 빌드에서만, 데이터는 건드리지 않음).
  /// flutter run ... --dart-define=FORCE_LANDING=true
  static const bool forceLanding = bool.fromEnvironment('FORCE_LANDING');

  /// 시연용: 미리 만든 시연 커리어의 게스트로 시작한다(디버그 실행에서만 쓴다, docs/demo-data.md).
  /// flutter run ... --dart-define=DEMO_DEVICE_UUID=<시연 UUID>
  static const String demoDeviceUuid = String.fromEnvironment('DEMO_DEVICE_UUID');
}
