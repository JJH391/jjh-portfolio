# 벤치에서 NBA MVP까지 — 서버 없는 웹 체험판

원본: `12_숙련기술진흥원_앱개발/bench_mvp_transfer/bench_mvp` (Flutter 앱 + Spring Boot 서버)

바꾼 것
- `lib/local/` : 서버(Java) 규칙을 Dart로 옮긴 것. `LocalServer`가 앱의 요청을 네트워크 대신 받아 처리하고,
  기록은 브라우저 localStorage(`flutter.benchLocalDb_v1`)에 저장한다.
- `assets/server_data/` : 서버 `resources/data/*.json`을 복사한 것.
- `lib/main.dart` : `ApiClient`에 `LocalServer`를 연결.
- `lib/screens/splash_screen.dart` : 탭이 가려져 첫 프레임이 늦어도 4초 뒤 넘어가게.

다시 빌드하기 (폴더 경로에 한글이 있으면 분석기가 깨지므로 영문 경로로 복사해서)
```bash
rsync -a --exclude .dart_tool --exclude build ./ /tmp/bench/ && cd /tmp/bench
flutter build web --release --base-href /play/bench-mvp/ --no-web-resources-cdn
```
그 뒤 `build/web`에서 `canvaskit/*.symbols`, `skwasm*`, `wimp*`, `webparagraph`, `flutter_service_worker.js`를 지우고,
`index.html`의 base href를 `./`로 바꾼 다음 `jjh-site/public/play/bench-mvp/`로 복사한다.
