// 서버 없는 체험판: 앱의 ApiClient가 보내는 요청을 네트워크 대신 여기서 받아 Services로 넘긴다.
// 원래 Spring Boot 컨트롤러의 경로·응답 코드·오류 모양을 따른다.
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'data.dart';
import 'services.dart';

class LocalServer {
  static const baseUrl = 'http://bench.local';
  final Services s;
  LocalServer(this.s);

  static Future<LocalServer> open() async {
    final results = await Future.wait([Db.open(), Catalog.load()]);
    final server = LocalServer(Services(results[0] as Db, results[1] as Catalog));
    server.s.ensureDemoRankings();
    await server.s.db.save();
    return server;
  }

  http.Client get client => MockClient(_handle);

  Future<http.Response> _handle(http.Request req) async {
    // 실제 서버처럼 한 박자 쉬어 화면의 로딩 표시가 자연스럽게 보이게 한다.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    try {
      final body = req.body.isEmpty ? null : jsonDecode(req.body);
      if (body != null && body is! Map<String, dynamic>) throw ApiProblem(400, 'BAD_REQUEST', '요청 형식과 필드 값을 확인하세요.');
      final r = _route(req.method, req.url, req.headers['authorization'] ?? req.headers['Authorization'], body as Map<String, dynamic>?);
      if (req.method != 'GET') await s.db.save();
      if (r.$2 == null) return http.Response('', r.$1);
      return _json(r.$1, r.$2);
    } on ApiProblem catch (p) {
      return _json(p.status, p.body());
    } catch (e) {
      return _json(500, {'code': 'INTERNAL_ERROR', 'message': '잠시 후 다시 시도해 주세요. ($e)', 'fieldErrors': {}});
    }
  }

  static http.Response _json(int status, Object? value) => http.Response.bytes(utf8.encode(jsonEncode(value)), status,
      headers: {'content-type': 'application/json; charset=utf-8'});

  String _user(String? auth) {
    if (auth == null || !auth.startsWith('Bearer local.')) throw ApiProblem(401, 'UNAUTHORIZED', '다시 시작해 주세요.');
    return auth.substring('Bearer local.'.length);
  }

  static int _id(String text) => int.tryParse(text) ?? (throw ApiProblem(400, 'VALIDATION_ERROR', '입력값을 확인하세요.'));

  (int, Object?) _route(String method, Uri url, String? auth, Map<String, dynamic>? body) {
    final path = url.path;
    final q = url.queryParameters;
    final m = '$method $path';
    if (m == 'POST /api/auth/guest') return (200, s.guest(body));

    // 로그인 없이 보는 정적 내용
    if (method == 'GET') {
      if (path == '/api/schools') return (200, s.schools(q['country']));
      if (path == '/api/game-guide' || path == '/api/leagues' || path.startsWith('/api/guides') || path.startsWith('/api/notices') ||
          path.startsWith('/api/pages/')) {
        return (200, s.content(path));
      }
      if (path == '/api/rankings/today-top') return (200, s.todayTop(5));
    }

    final u = _user(auth);
    switch (m) {
      case 'GET /api/rankings':
        return (200, s.board(u, q['date'], q['filter']));
      case 'GET /api/career':
        return (200, s.current(u));
      case 'POST /api/career':
        return (201, s.create(u, body));
      case 'DELETE /api/career':
        s.deleteActive(u);
        return (204, null);
      case 'GET /api/career/candidates':
        return (200, s.latestCandidates(u));
      case 'POST /api/career/candidates':
        return (201, s.drawCandidates(u, body));
      case 'GET /api/career/paths':
        return (200, s.paths(u));
      case 'POST /api/career/season/ack':
        return (200, s.ack(u));
      case 'POST /api/career/season/advance':
        return (200, s.advance(u));
      case 'GET /api/career/season/prepare':
        return (200, s.prepare(u));
      case 'GET /api/career/season/result':
        return (200, q['seasonNo'] == null ? s.lastResult(u) : s.resultFor(u, q['seasonNo']!));
      case 'GET /api/career/player':
        return (200, s.player(u));
      case 'GET /api/career/reactions':
        return (200, s.reactions(u, q['seasonNo'] == null ? null : _id(q['seasonNo']!)));
      case 'GET /api/career/records':
        return (200, s.records(u));
      case 'GET /api/career/standings':
        return (200, s.standings(u, q['seasonNo'] == null ? null : _id(q['seasonNo']!)));
      case 'GET /api/career/todo':
        return (200, s.todo(u));
      case 'GET /api/career/retirement':
        return (200, s.retirement(u, q['careerId'] == null ? null : _id(q['careerId']!)));
      case 'GET /api/career/turning-point':
        return (200, s.turningPoint(u));
      case 'POST /api/career/turning-point/choose':
        return (200, s.chooseTurningPoint(u, body));
      case 'GET /api/career/shop':
        return (200, s.shop(u));
      case 'POST /api/career/shop/buy':
        return (200, s.buy(u, body));
      case 'POST /api/career/military/apply':
        return (200, s.enlist(u, body));
      case 'POST /api/career/national/decision':
        return (200, s.nationalDecision(u, body));
      case 'POST /api/career/national/retire':
        return (200, s.retireNational(u));
      case 'POST /api/career/raise-request':
        return (200, s.raise(u));
      case 'POST /api/career/retire':
        return (200, s.retire(u));
      case 'GET /api/battles/opponents':
        return (200, s.opponents(u, q['myCareerId'] == null ? null : _id(q['myCareerId']!), q['page'] == null ? 0 : _id(q['page']!)));
      case 'POST /api/battles':
        return (201, s.fight(u, body));
      case 'GET /api/settings':
        return (200, s.settings(u));
      case 'PUT /api/settings':
        return (200, s.putSettings(u, body));
      case 'POST /api/feedback':
        return (201, s.feedback(u, body));
    }
    var x = RegExp(r'^/api/career/offers/(\d+)(/accept|/decline)?$').firstMatch(path);
    if (x != null) {
      final id = _id(x.group(1)!);
      if (method == 'GET' && x.group(2) == null) return (200, s.offerDetail(u, id));
      if (method == 'POST' && x.group(2) == '/accept') return (200, s.accept(u, id, body));
      if (method == 'POST' && x.group(2) == '/decline') return (200, s.decline(u, id));
    }
    x = RegExp(r'^/api/battles/(\d+)$').firstMatch(path);
    if (x != null && method == 'GET') return (200, s.battle(u, _id(x.group(1)!)));
    throw ApiProblem(404, 'NOT_FOUND', '요청한 경로를 찾을 수 없습니다.');
  }
}
