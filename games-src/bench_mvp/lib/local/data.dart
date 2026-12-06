// 서버 없는 체험판: H2 DB 대신 쓰는 메모리 표 + 브라우저 저장(shared_preferences → localStorage),
// 그리고 서버 resources/data/*.json 정적 데이터(TeamDirectory, SchoolCatalog 등).
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'engine.dart';

typedef Row = Map<String, dynamic>;

class ApiProblem implements Exception {
  final int status;
  final String code, message;
  final Map<String, String> fields;
  ApiProblem(this.status, this.code, this.message, [this.fields = const {}]);
  Map<String, dynamic> body() => {'code': code, 'message': message, 'fieldErrors': fields};
}

ApiProblem invalid(String field, String message) => ApiProblem(400, 'VALIDATION_ERROR', '입력값을 확인하세요.', {field: message});
ApiProblem stateInvalid(String message) => ApiProblem(409, 'STATE_INVALID', message);

String nowIso() => DateTime.now().toIso8601String();
String todayIso() => DateTime.now().toIso8601String().substring(0, 10);

int numOf(Row r, String k) => (r[k] as num).toInt();
double dblOf(Row r, String k) => (r[k] as num).toDouble();

/// 메모리 표. 행은 snake_case 키를 쓰는 Map. id는 표마다 1부터 증가.
class Db {
  static const _key = 'benchLocalDb_v1';
  final Map<String, List<Row>> tables;
  final Map<String, int> seq;
  final SharedPreferences? _prefs;

  Db._(this.tables, this.seq, this._prefs);

  static Future<Db> open() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    final text = prefs?.getString(_key);
    if (text != null) {
      try {
        final j = jsonDecode(text) as Map<String, dynamic>;
        final t = (j['tables'] as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as List).map((e) => Map<String, dynamic>.from(e as Map)).toList()));
        final s = (j['seq'] as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as num).toInt()));
        return Db._(t, s, prefs);
      } catch (_) {}
    }
    return Db._({}, {}, prefs);
  }

  List<Row> t(String name) => tables.putIfAbsent(name, () => []);

  Row insert(String table, Row row) {
    final id = (seq[table] ?? 0) + 1;
    seq[table] = id;
    final r = <String, dynamic>{'id': id, 'created_at': nowIso(), ...row};
    t(table).add(r);
    return r;
  }

  Iterable<Row> where(String table, bool Function(Row) test) => t(table).where(test);
  Row? first(String table, bool Function(Row) test) => t(table).where(test).firstOrNull;
  int count(String table, bool Function(Row) test) => t(table).where(test).length;
  void delete(String table, bool Function(Row) test) => t(table).removeWhere(test);

  Future<void> save() async {
    try {
      await _prefs?.setString(_key, jsonEncode({'tables': tables, 'seq': seq}));
    } catch (_) {}
  }
}

// ---------- 정적 데이터 ----------

class School {
  final String id, country, level, name;
  final String? subtitle, logoUrl;
  School(this.id, this.country, this.level, this.name, this.subtitle, this.logoUrl);
}

class League {
  final String id, name, division, country;
  League(this.id, this.name, this.division, this.country);
}

class Team {
  final String id, league, name, shortName;
  final int strength;
  final String? logoUrl;
  Team(this.id, this.league, this.name, this.shortName, this.strength, this.logoUrl);
}

class Affiliation {
  final String id, name;
  final String? logoUrl, league;
  Affiliation(this.id, this.name, this.logoUrl, this.league);
}

class Catalog {
  late final List<School> schools;
  late final List<League> leagues;
  late final List<Team> teams;
  late final Map<String, List<CompetitionTemplate>> stages;
  late final List<GameEvent> events;
  late final Map<String, dynamic> reactions;
  late final List<Series> series;
  late final Map<String, dynamic> nationalKnown;
  late final Map<String, dynamic> nationalThresholds;
  late final List<Archetype> archetypes;
  late final Map<String, dynamic> content;

  static Future<Map<String, dynamic>> _json(String name) async =>
      jsonDecode(await rootBundle.loadString('assets/server_data/$name.json')) as Map<String, dynamic>;

  static Future<Catalog> load() async {
    final c = Catalog();
    final sc = await _json('schools');
    c.schools = [
      for (final s in (sc['schools'] as List).cast<Map<String, dynamic>>())
        School(s['id'], s['country'], s['level'], s['name'], s['subtitle'], s['logoFile'] == null ? null : '/static/schools/${s['logoFile']}'),
    ];
    final tm = await _json('teams');
    c.leagues = [for (final l in (tm['leagues'] as List).cast<Map<String, dynamic>>()) League(l['id'], l['name'], l['division'], l['country'])];
    c.teams = [
      for (final t in (tm['teams'] as List).cast<Map<String, dynamic>>())
        Team(t['id'], t['league'], t['name'], t['short'], (t['strength'] as num).toInt(), t['logoFile'] == null ? null : '/static/logos/${t['logoFile']}'),
    ];
    final cp = await _json('competitions');
    int i0(Map<String, dynamic> m, String k) => (m[k] as num?)?.toInt() ?? 0;
    c.stages = (cp['stages'] as Map<String, dynamic>).map((k, v) => MapEntry(k, [
          for (final x in (v as List).cast<Map<String, dynamic>>())
            CompetitionTemplate(x['key'], x['name'], x['type'], i0(x, 'games'), i0(x, 'teams'), i0(x, 'playoffTeams'),
                ((x['rounds'] as List?) ?? const []).cast<String>(), i0(x, 'minGames'), i0(x, 'maxGames')),
        ]));
    final ev = await _json('events');
    int? io(Object? v) => (v as num?)?.toInt();
    c.events = [
      for (final e in (ev['events'] as List).cast<Map<String, dynamic>>())
        () {
          final cond = (e['condition'] as Map<String, dynamic>?) ?? const {};
          return GameEvent(
            e['key'], e['kind'], e['title'], e['text'],
            EventCondition(io(cond['minAge']), io(cond['maxAge']), (cond['paths'] as List?)?.cast<String>(),
                (cond['positions'] as List?)?.cast<String>(), io(cond['focusYears']), io(cond['maxSeen']), (cond['chance'] as num?)?.toDouble()),
            [
              for (final ch in (e['choices'] as List).cast<Map<String, dynamic>>())
                EventChoice(ch['title'], ch['hint'],
                    ((ch['effects'] as Map<String, dynamic>?) ?? const {}).map((k, v) => MapEntry(k, (v as num).toInt())), ch['focus']),
            ],
            [
              for (final s in ((e['focusSets'] as List?) ?? const []).cast<Map<String, dynamic>>())
                FocusSet(s['name'], (s['targets'] as List).cast<String>(), s['hint']),
            ],
          );
        }(),
    ];
    c.reactions = await _json('reactions');
    final na = await _json('national');
    c.series = [
      for (final s in (na['series'] as List).cast<Map<String, dynamic>>())
        Series(s['type'], s['name'], s['firstYear'], s['every'], (s['countries'] as List).cast<String>(), s['minAge'], s['maxAge'],
            s['games'], s['aMatch'], s['priority']),
    ];
    c.nationalKnown = (na['editions'] as Map<String, dynamic>?) ?? {};
    c.nationalThresholds = na['selection'] as Map<String, dynamic>;
    final ar = await _json('archetypes');
    List<double> ds(Object? l) => [for (final x in (l as List)) (x as num).toDouble()];
    c.archetypes = [
      for (final a in (ar['archetypes'] as List).cast<Map<String, dynamic>>())
        Archetype(a['key'], a['name'], a['country'], a['position'], a['title'], a['text'], ds(a['attrs']), ds(a['perGame'])),
    ];
    c.content = await _json('content');
    return c;
  }

  // SchoolCatalog
  List<School> highSchools(String country) => schools.where((s) => s.country == country && s.level == 'HIGH').toList();
  List<School> universities(String country) => schools.where((s) => s.country == country && s.level == 'UNIVERSITY').toList();
  School? school(String id) => schools.where((s) => s.id == id).firstOrNull;

  // TeamDirectory
  Team? team(String id) => teams.where((t) => t.id == id).firstOrNull;
  List<Team> teamsIn(String league) => teams.where((t) => t.league == league).toList();
  League? league(String id) => leagues.where((l) => l.id == id).firstOrNull;

  Affiliation affiliation(String id) {
    final t = team(id);
    if (t != null) return Affiliation(id, t.name, t.logoUrl, t.league);
    if (id == 'national-KR') return Affiliation(id, '대한민국 국가대표', null, 'NATIONAL');
    if (id == 'national-US') return Affiliation(id, '미국 국가대표', null, 'NATIONAL');
    final s = school(id);
    if (s != null) return Affiliation(id, s.name, s.logoUrl, null);
    return Affiliation(id, id, null, null);
  }

  Map<String, dynamic> teamRef(String id) {
    final a = affiliation(id);
    return {'id': a.id, 'name': a.name, 'logoUrl': a.logoUrl};
  }

  // CompetitionCatalog
  List<CompetitionTemplate> forStage(String stage) => stages[stage]!;
  CompetitionTemplate? competition(String key) => stages.values.expand((l) => l).where((c) => c.key == key).firstOrNull;

  GameEvent? event(String key) => events.where((e) => e.key == key).firstOrNull;
}

/// 상점 상품 34종(002_sample_bench_mvp.sql과 같은 값).
const shopItems = <List<Object>>[
  ['snapback', '스냅백 모자', 500000, 'SHOOTING', 0.25],
  ['limited_sneakers', '한정판 운동화', 1500000, 'SPEED', 0.25],
  ['wired_earphones', '유선 이어폰', 200000, 'PASSING', 0.25],
  ['sunglasses', '선글라스', 5000000, 'DRIBBLING', 0.375],
  ['e_scooter', '전동 킥보드', 7000000, 'PHYSICAL', 0.375],
  ['gaming_pc', '게이밍 PC', 10000000, 'DEFENSE', 0.5],
  ['massage_chair', '안마의자', 15000000, 'PHYSICAL', 0.5],
  ['gold_chain', '금 체인 목걸이', 25000000, 'DRIBBLING', 0.625],
  ['leather_jacket', '가죽 재킷', 35000000, 'PASSING', 0.625],
  ['motorcycle', '오토바이', 45000000, 'SPEED', 0.75],
  ['leather_bag', '가죽 여행 가방', 60000000, 'DEFENSE', 0.75],
  ['home_gym', '홈 트레이닝 세트', 80000000, 'PHYSICAL', 0.875],
  ['diamond_earrings', '다이아몬드 귀걸이', 100000000, 'SHOOTING', 0.875],
  ['custom_suit', '맞춤 정장', 130000000, 'DEFENSE', 1.0],
  ['golden_shoes', '황금 농구화', 180000000, 'SHOOTING', 1.0],
  ['gold_watch', '금 손목시계', 250000000, 'SPEED', 1.125],
  ['premium_bed', '프리미엄 침대', 300000000, 'PASSING', 1.125],
  ['oxygen_capsule', '산소 캡슐', 500000000, 'DRIBBLING', 1.25],
  ['convertible', '오픈카', 700000000, 'SPEED', 1.375],
  ['large_suv', '대형 SUV', 1000000000, 'SHOOTING', 1.5],
  ['supercar', '슈퍼카', 2500000000, 'PASSING', 1.625],
  ['racehorse', '경주마', 4000000000, 'DRIBBLING', 1.75],
  ['hypercar', '하이퍼카', 6000000000, 'PHYSICAL', 1.875],
  ['river_apartment', '한강뷰 아파트', 10000000000, 'DEFENSE', 2.0],
  ['private_gym', '개인 훈련장', 20000000000, 'PASSING', 2.125],
  ['beach_villa', '해변 빌라', 35000000000, 'DRIBBLING', 2.25],
  ['penthouse', '펜트하우스', 50000000000, 'PHYSICAL', 2.25],
  ['super_yacht', '슈퍼 요트', 80000000000, 'DEFENSE', 2.375],
  ['private_jet', '전용기', 120000000000, 'SPEED', 2.5],
  ['private_arena', '개인 경기장', 250000000000, 'SHOOTING', 2.5],
  ['cryo_chamber', '냉동 치료 챔버', 100000000000, 'AGING', 0.15],
  ['regen_pod', '재생 치료 포드', 300000000000, 'AGING', 0.22],
  ['gene_lab', '유전자 분석 연구실', 700000000000, 'AGING', 0.30],
  ['longevity_clinic', '개인 장수 클리닉', 1500000000000, 'AGING', 0.40],
];

/// 시연용 랭킹 8명(005_demo_rankings.sql). 대결 상대와 랭킹 화면이 비지 않게 오늘 날짜로 넣는다.
const demoRankings = <List<Object>>[
  ['시연용 한서진', 'PG', 'KR', 2, 2, 91, 9, 11850, 15, 712, 2210, 4980, 1050, 120, 7.42, 4, true],
  ['시연용 마커스 리드', 'SF', 'US', 11, 1, 89, 7, 14320, 14, 880, 4120, 2650, 860, 410, 7.31, 3, false],
  ['시연용 도윤재', 'C', 'KR', 13, 1, 87, 6, 9870, 13, 640, 6420, 910, 320, 1180, 7.18, 2, false],
  ['시연용 제이든 브룩스', 'SG', 'US', 12, 0, 86, 5, 13100, 13, 820, 2400, 2100, 780, 150, 7.05, 2, false],
  ['시연용 이준호', 'PF', 'KR', 15, 0, 83, 3, 8420, 12, 590, 4310, 1120, 410, 530, 6.92, 1, true],
  ['시연용 김태오', 'SG', 'KR', 6, 0, 80, 2, 7350, 11, 540, 1620, 1480, 520, 60, 6.81, 1, false],
  ['시연용 노아 카터', 'C', 'US', 14, 0, 78, 1, 5240, 10, 610, 4870, 540, 210, 760, 6.70, 0, false],
  ['시연용 박하람', 'PG', 'KR', 19, 0, 74, 0, 3980, 9, 430, 820, 2140, 390, 40, 6.55, 0, true],
];
