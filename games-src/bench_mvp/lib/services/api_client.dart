import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'session_store.dart';
import 'network_guard.dart';

/// 서버 오류 `{code, message, fieldErrors}`(api-spec 5장). 앱은 code로 문구를 고른다.
class ApiException implements Exception {
  final int status;
  final String code;
  final Map<String, String> fieldErrors;
  ApiException(this.status, this.code, [this.fieldErrors = const {}]);

  /// 응답이 아예 없는 경우(서버 꺼짐, 인터넷 끊김, 시간 초과).
  static const network = 'NETWORK';
  static const timeout = 'TIMEOUT';

  @override
  String toString() => 'ApiException($status, $code)';
}

/// 서버 API 한 곳. 토큰이 없거나 만료(401)면 같은 기기 UUID로 게스트 토큰을 다시 받고 1회만 재시도한다(SPEC_UI 3-2).
class ApiClient {
  final String baseUrl;
  final SessionStore session;
  final http.Client _http;
  final Duration timeout;

  ApiClient({required this.baseUrl, required this.session, http.Client? client, this.timeout = const Duration(seconds: 10)})
      : _http = client ?? http.Client();

  Future<void> ensureGuest() async {
    if (session.token == null) await startGuest();
  }

  /// POST /api/auth/guest. 반환값: 이번에 계정을 새로 만들었는지.
  Future<bool> startGuest() async {
    final res = await _send('POST', '/api/auth/guest', body: {'deviceUuid': session.deviceUuid()}, auth: false);
    final json = _decode(res) as Map<String, dynamic>;
    await session.saveToken(json['accessToken'] as String);
    return json['created'] as bool;
  }

  Future<dynamic> get(String path) => _authed('GET', path);
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _authed('POST', path, body: body);
  Future<dynamic> put(String path, Map<String, dynamic> body) => _authed('PUT', path, body: body);
  Future<dynamic> delete(String path) => _authed('DELETE', path);

  Future<dynamic> _authed(String method, String path, {Map<String, dynamic>? body}) async {
    await ensureGuest();
    var res = await _send(method, path, body: body);
    if (res.statusCode == 401) {
      await session.clearToken();
      await startGuest();
      res = await _send(method, path, body: body);
    }
    return _decode(res);
  }

  Future<http.Response> _send(String method, String path, {Map<String, dynamic>? body, bool auth = true}) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    final token = session.token;
    if (auth && token != null) headers['Authorization'] = 'Bearer $token';
    final req = http.Request(method, Uri.parse('$baseUrl$path'))..headers.addAll(headers);
    if (body != null) req.body = jsonEncode(body);
    try {
      final streamed = await _http.send(req).timeout(timeout);
      return await http.Response.fromStream(streamed);
    } on TimeoutException {
      NetworkGuard.report(); // 서버에 연결할 수 없으면 안내 후 앱 종료(필수 4)
      throw ApiException(0, ApiException.timeout);
    } on http.ClientException {
      NetworkGuard.report();
      throw ApiException(0, ApiException.network);
    }
  }

  dynamic _decode(http.Response res) {
    final text = utf8.decode(res.bodyBytes);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return text.isEmpty ? null : jsonDecode(text);
    }
    var code = 'HTTP_${res.statusCode}';
    var fields = <String, String>{};
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      code = json['code'] as String? ?? code;
      fields = (json['fieldErrors'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, '$v'));
    } catch (_) {}
    throw ApiException(res.statusCode, code, fields);
  }
}
