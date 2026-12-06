import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

/// 글자 크기 4단계(api-spec 16장): 작게 0.9, 보통 1.0, 크게 1.15, 매우 크게 1.3.
enum FontSize {
  small('SMALL', '작게', 0.9),
  normal('NORMAL', '보통', 1.0),
  large('LARGE', '크게', 1.15),
  xlarge('XLARGE', '매우 크게', 1.3);

  final String code;
  final String label;
  final double scale;
  const FontSize(this.code, this.label, this.scale);

  static FontSize of(String? code) => values.firstWhere((f) => f.code == code, orElse: () => FontSize.normal);
}

/// 설정(api-spec 16장): 다크모드·글자 크기는 서버(user_settings)가 기준이고, 깜빡임을 막으려고 기기에도 마지막 값을 캐시한다.
/// 읽은 공지는 기기에만 저장한다(P28).
class AppSettings {
  AppSettings._();

  static final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);
  static final fontSize = ValueNotifier<FontSize>(FontSize.normal);
  static final readNotices = ValueNotifier<Set<int>>({});

  static const _modeKey = 'themeMode';
  static const _fontKey = 'fontSize';
  static const _readKey = 'readNotices';

  static ThemeMode _theme(String? code) =>
      switch (code?.toUpperCase()) { 'LIGHT' => ThemeMode.light, 'DARK' => ThemeMode.dark, _ => ThemeMode.system };

  static String _code(ThemeMode m) => switch (m) { ThemeMode.light => 'LIGHT', ThemeMode.dark => 'DARK', _ => 'SYSTEM' };

  /// 기기 캐시를 먼저 읽는다(스플래시 전에 첫 화면 색을 맞추기 위해).
  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      themeMode.value = _theme(p.getString(_modeKey));
      fontSize.value = FontSize.of(p.getString(_fontKey));
      readNotices.value = (p.getStringList(_readKey) ?? []).map(int.parse).toSet();
    } catch (_) {}
  }

  static Future<void> _cache() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_modeKey, _code(themeMode.value));
      await p.setString(_fontKey, fontSize.value.code);
    } catch (_) {}
  }

  /// 서버 값을 기준으로 맞춘다(스플래시에서 호출). 실패하면 예외를 그대로 던진다.
  static Future<void> syncFromServer(ApiClient api) async {
    final s = await api.get('/api/settings') as Map<String, dynamic>;
    themeMode.value = _theme(s['themeMode'] as String?);
    fontSize.value = FontSize.of(s['fontSize'] as String?);
    await _cache();
  }

  /// 즉시 전체 화면에 적용하고 서버에 저장한다. 서버 저장이 실패하면 이전 값으로 되돌리고 예외를 던진다.
  static Future<void> setThemeMode(ApiClient? api, ThemeMode mode) async {
    final before = themeMode.value;
    themeMode.value = mode;
    try {
      if (api != null) await api.put('/api/settings', {'themeMode': _code(mode)});
      await _cache();
    } catch (e) {
      themeMode.value = before;
      rethrow;
    }
  }

  static Future<void> setFontSize(ApiClient? api, FontSize size) async {
    final before = fontSize.value;
    fontSize.value = size;
    try {
      if (api != null) await api.put('/api/settings', {'fontSize': size.code});
      await _cache();
    } catch (e) {
      fontSize.value = before;
      rethrow;
    }
  }

  static Future<void> markRead(int id) async {
    readNotices.value = {...readNotices.value, id};
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_readKey, readNotices.value.map((e) => '$e').toList());
    } catch (_) {}
  }
}
