import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// 기기 UUID와 토큰 보관(사용자 결정: shared_preferences). 토큰은 화면이나 로그에 쓰지 않는다.
class SessionStore {
  static const _deviceKey = 'deviceUuid';
  static const _tokenKey = 'accessToken';

  final SharedPreferences _prefs;
  SessionStore(this._prefs);

  static Future<SessionStore> open() async => SessionStore(await SharedPreferences.getInstance());

  /// 처음 실행이면 UUID v4를 만들어 저장한다(SPEC 0-3, api-spec 2-2).
  String deviceUuid() {
    final saved = _prefs.getString(_deviceKey);
    if (saved != null) return saved;
    final id = newUuidV4();
    _prefs.setString(_deviceKey, id);
    return id;
  }

  /// 시연용(DEMO_DEVICE_UUID): 정해 둔 기기 UUID로 바꾸고 이전 토큰은 버린다. 서버 데이터는 지우지 않는다.
  Future<void> useDevice(String uuid) async {
    if (_prefs.getString(_deviceKey) == uuid) return;
    await _prefs.setString(_deviceKey, uuid);
    await _prefs.remove(_tokenKey);
  }

  String? get token => _prefs.getString(_tokenKey);
  Future<void> saveToken(String token) => _prefs.setString(_tokenKey, token);
  Future<void> clearToken() => _prefs.remove(_tokenKey);

  /// 생성 위자드 임시 저장(SPEC_UI 2-5)과 지난 설정(SPEC C2 `setup-last`)용. 토큰은 여기에 넣지 않는다.
  Map<String, dynamic>? readJson(String key) {
    final text = _prefs.getString(key);
    if (text == null) return null;
    try {
      return jsonDecode(text) as Map<String, dynamic>;
    } on FormatException {
      return null;
    }
  }

  Future<void> writeJson(String key, Map<String, dynamic> value) => _prefs.setString(key, jsonEncode(value));
  Future<void> remove(String key) => _prefs.remove(key);

  static String newUuidV4([Random? random]) {
    final r = random ?? Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String hex(int from, int to) => b.sublist(from, to).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }
}
