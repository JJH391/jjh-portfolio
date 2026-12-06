// 서버 없는 체험판: 서버의 Service 클래스들(Career, Season, Path, TurningPoint, Shop, Records, Reaction,
// Standings, National, ProCareer, Retirement, Ranking, Battle, Settings, Feedback)을 옮긴 것.
// SQL 대신 Db의 메모리 표를 읽고 쓴다. 규칙·문구·검사 순서는 원래 Java 코드를 따른다.
import 'dart:convert';
import 'dart:math' as math;

import 'data.dart';
import 'engine.dart';
import 'rng.dart';

class Services {
  final Db db;
  final Catalog cat;
  final Rng _random = Rng.secure();
  Services(this.db, this.cat);

  static const proKinds = {'PRO', 'DRAFT', 'SEMIPRO', 'RENEWAL'};

  // ================= 공통 =================

  Row activeRow(String userId) {
    final r = db.first('careers', (c) => c['user_id'] == userId && c['status'] == 'ACTIVE');
    if (r == null) throw ApiProblem(404, 'NO_CAREER', '진행 중인 커리어가 없습니다.');
    return r;
  }

  Row careerById(int id) => db.first('careers', (c) => c['id'] == id)!;

  /// UPDATE ... WHERE id = ? AND version = ? AND (조건): 맞으면 값을 바꾸고 version + 1.
  void bump(Row c, Map<String, dynamic> values, {bool Function(Row)? where}) {
    if (where != null && !where(c)) throw stateInvalid('다른 요청이 먼저 처리되었습니다.');
    c.addAll(values);
    c['version'] = numOf(c, 'version') + 1;
    c['updated_at'] = nowIso();
  }

  List<double> attrsOf(Row c) => [for (final k in GameRules.attrColumns) dblOf(c, k)];

  List<String> focusOf(Row c) => [c['training_target_1'] as String, if (c['training_target_2'] != null) c['training_target_2'] as String];

  static String seasonLabel(String path, int year) => path == 'PROFESSIONAL' ? '$year/${two((year + 1) % 100)}' : '$year';

  static String stageLabel(Row r) => switch (r['path']) {
        'SCHOOL' => '고${r['grade_year']}',
        'UNIVERSITY' => '대학 ${r['grade_year']}학년',
        'PROFESSIONAL' => '프로 ${r['pro_year']}년차',
        _ => '아카데미',
      };

  List<Row> seasonsOf(int careerId) => db.where('seasons', (s) => s['career_id'] == careerId).toList()
    ..sort((a, b) => numOf(a, 'season_no').compareTo(numOf(b, 'season_no')));

  Row? seasonOf(int careerId, int seasonNo) => db.first('seasons', (s) => s['career_id'] == careerId && s['season_no'] == seasonNo);

  // ================= 게스트 시작(GuestAuthService) =================

  static final _uuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  Map<String, dynamic> guest(Map<String, dynamic>? input) {
    if (input == null || input.isEmpty || !input.keys.every((k) => k == 'deviceUuid')) {
      throw ApiProblem(400, 'BAD_REQUEST', '게스트 시작에는 deviceUuid만 입력하세요.');
    }
    final raw = input['deviceUuid'];
    if (raw is! String || !_uuid.hasMatch(raw)) {
      throw ApiProblem(400, 'VALIDATION_ERROR', '입력값을 확인하세요.', {'deviceUuid': '기기 식별자 형식이 올바르지 않습니다.'});
    }
    final uuid = raw.toLowerCase();
    var device = db.first('guest_devices', (d) => d['device_uuid'] == uuid);
    final created = device == null;
    if (created) {
      device = db.insert('guest_devices', {'user_id': 'g-${uuid.replaceAll('-', '')}', 'device_uuid': uuid});
    } else {
      device['last_seen_at'] = nowIso();
    }
    final userId = device['user_id'] as String;
    return {
      'accessToken': 'local.$userId',
      'tokenType': 'Bearer',
      'expiresIn': 3600 * 24 * 365,
      'user': {'id': userId, 'displayName': '게스트'},
      'created': created,
    };
  }

  // ================= 입력 검사(InputRules) =================

  static void onlyKeys(Map<String, dynamic>? input, Set<String> allowed) {
    if (input == null || !input.keys.every(allowed.contains)) throw ApiProblem(400, 'BAD_REQUEST', '요청 형식과 필드 값을 확인하세요.');
  }

  static String oneOf(Map<String, dynamic> input, String field, Set<String> allowed, String? fallback) {
    final v = input[field];
    if (v == null) {
      if (fallback != null) return fallback;
      throw invalid(field, '값을 선택하세요.');
    }
    if (v is! String || !allowed.contains(v)) throw invalid(field, '허용된 값이 아닙니다.');
    return v;
  }

  static int intIn(Map<String, dynamic> input, String field, int min, int max, int? fallback, String message) {
    final v = input[field];
    if (v == null) {
      if (fallback != null) return fallback;
      throw invalid(field, message);
    }
    if (v is! int) throw invalid(field, message);
    if (v < min || v > max) throw invalid(field, message);
    return v;
  }

  static final _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

  static String nickname(Map<String, dynamic> input) {
    final raw = input['nickname'];
    if (raw is! String || raw.trim().isEmpty) throw invalid('nickname', '이름을 입력하세요.');
    final name = raw.trim();
    if (name.length > 32) throw invalid('nickname', '이름은 32자까지 입력할 수 있어요.');
    for (final ch in name.runes) {
      final s = String.fromCharCode(ch);
      final ok = _letter.hasMatch(s) || ' .-_·'.contains(s);
      if (!ok || ch > 0xFFFF) throw invalid('nickname', '사용할 수 없는 글자가 있어요.');
    }
    return name;
  }

  // ================= 선수 만들기(CareerService) =================

  void _requireNoActive(String userId) {
    if (db.count('careers', (c) => c['user_id'] == userId && c['status'] == 'ACTIVE') > 0) {
      throw ApiProblem(409, 'CAREER_EXISTS', '이미 진행 중인 커리어가 있습니다.');
    }
  }

  int? _lastBatch(String userId) {
    final rows = db.where('career_candidates', (c) => c['user_id'] == userId);
    if (rows.isEmpty) return null;
    return rows.map((c) => numOf(c, 'batch_no')).reduce(math.max);
  }

  Map<String, dynamic> drawCandidates(String userId, Map<String, dynamic>? input) {
    onlyKeys(input, {'position'});
    final position = oneOf(input!, 'position', GameRules.positions.toSet(), null);
    _requireNoActive(userId);
    final last = _lastBatch(userId);
    final batchNo = last == null ? 1 : last + 1;
    final expires = DateTime.now().add(const Duration(minutes: 30));
    var slot = 1;
    for (final style in CandidateGenerator.pickStyles(_random)) {
      final a = CandidateGenerator.generate(position, style, _random);
      db.insert('career_candidates', {
        'user_id': userId, 'batch_no': batchNo, 'slot': slot++, 'position': position, 'style_id': style.id,
        for (var i = 0; i < 7; i++) GameRules.attrColumns[i]: a[i].toDouble(),
        'ovr': GameRules.candidateOvr, 'expires_at': expires.toIso8601String(),
      });
    }
    return _loadBatch(userId, batchNo)!;
  }

  Map<String, dynamic> latestCandidates(String userId) {
    final last = _lastBatch(userId);
    final batch = last == null ? null : _loadBatch(userId, last);
    if (batch == null || !DateTime.parse(batch['expiresAt'] as String).isAfter(DateTime.now())) {
      throw ApiProblem(404, 'CANDIDATE_EXPIRED', '후보가 없거나 만료되었습니다.');
    }
    return batch;
  }

  Map<String, dynamic>? _loadBatch(String userId, int batchNo) {
    final rows = db.where('career_candidates', (c) => c['user_id'] == userId && c['batch_no'] == batchNo).toList()
      ..sort((a, b) => numOf(a, 'slot').compareTo(numOf(b, 'slot')));
    if (rows.isEmpty) return null;
    final position = rows.first['position'] as String;
    final list = <Map<String, dynamic>>[];
    for (final r in rows) {
      final style = GameRules.style(r['style_id']);
      final attrs = <String, int>{for (var i = 0; i < 6; i++) GameRules.attrKeys[i]: (r[GameRules.attrColumns[i]] as num).toInt()};
      final sorted = attrs.entries.toList();
      stableSort<MapEntry<String, int>>(sorted, (a, b) => b.value.compareTo(a.value));
      list.add({
        'id': r['id'], 'slot': r['slot'], 'styleId': style.id, 'styleName': style.names[position], 'keywords': style.keywords,
        'attributes': attrs, 'topAttributes': sorted.take(2).map((e) => e.key).toList(), 'ovr': r['ovr'],
      });
    }
    return {'batchNo': batchNo, 'position': position, 'expiresAt': _offset(DateTime.parse(rows.first['expires_at'])), 'candidates': list};
  }

  /// OffsetDateTime 모양(+09:00 같은 시간대 포함).
  static String _offset(DateTime t) {
    final o = t.timeZoneOffset;
    final sign = o.isNegative ? '-' : '+';
    final m = o.inMinutes.abs();
    return '${t.toIso8601String().split('.').first}$sign${two(m ~/ 60)}:${two(m % 60)}';
  }

  Map<String, dynamic> create(String userId, Map<String, dynamic>? input) {
    onlyKeys(input, {'candidateId', 'nickname', 'jerseyNumber', 'avatarId', 'hand', 'nationality', 'startCountry', 'schoolId', 'trainingTargets'});
    final i = input!;
    final name = nickname(i);
    final jersey = intIn(i, 'jerseyNumber', 0, 99, 9, '등번호는 0~99 사이로 입력해 주세요.');
    final avatar = intIn(i, 'avatarId', 1, 25, 1, '아바타는 1~25 중에서 고르세요.');
    final hand = oneOf(i, 'hand', {'RIGHT', 'LEFT'}, 'RIGHT');
    final nationality = oneOf(i, 'nationality', {'KR', 'US'}, null);
    final startCountry = oneOf(i, 'startCountry', {'KR', 'US'}, null);
    final schoolId = i['schoolId'];
    if (schoolId is! String || cat.school(schoolId)?.country != startCountry) {
      throw invalid('schoolId', '시작 국가의 학교 목록에서 고르세요.');
    }
    final targets = _trainingTargets(i['trainingTargets']);
    final cid = i['candidateId'];
    if (cid is! int) throw invalid('candidateId', '후보를 고르세요.');
    _requireNoActive(userId);
    final last = _lastBatch(userId);
    final c = db.first('career_candidates', (x) => x['id'] == cid && x['user_id'] == userId && x['batch_no'] == last);
    if (c == null || !DateTime.parse(c['expires_at']).isAfter(DateTime.now())) {
      throw ApiProblem(409, 'CANDIDATE_EXPIRED', '후보가 만료되었거나 최근 후보가 아닙니다.');
    }
    final hidden = HiddenProfile.roll(_random);
    final year = DateTime.now().year;
    db.insert('careers', {
      'user_id': userId, 'status': 'ACTIVE', 'flow_stage': 'ready', 'seed': _random.nextSeed(), 'rules_version': 1, 'version': 0,
      'nickname': name, 'jersey_number': jersey, 'avatar_id': avatar, 'position': c['position'], 'hand': hand,
      'nationality': nationality, 'start_country': startCountry, 'school_id': schoolId, 'style_id': c['style_id'],
      'training_target_1': targets[0], 'training_target_2': targets.length > 1 ? targets[1] : null, 'signature_image': null,
      'season_no': 1, 'current_year': year, 'age': 16, 'path': 'SCHOOL', 'grade_year': 1, 'pro_year': null, 'team_id': schoolId,
      'role': 'STARTER', 'wage': 0, 'contract_years_left': null, 'next_plan': null,
      for (final k in GameRules.attrColumns) k: c[k],
      'ovr': c['ovr'], 'peak_ovr': c['ovr'], 'peak_ovr_year': year, 'potential': hidden.potential, 'potential_bonus_used': false,
      'hidden_curve': hidden.hiddenCurve, 'curve_state': hidden.curveState, 'growth_speed': hidden.growthSpeed,
      'durability': hidden.durability, 'aging_type': hidden.agingType, 'generational_talent': hidden.generationalTalent,
      'focus_since_year': year, 'off_hand_skill': 33.0, 'acl_count': 0, 'earnings': 0, 'spent': 0, 'market_value': 3000000,
      'morale': 50, 'fame': 0, 'military_status': nationality == 'KR' ? 'PENDING' : null, 'military_months': 0,
      'national_retired': false, 'national_call_key': null, 'national_call_role': null, 'national_call_decision': null,
      'retired_at': null, 'retire_reason': null, 'legend_team_id': null, 'similar_archetype_key': null, 'similar_percent': null,
      'updated_at': nowIso(),
    });
    return current(userId);
  }

  static List<String> _trainingTargets(Object? value) {
    const message = '집중 육성은 서로 다른 능력치 1~2개를 고르세요.';
    if (value is! List || value.isEmpty || value.length > 2) throw invalid('trainingTargets', message);
    final out = <String>[];
    for (final o in value) {
      if (o is! String || !GameRules.attrs.contains(o) || out.contains(o)) throw invalid('trainingTargets', message);
      out.add(o);
    }
    return out;
  }

  Map<String, dynamic> current(String userId) => view(activeRow(userId));

  void deleteActive(String userId) {
    final c = activeRow(userId);
    _cascadeDelete(numOf(c, 'id'));
  }

  void _cascadeDelete(int careerId) {
    final seasonIds = db.where('seasons', (s) => s['career_id'] == careerId).map((s) => s['id']).toSet();
    db.delete('season_competitions', (r) => seasonIds.contains(r['season_id']));
    for (final t in ['seasons', 'awards', 'injuries', 'offers', 'contracts', 'contract_requests', 'career_events', 'shop_purchases', 'reactions']) {
      db.delete(t, (r) => r['career_id'] == careerId);
    }
    for (final r in db.where('ranking_entries', (r) => r['career_id'] == careerId)) {
      r['career_id'] = null;
    }
    db.delete('careers', (r) => r['id'] == careerId);
  }

  Map<String, dynamic> view(Row r) {
    final id = numOf(r, 'id');
    final position = r['position'] as String;
    final style = GameRules.style(r['style_id']);
    final path = r['path'] as String;
    final seasons = seasonsOf(id);
    int sum(String k) => seasons.fold(0, (s, x) => s + numOf(x, k));
    final last = seasons.isEmpty ? null : seasons.last;
    return {
      'id': id, 'status': r['status'], 'flowStage': r['flow_stage'], 'version': r['version'],
      'nickname': r['nickname'], 'jerseyNumber': r['jersey_number'], 'avatarId': r['avatar_id'], 'position': position,
      'hand': r['hand'], 'nationality': r['nationality'],
      'style': {'id': style.id, 'name': style.names[position]}, 'trainingTargets': focusOf(r),
      'seasonNo': r['season_no'], 'seasonLabel': seasonLabel(path, numOf(r, 'current_year')), 'stageLabel': stageLabel(r),
      'age': r['age'], 'path': path, 'team': cat.teamRef(r['team_id']), 'role': r['role'], 'wage': r['wage'],
      'contractYearsLeft': r['contract_years_left'], 'ovr': r['ovr'],
      'ovrDelta': last == null ? null : numOf(last, 'ovr_end') - numOf(last, 'ovr_start'),
      'funds': numOf(r, 'earnings') - numOf(r, 'spent'),
      'totals': {'games': sum('games'), 'points': sum('points'), 'rebounds': sum('rebounds'), 'assists': sum('assists')},
    };
  }

  // ================= 시즌 보내기(SeasonService) =================

  Map<String, dynamic> advance(String userId) {
    final c = activeRow(userId);
    if (c['flow_stage'] != 'ready') throw stateInvalid('지금은 시즌을 보낼 수 없는 단계입니다.');
    final before = Map<String, dynamic>.from(c);
    final id = numOf(c, 'id');
    final seasonNo = numOf(c, 'season_no');
    final path = c['path'] as String;
    final nat = _playIfJoined(c, seasonNo);
    final teamId = c['team_id'] as String;
    final age = numOf(c, 'age');
    var mil = c['military_status'] as String?;
    if (mil == 'PENDING' && path == 'PROFESSIONAL' && age >= ProRules.forcedEnlistAge) mil = 'ACTIVE';
    final activeDuty = mil == 'ACTIVE';
    final sangmu = mil == 'SANGMU';
    final serving = activeDuty || sangmu;
    var milMonths = numOf(c, 'military_months');
    if (serving) {
      milMonths += ProRules.monthsPerSeason;
      if (milMonths >= ProRules.serviceMonths) {
        milMonths = ProRules.serviceMonths;
        mil = 'DONE';
      }
    }
    final stage = sangmu ? 'KBL' : _stageOf(path, teamId);
    final strength = sangmu ? 3 : (cat.team(teamId)?.strength ?? 0);
    final opponents = stage == 'KBL' || stage == 'NBA' ? cat.teamsIn(stage).where((t) => t.id != teamId).map((t) => t.strength).toList() : <int>[];
    final grade = c['grade_year'] == null ? 1 : numOf(c, 'grade_year');
    final attrs = attrsOf(c);
    final position = c['position'] as String;
    final role = sangmu ? 'ROTATION' : c['role'] as String;
    var shield = 0.0;
    for (final p in db.where('shop_purchases', (p) => p['career_id'] == id)) {
      final item = shopItems.firstWhere((i) => i[0] == p['item_key']);
      if (item[3] == 'AGING') shield += item[4] as double;
    }
    final o = activeDuty
        ? SeasonEngine.idle(position, attrs)
        : SeasonEngine.play(SeasonInput(
            seed: numOf(c, 'seed'), seasonNo: seasonNo, age: age, stage: stage, gradeYear: grade, teamStrength: strength,
            opponentStrengths: opponents, role: role, position: position, styleId: c['style_id'], focus: focusOf(c), attrs: attrs,
            potential: numOf(c, 'potential'), curve: c['hidden_curve'], curveState: c['curve_state'],
            growthSpeed: dblOf(c, 'growth_speed'), durability: dblOf(c, 'durability'), agingType: c['aging_type'],
            aclCount: numOf(c, 'acl_count'), competitions: cat.forStage(stage), agingShield: math.min(0.6, shield)));

    final wage = serving ? 0 : numOf(c, 'wage');
    final year = numOf(c, 'current_year');
    final e = o.attrsEnd;
    final pro = path == 'PROFESSIONAL';
    final yearsLeft = c['contract_years_left'] as int?;
    var newYearsLeft = yearsLeft;
    if (pro && yearsLeft != null && !serving) newYearsLeft = math.max(0, yearsLeft - 1);
    final stageText = activeDuty ? '현역 복무' : sangmu ? '상무 복무' : stageLabel(c);
    final peak = math.max(numOf(c, 'peak_ovr'), o.ovrEnd);
    final peakYear = o.ovrEnd > numOf(c, 'peak_ovr') ? year : c['peak_ovr_year'];
    final acl = o.injury?.level == 'ACL';

    bump(c, {
      for (var i = 0; i < 7; i++) GameRules.attrColumns[i]: e[i],
      'ovr': o.ovrEnd, 'peak_ovr': peak, 'peak_ovr_year': peakYear, 'earnings': numOf(c, 'earnings') + wage,
      'market_value': marketValue(o.ovrEnd, age + 1), 'contract_years_left': newYearsLeft, 'acl_count': numOf(c, 'acl_count') + (acl ? 1 : 0),
      'military_status': mil, 'military_months': milMonths, 'off_hand_skill': OffHand.next(dblOf(c, 'off_hand_skill'), o.games, age),
      'national_call_key': null, 'national_call_role': null, 'national_call_decision': null,
      'age': age + 1, 'current_year': year + 1, 'season_no': seasonNo + 1, 'flow_stage': 'result',
    });

    final s = o.attrsStart;
    const sc = ['spd', 'sht', 'pas', 'dri', 'def', 'phy'];
    final season = db.insert('seasons', {
      'career_id': id, 'season_no': seasonNo, 'season_year': year, 'age': age, 'stage_label': stageText, 'path': path, 'team_id': teamId,
      'role': role, 'games': o.games, 'starts': o.starts, 'minutes': o.minutes, 'points': o.points, 'rebounds': o.rebounds,
      'assists': o.assists, 'steals': o.steals, 'blocks': o.blocks, 'avg_rating': o.avgRating, 'team_rank': o.teamRank,
      'ovr_start': o.ovrStart, 'ovr_end': o.ovrEnd,
      for (var i = 0; i < 6; i++) '${sc[i]}_start': s[i],
      for (var i = 0; i < 6; i++) '${sc[i]}_end': e[i],
      'season_earnings': wage, 'result_acked_at': null,
    });
    final seasonId = numOf(season, 'id');
    var order = 1;
    final scope = switch (path) { 'UNIVERSITY' => 'UNIVERSITY', 'PROFESSIONAL' => 'CLUB', _ => 'SCHOOL' };
    for (final r in o.competitions) {
      db.insert('season_competitions', {
        'season_id': seasonId, 'sort_order': order++, 'competition_key': r.key, 'competition_name': r.name, 'scope': scope,
        'team_id': teamId, 'is_a_match': false, 'games': r.games, 'starts': r.starts, 'minutes': r.minutes, 'points': r.points,
        'rebounds': r.rebounds, 'assists': r.assists, 'steals': r.steals, 'blocks': r.blocks,
        'avg_rating': r.avgRating == null ? null : round2(r.avgRating!), 'result_label': r.resultLabel,
      });
    }
    if (nat != null) {
      db.insert('season_competitions', {
        'season_id': seasonId, 'sort_order': order++, 'competition_key': nat.key, 'competition_name': nat.name, 'scope': 'NATIONAL',
        'team_id': 'national-${c['nationality']}', 'is_a_match': nat.aMatch, 'games': nat.games, 'starts': nat.starts,
        'minutes': nat.minutes, 'points': nat.points, 'rebounds': nat.rebounds, 'assists': nat.assists, 'steals': nat.steals,
        'blocks': nat.blocks, 'avg_rating': nat.avgRating, 'result_label': nat.resultLabel,
      });
    }
    final rookie = pro && !serving && before['pro_year'] != null && numOf(before, 'pro_year') == 1;
    final awards = Awards.of(stage: stage, rookie: rookie, games: o.games, starts: o.starts, points: o.points, rebounds: o.rebounds,
        assists: o.assists, avgRating: o.avgRating, teamRank: o.teamRank, comps: o.competitions);
    if (nat != null) {
      final youth = _seriesOf(nat.key).youth;
      if (nat.gold) {
        awards.add(Award('TROPHY', 'national', '${nat.name} 우승', nat.key, '국가대표', youth ? 1 : 3));
      } else if (!youth) {
        c['fame'] = numOf(c, 'fame') + 1;
      }
      if (NationalTeam.exemption(c['nationality'], _seriesOf(nat.key), nat) && (c['military_status'] == 'PENDING' || c['military_status'] == 'APPLIED')) {
        c['military_status'] = 'EXEMPT';
      }
    }
    for (final a in awards) {
      db.insert('awards', {'career_id': id, 'season_id': seasonId, 'kind': a.kind, 'award_key': a.key, 'name': a.name,
        'competition_key': a.competitionKey, 'detail': a.detail});
    }
    if (awards.isNotEmpty) c['fame'] = numOf(c, 'fame') + Awards.fame(awards);
    if (o.injury != null) {
      db.insert('injuries', {'career_id': id, 'season_id': seasonId, 'level': o.injury!.level, 'weeks': o.injury!.weeks,
        'weeks_left': o.injury!.weeksLeft, 'text': o.injury!.text});
    }
    final top = awards.isEmpty ? null : awards.first;
    final situation = _situation(awards.any((a) => a.kind == 'TROPHY'), awards.any((a) => a.kind == 'AWARD'),
        o.injury != null && o.injury!.weeks >= 5, serving, o.avgRating);
    _createReactions(id, numOf(c, 'seed'), seasonNo, situation, {
      'name': c['nickname'], 'team': cat.affiliation(teamId).name, 'season': seasonLabel(path, year),
      'ppg': o.games == 0 ? '0' : (o.points / o.games).toStringAsFixed(1),
      'rating': o.avgRating == null ? '-' : o.avgRating!.toStringAsFixed(2), 'award': top?.name ?? '', 'league': stage,
    });
    _createOffers(before, seasonNo, o.ovrEnd, o.avgRating, newYearsLeft, age + 1);
    _createTurningPoint(before, seasonNo, age + 1);
    return _resultOf(c, seasonNo);
  }

  String _stageOf(String path, String teamId) => switch (path) {
        'UNIVERSITY' => 'UNIVERSITY',
        'PROFESSIONAL' => cat.team(teamId)!.league,
        _ => 'SCHOOL',
      };

  static int marketValue(int ovr, int age) {
    final ageFactor = age <= 23 ? 1.2 : age <= 29 ? 1.0 : age <= 33 ? 0.7 : 0.4;
    final v = 3000000 * math.exp((ovr - 45) / 6.0) * ageFactor;
    return jround(v / 100000) * 100000;
  }

  Map<String, dynamic> lastResult(String userId) {
    final c = activeRow(userId);
    final seasons = seasonsOf(numOf(c, 'id'));
    if (seasons.isEmpty) throw ApiProblem(404, 'NOT_FOUND', '아직 진행한 시즌이 없습니다.');
    return _resultOf(c, numOf(seasons.last, 'season_no'));
  }

  Map<String, dynamic> resultFor(String userId, String text) {
    final n = int.tryParse(text.trim());
    if (n == null || n < 1) throw ApiProblem(400, 'VALIDATION_ERROR', '입력값을 확인해 주세요.', {'seasonNo': '시즌 번호는 1 이상의 숫자예요.'});
    final c = activeRow(userId);
    if (seasonOf(numOf(c, 'id'), n) == null) throw ApiProblem(404, 'NOT_FOUND', '그 시즌 기록이 없습니다.');
    return _resultOf(c, n);
  }

  List<Row> _compsOf(int seasonId) => db.where('season_competitions', (r) => r['season_id'] == seasonId).toList()
    ..sort((a, b) => numOf(a, 'sort_order').compareTo(numOf(b, 'sort_order')));

  Map<String, dynamic> _resultOf(Row c, int seasonNo) {
    final s = seasonOf(numOf(c, 'id'), seasonNo)!;
    final sid = numOf(s, 'id');
    final team = cat.teamRef(s['team_id']);
    final attrs = _attributeChanges(c, s);
    final comps = [
      for (final r in _compsOf(sid))
        {'name': r['competition_name'], 'teamName': cat.affiliation(r['team_id']).name, 'games': r['games'], 'points': r['points'],
          'rebounds': r['rebounds'], 'assists': r['assists'], 'resultLabel': r['result_label']},
    ];
    final injury = db.first('injuries', (i) => i['season_id'] == sid);
    final nat = _compsOf(sid).where((r) => r['scope'] == 'NATIONAL').firstOrNull;
    final title = _turningTitleFor(numOf(c, 'id'), seasonNo);
    return {
      'seasonNo': seasonNo, 'seasonLabel': seasonLabel(s['path'], numOf(s, 'season_year')), 'stageLabel': s['stage_label'],
      'team': team, 'teamName': team['name'], 'games': s['games'], 'starts': s['starts'], 'points': s['points'],
      'rebounds': s['rebounds'], 'assists': s['assists'], 'steals': s['steals'], 'blocks': s['blocks'], 'avgRating': _rating1(s),
      'teamRank': s['team_rank'], 'ovrStart': s['ovr_start'], 'ovrEnd': s['ovr_end'],
      'focusChanges': attrs.where((a) => a['focus'] == true).toList(), 'attributes': attrs, 'competitions': comps,
      'injury': injury?['text'], 'earnings': s['season_earnings'], 'turningPoint': title == null ? null : {'title': title},
      'awards': [
        for (final a in db.where('awards', (a) => a['season_id'] == sid)) {'kind': a['kind'], 'name': a['name'], 'detail': a['detail']},
      ],
      'national': nat == null
          ? null
          : {
              'name': nat['competition_name'], 'teamName': cat.affiliation(nat['team_id']).name, 'aMatch': nat['is_a_match'],
              'games': nat['games'], 'starts': nat['starts'], 'points': nat['points'], 'rebounds': nat['rebounds'],
              'assists': nat['assists'], 'steals': nat['steals'], 'blocks': nat['blocks'],
              'avgRating': (nat['avg_rating'] as num?)?.toDouble(), 'resultLabel': nat['result_label'],
            },
    };
  }

  static const _startCols = ['spd_start', 'sht_start', 'pas_start', 'dri_start', 'def_start', 'phy_start'];
  static const _endCols = ['spd_end', 'sht_end', 'pas_end', 'dri_end', 'def_end', 'phy_end'];

  List<Map<String, dynamic>> _attributeChanges(Row c, Row? season) {
    final focus = focusOf(c);
    return [
      for (var i = 0; i < 6; i++)
        () {
          final attr = GameRules.attrs[i];
          int value;
          int? delta;
          if (season == null) {
            value = jround(dblOf(c, GameRules.attrColumns[i]));
          } else {
            value = jround(dblOf(season, _endCols[i]));
            delta = value - jround(dblOf(season, _startCols[i]));
          }
          return <String, dynamic>{'attribute': attr, 'value': value, 'delta': delta, 'focus': focus.contains(attr)};
        }(),
    ];
  }

  static double? _rating1(Row s) => s['avg_rating'] == null ? null : jround(dblOf(s, 'avg_rating') * 10) / 10.0;

  Map<String, dynamic> _summary(Row s) => {
        'seasonNo': s['season_no'], 'seasonLabel': seasonLabel(s['path'], numOf(s, 'season_year')), 'stageLabel': s['stage_label'],
        'teamName': cat.affiliation(s['team_id']).name, 'games': s['games'], 'points': s['points'], 'rebounds': s['rebounds'],
        'assists': s['assists'], 'avgRating': _rating1(s), 'ovrStart': s['ovr_start'], 'ovrEnd': s['ovr_end'],
      };

  Map<String, dynamic> prepare(String userId) {
    final c = activeRow(userId);
    final seasons = seasonsOf(numOf(c, 'id')).reversed.map(_summary).toList();
    final path = c['path'] as String;
    final sl = seasonLabel(path, numOf(c, 'current_year'));
    final st = stageLabel(c);
    final pro = path == 'PROFESSIONAL';
    Map<String, dynamic>? proInfo;
    if (pro) {
      final league = cat.league(cat.team(c['team_id'])?.league ?? '');
      final fame = numOf(c, 'fame');
      final seasonNo = numOf(c, 'season_no');
      final raises = db.where('contract_requests', (r) => r['career_id'] == c['id'] && r['kind'] == 'RAISE' && r['season_no'] == seasonNo).toList();
      final mil = c['military_status'] as String?;
      final serving = mil == 'ACTIVE' || mil == 'SANGMU';
      final ready = c['flow_stage'] == 'ready';
      proInfo = {
        'league': league == null ? null : '${league.name} · ${league.division}', 'contractYearsLeft': c['contract_years_left'],
        'wage': c['wage'], 'role': c['role'], 'military': _military(c), 'militaryStatus': mil, 'fame': fame,
        'fameLabel': ProRules.fameLabel(fame), 'nationalRetired': c['national_retired'] == true,
        'raiseAvailable': ready && !serving && raises.isEmpty, 'raiseResult': raises.isEmpty ? null : raises.first['result_text'],
        'canEnlist': ready && mil == 'PENDING' && numOf(c, 'age') >= ProRules.minApplyAge,
      };
    }
    return {
      'lastSeason': seasons.isEmpty ? null : seasons.first,
      'nextSeason': {'seasonLabel': sl, 'stageLabel': st, 'team': cat.teamRef(c['team_id']), 'position': c['position'],
        'buttonLabel': '${pro ? sl : st} 시즌 보내기'},
      'pro': proInfo, 'seasons': seasons, 'nationalCall': _callView(c), 'nationalSchedule': _schedule(c),
    };
  }

  static String? _military(Row c) => ProRules.militaryLabel(c['military_status'], numOf(c, 'military_months'));

  Map<String, dynamic> player(String userId) {
    final c = activeRow(userId);
    final seasons = seasonsOf(numOf(c, 'id'));
    var attrs = _attributeChanges(c, null);
    if (seasons.isNotEmpty) {
      final delta = _attributeChanges(c, seasons.last);
      attrs = [for (var i = 0; i < 6; i++) {...attrs[i], 'delta': delta[i]['delta']}];
    }
    final off = dblOf(c, 'off_hand_skill');
    final offLabel = off < 50 ? '아직은 주손이 편해요' : off < 80 ? '약손도 제법 쓸 수 있어요' : '양손을 자유롭게 써요';
    final morale = numOf(c, 'morale');
    final condition = morale >= 70 ? '아주 좋음' : morale >= 40 ? '좋음' : morale >= 20 ? '보통' : '나쁨';
    String? injury;
    for (final s in seasons.reversed) {
      final i = db.first('injuries', (x) => x['season_id'] == s['id'] && numOf(x, 'weeks_left') > 0);
      if (i != null) {
        injury = i['text'];
        break;
      }
    }
    final style = GameRules.style(c['style_id']);
    final v = view(c);
    return {
      'ovr': c['ovr'], 'attributes': attrs, 'trainingTargets': v['trainingTargets'],
      'offHand': {'progress': jround(off) / 100.0, 'label': offLabel},
      'profile': {
        'team': v['team'], 'styleName': style.names[c['position']], 'jerseyNumber': c['jersey_number'], 'hand': c['hand'],
        'stageLabel': v['stageLabel'], 'wage': c['wage'], 'marketValue': c['market_value'], 'military': _military(c),
        'condition': condition, 'injury': injury,
      },
    };
  }

  // ================= 진로·제안(PathService) =================

  List<TeamInfo> _allProTeams() => [
        for (final t in [...cat.teamsIn('KBL'), ...cat.teamsIn('NBA')]) TeamInfo(t.id, t.league, t.name, t.strength),
      ];

  void _createOffers(Row before, int seasonNo, int newOvr, double? avgRating, int? yearsLeftAfter, int newAge) {
    final id = numOf(before, 'id');
    final teamId = before['team_id'] as String;
    final country = before['start_country'] as String;
    final ctx = OfferContext(before['path'], before['grade_year'] == null ? 0 : numOf(before, 'grade_year'), newOvr, newAge, avgRating,
        teamId, cat.affiliation(teamId).name, yearsLeftAfter, db.count('contracts', (x) => x['career_id'] == id) == 0, country,
        _allProTeams(), [for (final u in cat.universities(country)) TeamInfo(u.id, 'UNIVERSITY', u.name, 0)]);
    for (final d in OfferGenerator.make(ctx, SeasonEngine.rng(numOf(before, 'seed'), 'offers', seasonNo))) {
      db.insert('offers', {
        'career_id': id, 'season_no': seasonNo, 'kind': d.kind, 'team_id': d.teamId, 'title': d.title, 'subtitle': d.subtitle,
        'chance_label': null, 'role': d.role, 'wage': d.wage, 'years': d.years, 'fee': d.fee, 'loan_months': null,
        'placement': d.placement, 'status': 'PENDING', 'decided_at': null,
      });
    }
  }

  List<Row> _pendingOffers(int careerId, int seasonNo) =>
      db.where('offers', (o) => o['career_id'] == careerId && o['season_no'] == seasonNo && o['status'] == 'PENDING').toList()
        ..sort((a, b) => numOf(a, 'id').compareTo(numOf(b, 'id')));

  Map<String, dynamic> ack(String userId) {
    final c = activeRow(userId);
    if (c['flow_stage'] != 'result') throw stateInvalid('지금은 시즌 결과를 확인할 단계가 아닙니다.');
    final id = numOf(c, 'id');
    final finished = numOf(c, 'season_no') - 1;
    if (numOf(c, 'age') > 40) {
      bump(c, {'status': 'RETIRED', 'flow_stage': 'retired', 'retired_at': nowIso(), 'retire_reason': 'AGE_LIMIT'});
      for (final o in _pendingOffers(id, finished)) {
        o['status'] = 'EXPIRED';
      }
      for (final o in db.where('offers', (o) => o['career_id'] == id && o['status'] == 'PENDING')) {
        o['status'] = 'EXPIRED';
      }
      _finishRetirement(id);
      seasonOf(id, finished)?['result_acked_at'] = nowIso();
      return view(careerById(id));
    }
    var pending = _pendingOffers(id, finished).length;
    final pro = c['path'] == 'PROFESSIONAL';
    if (pending == 0 && !pro) {
      final s = seasonOf(id, finished)!;
      _createOffers(c, finished, numOf(c, 'ovr'), (s['avg_rating'] as num?)?.toDouble(), null, numOf(c, 'age'));
      pending = _pendingOffers(id, finished).length;
    }
    if (pending > 0) {
      bump(c, {'flow_stage': 'path'});
    } else {
      bump(c, {'flow_stage': 'ready', 'pro_year': (c['pro_year'] as int? ?? 0) + 1});
    }
    seasonOf(id, finished)?['result_acked_at'] = nowIso();
    return current(userId);
  }

  Map<String, dynamic> _offerView(Row o) => {
        'id': o['id'], 'kind': o['kind'], 'title': o['title'], 'subtitle': o['subtitle'], 'chanceLabel': o['chance_label'],
        'team': cat.teamRef(o['team_id']), 'role': o['role'], 'wage': o['wage'], 'years': o['years'], 'status': o['status'],
      };

  Map<String, dynamic> paths(String userId) {
    final c = activeRow(userId);
    return {'items': _pendingOffers(numOf(c, 'id'), numOf(c, 'season_no') - 1).map(_offerView).toList()};
  }

  Row _ownOffer(Row c, int offerId) {
    final o = db.first('offers', (o) => o['id'] == offerId && o['career_id'] == c['id']);
    if (o == null) throw ApiProblem(404, 'NOT_FOUND', '제안을 찾을 수 없습니다.');
    return o;
  }

  Map<String, dynamic> offerDetail(String userId, int offerId) {
    final c = activeRow(userId);
    final o = _ownOffer(c, offerId);
    final v = _offerView(o);
    final t = cat.team(o['team_id']);
    final l = t == null ? null : cat.league(t.league);
    return {
      ...v, 'fee': o['fee'], 'placement': o['placement'], 'marketValue': c['market_value'],
      'signatureRequired': proKinds.contains(o['kind']) && c['signature_image'] == null,
      'leagueInfo': l == null ? null : {'league': l.name, 'division': l.division, 'lastSeasonRank': null, 'teamCount': cat.teamsIn(t!.league).length},
    };
  }

  static void _requirePath(Row c) {
    if (c['flow_stage'] != 'path' && c['flow_stage'] != 'contract') throw stateInvalid('지금은 진로를 정할 단계가 아닙니다.');
  }

  static void _requireOpen(Row c, Row o) {
    if (o['status'] != 'PENDING' || numOf(o, 'season_no') != numOf(c, 'season_no') - 1) {
      throw ApiProblem(409, 'OFFER_EXPIRED', '만료된 제안입니다.');
    }
  }

  Map<String, dynamic> accept(String userId, int offerId, Map<String, dynamic>? input) {
    final body = input ?? const <String, dynamic>{};
    onlyKeys(body, {'signatureImage'});
    final c = activeRow(userId);
    final o = _ownOffer(c, offerId);
    _requireOpen(c, o);
    _requirePath(c);
    final id = numOf(c, 'id');
    final kind = o['kind'] as String;
    final teamId = o['team_id'] as String;
    final oldTeam = c['team_id'];
    final year = numOf(c, 'current_year');
    bool inPath(Row r) => r['flow_stage'] == 'path';
    switch (kind) {
      case 'PROMOTION':
        bump(c, {'grade_year': numOf(c, 'grade_year') + 1, 'flow_stage': 'ready'}, where: inPath);
      case 'UNIVERSITY':
        bump(c, {'path': 'UNIVERSITY', 'grade_year': 1, 'team_id': teamId, 'role': 'STARTER', 'wage': 0, 'flow_stage': 'ready'}, where: inPath);
      default:
        final hasSaved = c['signature_image'] != null;
        String? signature;
        if (!hasSaved) signature = _signature(body['signatureImage']);
        final years = numOf(o, 'years');
        final wasPro = c['path'] == 'PROFESSIONAL';
        if (!inPath(c)) throw stateInvalid('다른 요청이 먼저 처리되었습니다.');
        for (final x in db.where('contracts', (x) => x['career_id'] == id && x['status'] == 'ACTIVE')) {
          x['status'] = 'ENDED';
        }
        db.insert('contracts', {
          'career_id': id, 'offer_id': offerId, 'kind': kind == 'RENEWAL' ? 'RENEWAL' : 'PRO', 'team_id': teamId, 'role': o['role'],
          'wage': o['wage'], 'fee': o['fee'], 'years': years, 'start_year': year, 'end_year': year + years - 1,
          'signed_with': hasSaved ? 'SAVED' : 'DRAWN', 'status': 'ACTIVE', 'signed_at': nowIso(),
        });
        bump(c, {
          'path': 'PROFESSIONAL', 'grade_year': null, 'pro_year': wasPro ? numOf(c, 'pro_year') + 1 : 1, 'team_id': teamId,
          'role': o['role'], 'wage': o['wage'], 'contract_years_left': years, 'signature_image': c['signature_image'] ?? signature,
          'flow_stage': 'ready',
        });
    }
    o['status'] = 'ACCEPTED';
    o['decided_at'] = nowIso();
    for (final x in db.where('offers', (x) => x['career_id'] == id && x['season_no'] == o['season_no'] && x['status'] == 'PENDING')) {
      x['status'] = 'EXPIRED';
      x['decided_at'] = nowIso();
    }
    for (final e in db.where('career_events', (e) => e['career_id'] == id && e['season_no'] == o['season_no'] && e['status'] == 'PENDING')) {
      e['status'] = 'PASSED';
      e['decided_at'] = nowIso();
    }
    if (proKinds.contains(kind) && teamId != oldTeam) {
      _createReactions(id, numOf(c, 'seed'), numOf(o, 'season_no'), 'contract', {'name': c['nickname'], 'team': cat.affiliation(teamId).name});
    }
    return current(userId);
  }

  static String _signature(Object? value) {
    if (value == null) throw ApiProblem(400, 'SIGNATURE_REQUIRED', '첫 계약에는 서명이 필요합니다.');
    const prefix = 'data:image/png;base64,';
    if (value is! String || !value.startsWith(prefix) || value.length <= prefix.length) {
      throw invalid('signatureImage', 'PNG 서명 이미지를 보내 주세요.');
    }
    List<int> bytes;
    try {
      bytes = base64.decode(value.substring(prefix.length));
    } catch (_) {
      throw invalid('signatureImage', 'PNG 서명 이미지를 보내 주세요.');
    }
    final png = bytes.length > 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47;
    if (!png) throw invalid('signatureImage', 'PNG 서명 이미지를 보내 주세요.');
    if (bytes.length > 200 * 1024) throw invalid('signatureImage', '서명 이미지는 200KB 이하여야 합니다.');
    return value;
  }

  Map<String, dynamic> decline(String userId, int offerId) {
    final c = activeRow(userId);
    final o = _ownOffer(c, offerId);
    _requireOpen(c, o);
    _requirePath(c);
    if (_pendingOffers(numOf(c, 'id'), numOf(o, 'season_no')).length <= 1) throw stateInvalid('마지막 남은 선택지는 거절할 수 없습니다.');
    o['status'] = 'DECLINED';
    o['decided_at'] = nowIso();
    return _offerView(o);
  }

  Map<String, dynamic> todo(String userId) {
    final c = activeRow(userId);
    final items = <Map<String, dynamic>>[];
    if (c['flow_stage'] == 'path') {
      final rows = _pendingOffers(numOf(c, 'id'), numOf(c, 'season_no') - 1);
      final pro = rows.where((r) => proKinds.contains(r['kind'])).toList();
      if (pro.isNotEmpty) {
        items.add({'type': 'OFFER', 'title': '제안이 ${pro.length}건 왔어요', 'subtitle': pro.first['title'], 'badge': true});
      } else if (rows.isNotEmpty) {
        items.add({'type': 'PATH', 'title': '다음 진로를 정할 차례예요', 'subtitle': rows.first['title'], 'badge': true});
      }
    }
    final tp = _pendingTurningTitle(c);
    if (tp != null) items.add({'type': 'TURNING_POINT', 'title': '전환점이 찾아왔어요', 'subtitle': tp, 'badge': true});
    items.add({'type': 'FOCUS', 'title': '집중 육성 중', 'subtitle': focusOf(c).map(GameRules.attrLabel).join(', '), 'badge': false});
    final shop = _shopOf(c);
    if (shop['open'] == true && shop['purchasedThisSeason'] == null && (shop['items'] as List).isNotEmpty) {
      items.add({'type': 'SHOP', 'title': '새 상품이 입고됐어요', 'subtitle': '모은 돈으로 시즌마다 하나씩 살 수 있어요', 'badge': false});
    }
    return {'items': items};
  }

  // ================= 전환점(TurningPointService) =================

  void _createTurningPoint(Row before, int seasonNo, int ageAfter) {
    final id = numOf(before, 'id');
    for (final e in db.where('career_events', (e) => e['career_id'] == id && e['status'] == 'PENDING')) {
      e['status'] = 'PASSED';
      e['decided_at'] = nowIso();
    }
    final seen = <String, int>{};
    for (final e in db.where('career_events', (e) => e['career_id'] == id)) {
      seen[e['event_key']] = (seen[e['event_key']] ?? 0) + 1;
    }
    final event = TurningPoints.pick(cat.events, seed: numOf(before, 'seed'), seasonNo: seasonNo, age: ageAfter, path: before['path'],
        position: before['position'], focusYears: numOf(before, 'current_year') + 1 - numOf(before, 'focus_since_year'), seen: seen);
    if (event == null) return;
    db.insert('career_events', {'career_id': id, 'season_no': seasonNo, 'event_key': event.key, 'kind': event.kind, 'status': 'PENDING',
      'choice_index': null, 'choice_title': null, 'succeeded': null, 'effects': null, 'effect_text': null, 'decided_at': null});
  }

  String? _turningTitleFor(int careerId, int seasonNo) {
    final e = db.first('career_events', (e) => e['career_id'] == careerId && e['season_no'] == seasonNo);
    return e == null ? null : cat.event(e['event_key'])?.title;
  }

  Row? _currentEvent(Row c) {
    final e = db.first('career_events', (e) => e['career_id'] == c['id'] && e['season_no'] == numOf(c, 'season_no') - 1);
    if (e == null || e['status'] == 'PASSED') return null;
    return e;
  }

  String? _pendingTurningTitle(Row c) {
    if (c['flow_stage'] != 'path' && c['flow_stage'] != 'contract') return null;
    final e = _currentEvent(c);
    if (e == null || e['status'] != 'PENDING') return null;
    return cat.event(e['event_key'])?.title;
  }

  Map<String, dynamic> turningPoint(String userId) {
    final c = activeRow(userId);
    final row = _currentEvent(c);
    if (row == null) throw ApiProblem(404, 'NO_TURNING_POINT', '이번 전환점이 없습니다.');
    final event = cat.event(row['event_key'])!;
    final focus = focusOf(c);
    return {
      'id': row['id'], 'seasonNo': row['season_no'], 'key': event.key, 'kind': event.kind, 'status': row['status'], 'title': event.title,
      'text': TurningPoints.text(event, focus), 'imageUrl': null,
      'choices': [for (final v in TurningPoints.choices(event, focus)) {'index': v.index, 'title': v.title, 'hint': v.hint}],
      'result': row['status'] == 'CHOSEN' ? _turningResult(c, row) : null,
    };
  }

  Map<String, dynamic> _turningResult(Row c, Row row) {
    final stored = row['effects'] == null ? <String, dynamic>{} : jsonDecode(row['effects'] as String) as Map<String, dynamic>;
    return {
      'id': row['id'], 'status': 'CHOSEN', 'choiceIndex': row['choice_index'], 'choiceTitle': row['choice_title'],
      'effects': [
        for (var i = 0; i < 6; i++)
          if (stored[GameRules.attrKeys[i]] != null) {'attribute': GameRules.attrs[i], 'delta': (stored[GameRules.attrKeys[i]] as num).toInt()},
      ],
      'moraleDelta': (stored['morale'] as num?)?.toInt() ?? 0, 'fameDelta': (stored['fame'] as num?)?.toInt() ?? 0,
      'trainingTargets': (stored['focus'] as List?)?.cast<String>(), 'effectText': row['effect_text'], 'ovr': c['ovr'],
    };
  }

  Map<String, dynamic> chooseTurningPoint(String userId, Map<String, dynamic>? input) {
    final body = input ?? const <String, dynamic>{};
    onlyKeys(body, {'choiceIndex'});
    final n = body['choiceIndex'];
    if (n is! num || n != n.floorToDouble()) throw invalid('choiceIndex', '선택지 번호를 보내 주세요.');
    final index = n.toInt();
    final c = activeRow(userId);
    final row = _currentEvent(c);
    if (row == null) throw ApiProblem(404, 'NO_TURNING_POINT', '이번 전환점이 없습니다.');
    if (c['flow_stage'] != 'path' && c['flow_stage'] != 'contract') throw stateInvalid('지금은 전환점을 고를 수 있는 단계가 아닙니다.');
    if (row['status'] != 'PENDING') throw stateInvalid('이미 선택한 전환점입니다.');
    final event = cat.event(row['event_key'])!;
    final choices = TurningPoints.choices(event, focusOf(c));
    if (index < 0 || index >= choices.length) throw invalid('choiceIndex', '없는 선택지입니다.');
    final choice = choices[index];
    final after = TurningPoints.applyAttrs(attrsOf(c), choice.effects);
    final ovr = GameRules.ovr(c['position'], after);
    final morale = (numOf(c, 'morale') + (choice.effects['morale'] ?? 0)).clamp(0, 100);
    final fame = math.max(0, numOf(c, 'fame') + (choice.effects['fame'] ?? 0));
    final peak = math.max(numOf(c, 'peak_ovr'), ovr);
    final peakYear = ovr > numOf(c, 'peak_ovr') ? numOf(c, 'current_year') - 1 : c['peak_ovr_year'];
    final newFocus = choice.focusTargets;
    bump(c, {
      for (var i = 0; i < 6; i++) GameRules.attrColumns[i]: after[i],
      'ovr': ovr, 'peak_ovr': peak, 'peak_ovr_year': peakYear, 'morale': morale, 'fame': fame,
      'training_target_1': newFocus == null ? c['training_target_1'] : newFocus[0],
      'training_target_2': newFocus == null ? c['training_target_2'] : (newFocus.length > 1 ? newFocus[1] : null),
      'focus_since_year': newFocus == null ? c['focus_since_year'] : c['current_year'],
    });
    final stored = <String, dynamic>{...choice.effects, if (newFocus != null) 'focus': newFocus};
    row
      ..['status'] = 'CHOSEN'
      ..['choice_index'] = index
      ..['choice_title'] = choice.title.length <= 40 ? choice.title : choice.title.substring(0, 40)
      ..['effects'] = jsonEncode(stored)
      ..['effect_text'] = TurningPoints.effectText(choice.title, choice.effects, newFocus)
      ..['decided_at'] = nowIso();
    return _turningResult(c, row);
  }

  // ================= 상점(ShopService) =================

  static bool _shopOpen(String stage, int seasonNo) => seasonNo >= 2 && const {'ready', 'result', 'path', 'contract'}.contains(stage);

  List<List<Object>> _stock(int careerId, int shopSeason) {
    final ownedBefore = db.where('shop_purchases', (p) => p['career_id'] == careerId && numOf(p, 'season_no') < shopSeason).map((p) => p['item_key']).toSet();
    final candidates = shopItems.where((i) => !ownedBefore.contains(i[0])).toList();
    int rank(List<Object> i) => hash32('$careerId:$shopSeason:${i[0]}');
    candidates.sort((a, b) => rank(a).compareTo(rank(b)));
    final picked = candidates.take(3).toList()
      ..sort((a, b) {
        final p = (a[2] as int).compareTo(b[2] as int);
        return p != 0 ? p : (a[0] as String).compareTo(b[0] as String);
      });
    return picked;
  }

  static Map<String, dynamic> _item(List<Object> i, int funds) => {
        'itemKey': i[0], 'name': i[1], 'price': i[2], 'effectAttr': i[3], 'effectValue': (i[4] as num).toDouble(), 'imageUrl': null,
        'affordable': funds >= (i[2] as int),
      };

  Map<String, dynamic> _shopOf(Row c) {
    final funds = numOf(c, 'earnings') - numOf(c, 'spent');
    final seasonNo = numOf(c, 'season_no');
    if (!_shopOpen(c['flow_stage'], seasonNo)) return {'open': false, 'shopSeasonNo': null, 'funds': funds, 'purchasedThisSeason': null, 'items': []};
    final shopSeason = seasonNo - 1;
    final id = numOf(c, 'id');
    final bought = db.first('shop_purchases', (p) => p['career_id'] == id && p['season_no'] == shopSeason);
    return {
      'open': true, 'shopSeasonNo': shopSeason, 'funds': funds,
      'purchasedThisSeason': bought == null ? null : _item(shopItems.firstWhere((i) => i[0] == bought['item_key']), funds),
      'items': [for (final i in _stock(id, shopSeason)) _item(i, funds)],
    };
  }

  Map<String, dynamic> shop(String userId) => _shopOf(activeRow(userId));

  Map<String, dynamic> buy(String userId, Map<String, dynamic>? input) {
    final body = input ?? const <String, dynamic>{};
    onlyKeys(body, {'itemKey'});
    final key = body['itemKey'];
    if (key is! String || key.trim().isEmpty) throw invalid('itemKey', '상품 키를 보내 주세요.');
    final c = activeRow(userId);
    final seasonNo = numOf(c, 'season_no');
    if (!_shopOpen(c['flow_stage'], seasonNo)) throw ApiProblem(409, 'SHOP_CLOSED', '지금은 상점이 닫혀 있습니다.');
    final id = numOf(c, 'id');
    final shopSeason = seasonNo - 1;
    if (db.count('shop_purchases', (p) => p['career_id'] == id && p['season_no'] == shopSeason) > 0) {
      throw ApiProblem(409, 'SHOP_LIMIT', '이번 시즌에는 이미 하나를 샀습니다.');
    }
    final item = shopItems.where((i) => i[0] == key).firstOrNull;
    if (item == null) throw ApiProblem(404, 'NOT_FOUND', '없는 상품입니다.');
    if (db.count('shop_purchases', (p) => p['career_id'] == id && p['item_key'] == key) > 0) {
      throw ApiProblem(409, 'ALREADY_OWNED', '이미 가지고 있는 상품입니다.');
    }
    if (!_stock(id, shopSeason).any((i) => i[0] == key)) throw stateInvalid('이번 시즌에 들어온 상품이 아닙니다.');
    final funds = numOf(c, 'earnings') - numOf(c, 'spent');
    final price = item[2] as int;
    if (funds < price) throw ApiProblem(409, 'FUNDS_LOW', '보유 자금이 부족합니다.');
    final attrs = attrsOf(c);
    double? before, after;
    Map<String, dynamic>? shown;
    if (item[3] != 'AGING') {
      final i = GameRules.attrs.indexOf(item[3] as String);
      before = attrs[i];
      attrs[i] = round3(math.min(99, attrs[i] + (item[4] as num)));
      after = attrs[i];
      shown = {'before': jround(before), 'after': jround(after)};
    }
    final ovr = GameRules.ovr(c['position'], attrs);
    bump(c, {
      for (var i = 0; i < 6; i++) GameRules.attrColumns[i]: attrs[i],
      'ovr': ovr, 'peak_ovr': math.max(numOf(c, 'peak_ovr'), ovr),
      'peak_ovr_year': ovr > numOf(c, 'peak_ovr') ? numOf(c, 'current_year') - 1 : c['peak_ovr_year'], 'spent': numOf(c, 'spent') + price,
    });
    db.insert('shop_purchases', {'career_id': id, 'item_key': key, 'season_no': shopSeason, 'price': price, 'purchased_at': nowIso()});
    return {'itemKey': key, 'name': item[1], 'price': price, 'effectAttr': item[3], 'before': before, 'after': after, 'shown': shown,
      'funds': funds - price, 'ovr': ovr};
  }

  // ================= 반응(ReactionService) =================

  static String _situation(bool trophy, bool award, bool injured, bool serving, double? rating) {
    if (trophy) return 'champion';
    if (award) return 'award';
    if (injured) return 'injury';
    if (serving) return 'military';
    if (rating != null && rating >= 7.0) return 'great';
    if (rating != null && rating < 6.3) return 'poor';
    return 'average';
  }

  static final _slot = RegExp(r'\{(\w+)\}(은|는|이|가|을|를|과|와)?');

  static String _fill(String text, Map<String, Object?> vars) => text.replaceAllMapped(_slot, (m) {
        final v = (vars[m.group(1)] ?? '').toString();
        final josa = m.group(2);
        return josa == null ? v : v + _josa(v, josa);
      });

  static String _josa(String word, String given) {
    if (word.isEmpty) return given;
    final last = word.codeUnitAt(word.length - 1);
    bool batchim;
    if (last >= 0xAC00 && last <= 0xD7A3) {
      batchim = (last - 0xAC00) % 28 != 0;
    } else if (last >= 0x30 && last <= 0x39) {
      batchim = '013678'.contains(String.fromCharCode(last));
    } else {
      batchim = false;
    }
    return switch (given) {
      '은' || '는' => batchim ? '은' : '는',
      '이' || '가' => batchim ? '이' : '가',
      '을' || '를' => batchim ? '을' : '를',
      _ => batchim ? '과' : '와',
    };
  }

  void _createReactions(int careerId, int seed, int seasonNo, String situation, Map<String, Object?> vars) {
    final existing = db.where('reactions', (r) => r['career_id'] == careerId && r['season_no'] == seasonNo).map((r) => numOf(r, 'sort_order'));
    final base = existing.isEmpty ? 100 : (existing.reduce(math.max) ~/ 100 + 1) * 100;
    final r = SeasonEngine.rng(seed, 'reaction:$situation', seasonNo);
    final root = cat.reactions;
    final sits = root['situations'] as Map<String, dynamic>;
    final s = (sits[situation] ?? sits['average']) as Map<String, dynamic>;
    final media = (root['media'] as List).cast<String>();
    final communities = (root['communities'] as List).cast<String>();
    final nicks = [...(root['nicknames'] as List).cast<String>()];
    final times = (root['times'] as List).cast<String>();
    T pick<T>(List<T> l) => l[r.nextInt(l.length)];
    String cut(String x) => x.length <= 300 ? x : x.substring(0, 300);
    var order = base;
    Row add(Map<String, dynamic> row) => db.insert('reactions', {'career_id': careerId, 'season_no': seasonNo, 'situation_key': situation,
      'sort_order': order++, 'parent_id': null, 'tag': null, 'headline': null, 'likes': 0, ...row});
    final source = pick(media);
    add({'kind': 'ARTICLE', 'author_type': 'PRESS', 'source': source, 'author': '${pick(media)} 기자',
      'headline': _fill(pick((s['headlines'] as List).cast<String>()), vars), 'body': cut(_fill(pick((s['bodies'] as List).cast<String>()), vars)),
      'time_label': pick(times)});
    final comments = [...(s['comments'] as List).map((e) => Map<String, dynamic>.from(e as Map))];
    final commentIds = <int>[];
    for (var i = 0; i < 4 && comments.isNotEmpty; i++) {
      final cm = comments.removeAt(r.nextInt(comments.length));
      final row = add({'kind': 'COMMENT', 'author_type': 'FAN', 'source': pick(communities), 'author': nicks.removeAt(r.nextInt(nicks.length)),
        'tag': cm['tag'], 'body': cut(_fill(cm['text'] as String, vars)), 'likes': 3 + r.nextInt(300), 'time_label': pick(times)});
      commentIds.add(numOf(row, 'id'));
    }
    final reply = Map<String, dynamic>.from(pick(root['replies'] as List) as Map);
    add({'kind': 'REPLY', 'author_type': 'FAN', 'source': pick(communities), 'author': nicks.removeAt(r.nextInt(nicks.length)), 'tag': reply['tag'],
      'body': cut(_fill(reply['text'] as String, vars)), 'likes': r.nextInt(40), 'time_label': pick(times),
      'parent_id': commentIds.isEmpty ? null : commentIds[0]});
  }

  Map<String, dynamic> reactions(String userId, int? seasonNo) {
    final c = activeRow(userId);
    final id = numOf(c, 'id');
    final nos = db.where('reactions', (r) => r['career_id'] == id).map((r) => numOf(r, 'season_no')).toSet().toList()..sort((a, b) => b - a);
    final options = <Map<String, dynamic>>[];
    for (final n in nos) {
      final s = seasonOf(id, n);
      if (s != null) options.add({'seasonNo': n, 'seasonLabel': '${seasonLabel(s['path'], numOf(s, 'season_year'))} 시즌'});
    }
    if (options.isEmpty) return {'seasons': options, 'seasonNo': null, 'stories': []};
    final target = seasonNo ?? options.first['seasonNo'] as int;
    if (!options.any((o) => o['seasonNo'] == target)) throw ApiProblem(404, 'NOT_FOUND', '그 시즌의 반응이 없습니다.');
    final rows = db.where('reactions', (r) => r['career_id'] == id && r['season_no'] == target).toList()
      ..sort((a, b) => numOf(a, 'sort_order').compareTo(numOf(b, 'sort_order')));
    final articles = <int, Row>{};
    final comments = <int, List<Map<String, dynamic>>>{};
    final replies = <int, List<Map<String, dynamic>>>{};
    for (final r in rows) {
      final group = numOf(r, 'sort_order') ~/ 100;
      if (r['kind'] == 'ARTICLE') {
        articles[group] = r;
        continue;
      }
      final cm = {'id': r['id'], 'kind': r['kind'], 'source': r['source'], 'author': r['author'], 'tag': r['tag'], 'body': r['body'],
        'likes': r['likes'], 'timeLabel': r['time_label'], 'replies': <Map<String, dynamic>>[]};
      if (r['kind'] == 'REPLY' && r['parent_id'] != null) {
        replies.putIfAbsent(numOf(r, 'parent_id'), () => []).add(cm);
      } else {
        comments.putIfAbsent(group, () => []).add(cm);
      }
    }
    final stories = <Map<String, dynamic>>[];
    for (final g in articles.keys.toList().reversed) {
      final a = articles[g]!;
      stories.add({
        'situation': a['situation_key'], 'source': a['source'], 'headline': a['headline'], 'body': a['body'], 'timeLabel': a['time_label'],
        'comments': [for (final cm in comments[g] ?? const <Map<String, dynamic>>[]) {...cm, 'replies': replies[cm['id']] ?? []}],
      });
    }
    return {'seasons': options, 'seasonNo': target, 'stories': stories};
  }

  // ================= 기록·순위(RecordsService, StandingsService) =================

  Map<String, dynamic> records(String userId) => _recordsOf(numOf(activeRow(userId), 'id'));

  Map<String, dynamic> _recordsOf(int careerId) {
    final seasons = {for (final s in seasonsOf(careerId)) s['id']: s};
    final honors = db.where('awards', (a) => a['career_id'] == careerId).toList()
      ..sort((a, b) {
        final c = numOf(seasons[b['season_id']]!, 'season_no').compareTo(numOf(seasons[a['season_id']]!, 'season_no'));
        return c != 0 ? c : numOf(a, 'id').compareTo(numOf(b, 'id'));
      });
    Map<String, dynamic> honor(Row a) {
      final s = seasons[a['season_id']]!;
      return {'kind': a['kind'], 'name': a['name'], 'detail': a['detail'], 'seasonNo': s['season_no'],
        'seasonLabel': seasonLabel(s['path'], numOf(s, 'season_year')), 'competitionKey': a['competition_key']};
    }

    final trophies = honors.where((h) => h['kind'] == 'TROPHY').map(honor).toList();
    final awards = honors.where((h) => h['kind'] == 'AWARD').map(honor).toList();
    final rows = <Map<String, dynamic>>[];
    for (final s in seasons.values) {
      for (final r in _compsOf(numOf(s, 'id'))) {
        rows.add({
          'seasonNo': s['season_no'], 'seasonLabel': seasonLabel(s['path'], numOf(s, 'season_year')), 'teamId': r['team_id'],
          'teamName': cat.affiliation(r['team_id']).name, 'competitionKey': r['competition_key'], 'competitionName': r['competition_name'],
          'scope': r['scope'], 'games': r['games'], 'points': r['points'], 'rebounds': r['rebounds'], 'assists': r['assists'],
          'avgRating': r['avg_rating'] == null ? null : round2(dblOf(r, 'avg_rating')), 'resultLabel': r['result_label'],
        });
      }
    }
    return {'trophyCount': trophies.length, 'awardCount': awards.length, 'trophies': trophies, 'awards': awards, 'rows': rows};
  }

  List<String> _awardNames(int careerId, String kind) {
    final seasons = {for (final s in seasonsOf(careerId)) s['id']: s};
    final list = db.where('awards', (a) => a['career_id'] == careerId && a['kind'] == kind).toList()
      ..sort((a, b) {
        final c = numOf(seasons[a['season_id']]!, 'season_no').compareTo(numOf(seasons[b['season_id']]!, 'season_no'));
        return c != 0 ? c : numOf(a, 'id').compareTo(numOf(b, 'id'));
      });
    return [for (final a in list) '${a['name']} (${seasons[a['season_id']]!['season_year']})'];
  }

  Map<String, dynamic> standings(String userId, int? seasonNo) {
    final c = activeRow(userId);
    final id = numOf(c, 'id');
    var target = seasonNo;
    if (target == null) {
      final withRank = seasonsOf(id).where((s) => s['team_rank'] != null);
      if (withRank.isEmpty) throw ApiProblem(404, 'NO_STANDINGS', '아직 리그 순위가 있는 시즌이 없어요.');
      target = numOf(withRank.last, 'season_no');
    }
    if (target < 1) throw ApiProblem(400, 'VALIDATION_ERROR', '입력값을 확인해 주세요.', {'seasonNo': '시즌 번호는 1 이상의 숫자예요.'});
    final s = seasonOf(id, target);
    if (s == null || s['team_rank'] == null) throw ApiProblem(404, 'NO_STANDINGS', '그 시즌에는 리그 순위가 없어요.');
    final league = _compsOf(numOf(s, 'id'))
        .where((r) => r['scope'] != 'NATIONAL')
        .map((r) => cat.competition(r['competition_key']))
        .whereType<CompetitionTemplate>()
        .where((t) => t.type == 'LEAGUE')
        .firstOrNull;
    if (league == null) throw ApiProblem(404, 'NO_STANDINGS', '그 시즌에는 리그 순위가 없어요.');
    final teamId = s['team_id'] as String;
    final mine = cat.affiliation(teamId);
    final me = StandCandidate(teamId, mine.name, mine.logoUrl, cat.team(teamId)?.strength ?? 0);
    final team = cat.team(teamId);
    List<StandCandidate> pool;
    if (s['path'] == 'PROFESSIONAL' && team != null) {
      pool = [for (final t in cat.teamsIn(team.league)) StandCandidate(t.id, t.name, t.logoUrl, t.strength)];
    } else {
      final country = cat.school(teamId)?.country ?? c['nationality'] as String;
      final list = s['path'] == 'UNIVERSITY' ? cat.universities(country) : cat.highSchools(country);
      pool = [for (final x in list) StandCandidate(x.id, x.name, x.logoUrl, 0)];
    }
    final rank = numOf(s, 'team_rank');
    return {
      'seasonNo': target, 'seasonLabel': seasonLabel(s['path'], numOf(s, 'season_year')), 'competitionName': league.name,
      'teamCount': league.teams, 'games': league.games, 'myRank': rank, 'playoffTeams': league.playoffTeams,
      'rows': Standings.build(numOf(c, 'seed'), target, me, pool, league.teams, league.games, rank),
    };
  }

  // ================= 대표팀(NationalService) =================

  NationalCall? _call(Row c) {
    if (c['flow_stage'] != 'ready') return null;
    final country = c['nationality'] as String;
    final seasons = seasonsOf(numOf(c, 'id'));
    final last = seasons.isEmpty ? null : seasons.last;
    return NationalTeam.call(NationalTeam.editions(cat.series, cat.nationalKnown, country, numOf(c, 'current_year')),
        cat.nationalThresholds[country] as Map<String, dynamic>, numOf(c, 'age'), numOf(c, 'ovr'), last == null ? null : numOf(last, 'games'),
        (last?['avg_rating'] as num?)?.toDouble(), c['national_retired'] == true, c['military_status'] == 'ACTIVE');
  }

  static String _countryName(String code) => code == 'KR' ? '대한민국' : '미국';

  Map<String, dynamic>? _callView(Row c) {
    final call = _call(c);
    if (call == null) return null;
    final e = call.edition;
    final decision = e.key == c['national_call_key'] ? c['national_call_decision'] : 'PENDING';
    final country = c['nationality'] as String;
    return {'key': e.key, 'name': e.name, 'host': e.host, 'dates': e.dates, 'role': call.role, 'decision': decision,
      'countryCode': country, 'countryName': _countryName(country)};
  }

  List<Map<String, dynamic>> _schedule(Row c) {
    if (c['national_retired'] == true) return [];
    final age = numOf(c, 'age');
    final year = numOf(c, 'current_year');
    return NationalTeam.schedule(cat.series, cat.nationalKnown, c['nationality'], year, 4)
        .where((e) => age + (e.year - year) <= e.series.maxAge)
        .take(4)
        .map((e) => {'key': e.key, 'name': e.name, 'host': e.host, 'dates': e.dates})
        .toList();
  }

  Map<String, dynamic> nationalDecision(String userId, Map<String, dynamic>? body) {
    onlyKeys(body, {'join'});
    final join = body!['join'];
    if (join is! bool) throw invalid('join', '합류 여부(true/false)를 보내 주세요.');
    final c = activeRow(userId);
    final call = _call(c);
    if (call == null) throw ApiProblem(409, 'NO_NATIONAL_CALL', '이번 시즌에는 대표팀 소집이 없어요.');
    if (call.edition.key == c['national_call_key'] && c['national_call_decision'] != 'PENDING') throw stateInvalid('이미 대표팀 소집에 답했어요.');
    bump(c, {'national_call_key': call.edition.key, 'national_call_role': call.role, 'national_call_decision': join ? 'JOINED' : 'DECLINED'},
        where: (r) => r['flow_stage'] == 'ready');
    return _callView(c)!;
  }

  NationalResult? _playIfJoined(Row c, int seasonNo) {
    final call = _call(c);
    if (call == null) return null;
    final answered = call.edition.key == c['national_call_key'] && c['national_call_decision'] != 'PENDING';
    if (!answered) throw ApiProblem(409, 'NATIONAL_DECISION_REQUIRED', '대표팀 소집에 먼저 답해 주세요.');
    if (c['national_call_decision'] != 'JOINED') return null;
    final country = c['nationality'] as String;
    final need = ((cat.nationalThresholds[country] as Map<String, dynamic>)[call.edition.series.youth ? 'youth' : 'adult'] as num).toInt();
    return NationalTeam.play(numOf(c, 'seed'), seasonNo, country, call, c['position'], numOf(c, 'ovr'), need);
  }

  Series _seriesOf(String editionKey) => cat.series.firstWhere((s) => s.type == editionKey.substring(0, editionKey.indexOf('-')));

  // ================= 프로 요청(ProCareerService) =================

  Row _proReady(String userId) {
    final c = activeRow(userId);
    if (c['path'] != 'PROFESSIONAL') throw stateInvalid('프로 선수만 요청할 수 있어요.');
    if (c['flow_stage'] != 'ready') throw stateInvalid('시즌 준비 단계에서만 요청할 수 있어요.');
    return c;
  }

  Map<String, dynamic> raise(String userId) {
    final c = _proReady(userId);
    final mil = c['military_status'];
    if (mil == 'ACTIVE' || mil == 'SANGMU') throw stateInvalid('병역 복무 중에는 연봉 협상을 할 수 없어요.');
    final id = numOf(c, 'id');
    final seasonNo = numOf(c, 'season_no');
    if (db.count('contract_requests', (r) => r['career_id'] == id && r['kind'] == 'RAISE' && r['season_no'] == seasonNo) > 0) {
      throw ApiProblem(409, 'REQUEST_LIMIT', '연봉 인상 협상은 한 시즌에 한 번만 요청할 수 있어요.');
    }
    final seasons = seasonsOf(id);
    final rating = seasons.isEmpty ? null : (seasons.last['avg_rating'] as num?)?.toDouble();
    final previous = numOf(c, 'wage');
    final requested = ProRules.requestedWage(previous);
    final ok = ProRules.raiseAccepted(numOf(c, 'seed'), seasonNo, ProRules.raiseChance(rating, numOf(c, 'fame'), numOf(c, 'age')));
    final text = ProRules.raiseText(ok, requested, previous);
    bump(c, ok ? {'wage': requested} : {});
    db.insert('contract_requests', {'career_id': id, 'season_no': seasonNo, 'kind': 'RAISE', 'requested_wage': requested,
      'previous_wage': previous, 'result': ok ? 'ACCEPTED' : 'REJECTED', 'result_text': text});
    return {'result': ok ? 'ACCEPTED' : 'REJECTED', 'requestedWage': requested, 'previousWage': previous, 'wage': ok ? requested : previous,
      'resultText': text};
  }

  Map<String, dynamic> retireNational(String userId) {
    final c = _proReady(userId);
    if (c['national_retired'] == true) throw stateInvalid('이미 국가대표 은퇴를 선언했어요.');
    bump(c, {'national_retired': true});
    return {'nationalRetired': true};
  }

  Map<String, dynamic> enlist(String userId, Map<String, dynamic>? body) {
    onlyKeys(body, {'type'});
    final type = oneOf(body!, 'type', {'SANGMU', 'ACTIVE'}, null);
    final c = _proReady(userId);
    if (c['military_status'] != 'PENDING') throw stateInvalid('지금은 병역을 신청할 수 없어요.');
    final age = numOf(c, 'age');
    if (age < ProRules.minApplyAge) throw stateInvalid('${ProRules.minApplyAge}세부터 신청할 수 있어요.');
    if (type == 'SANGMU') {
      final why = ProRules.sangmuRejection(age, numOf(c, 'ovr'));
      if (why != null) throw ApiProblem(409, 'MILITARY_REJECTED', why);
    }
    bump(c, {'military_status': type, 'military_months': 0});
    return {'militaryStatus': type, 'military': ProRules.militaryLabel(type, 0)};
  }

  // ================= 은퇴(RetirementService, RetirementExtras) =================

  Map<String, dynamic> retire(String userId) {
    final c = activeRow(userId);
    if (!const {'ready', 'path', 'contract'}.contains(c['flow_stage'])) throw stateInvalid('시즌 결과를 확인한 뒤에 은퇴할 수 있습니다.');
    final id = numOf(c, 'id');
    bump(c, {'status': 'RETIRED', 'flow_stage': 'retired', 'retired_at': nowIso(), 'retire_reason': 'SELF'});
    for (final o in db.where('offers', (o) => o['career_id'] == id && o['status'] == 'PENDING')) {
      o['status'] = 'EXPIRED';
      o['decided_at'] = nowIso();
    }
    _finishRetirement(id);
    return _retireSummary(id);
  }

  List<Row> _retiredOf(String userId) => db.where('careers', (c) => c['user_id'] == userId && c['status'] == 'RETIRED').toList()
    ..sort((a, b) {
      final t = (b['retired_at'] as String).compareTo(a['retired_at'] as String);
      return t != 0 ? t : numOf(b, 'id').compareTo(numOf(a, 'id'));
    });

  Map<String, dynamic> retirement(String userId, int? careerId) {
    if (careerId == null) {
      final list = _retiredOf(userId);
      if (list.isEmpty) throw ApiProblem(404, 'NOT_FOUND', '은퇴한 커리어가 없습니다.');
      return _retireSummary(numOf(list.first, 'id'));
    }
    if (!_retiredOf(userId).any((c) => c['id'] == careerId)) throw ApiProblem(404, 'NOT_FOUND', '은퇴한 커리어가 없습니다.');
    return _retireSummary(careerId);
  }

  ({int g, int p, int r, int a, int s, int b, double? rs, int teams}) _proSums(int careerId, {bool onlyPlayed = false, bool pro = true}) {
    final list = seasonsOf(careerId).where((s) => (!pro || s['path'] == 'PROFESSIONAL') && (!onlyPlayed || numOf(s, 'games') > 0)).toList();
    int sum(String k) => list.fold(0, (x, s) => x + numOf(s, k));
    final rated = list.where((s) => s['avg_rating'] != null);
    final rs = rated.isEmpty ? null : rated.fold<double>(0, (x, s) => x + dblOf(s, 'avg_rating') * numOf(s, 'games'));
    return (g: sum('games'), p: sum('points'), r: sum('rebounds'), a: sum('assists'), s: sum('steals'), b: sum('blocks'), rs: rs,
      teams: list.map((s) => s['team_id']).toSet().length);
  }

  Map<String, dynamic> _retireSummary(int id) {
    final c = careerById(id);
    final rows = seasonsOf(id);
    final firstYear = rows.isEmpty ? numOf(c, 'current_year') : numOf(rows.first, 'season_year');
    final lastYear = rows.isEmpty ? firstYear : numOf(rows.last, 'season_year');
    final pro = _proSums(id);
    final proRating = pro.g == 0 || pro.rs == null ? null : jround(pro.rs! / pro.g * 10) / 10.0;
    final earnings = numOf(c, 'earnings');
    return {
      'careerId': id, 'nickname': c['nickname'], 'position': c['position'], 'jerseyNumber': c['jersey_number'],
      'period': firstYear == lastYear ? '$firstYear' : '$firstYear–$lastYear', 'seasons': rows.length, 'retiredAge': c['age'],
      'proTotals': {'games': pro.g, 'points': pro.p, 'rebounds': pro.r, 'assists': pro.a, 'avgRating': proRating},
      'peakOvr': c['peak_ovr'], 'peakOvrYear': c['peak_ovr_year'], 'funds': earnings - numOf(c, 'spent'), 'totalEarnings': earnings,
      'history': rows.map(_summary).toList(), 'trophies': _awardNames(id, 'TROPHY'), 'awards': _awardNames(id, 'AWARD'),
      'similarPlayer': _similar(c), 'legend': _legend(c),
    };
  }

  List<double> _perGame(int careerId) {
    var s = _proSums(careerId);
    if (s.g == 0) s = _proSums(careerId, pro: false);
    if (s.g == 0) return [0, 0, 0];
    return [round1(s.p / s.g), round1(s.r / s.g), round1(s.a / s.g)];
  }

  Map<String, dynamic> _similar(Row c) {
    final pg = _perGame(numOf(c, 'id'));
    final ranked = Lookalike.rank(cat.archetypes, c['position'], attrsOf(c).sublist(0, 6), pg);
    Map<String, dynamic> v(LookMatch m) => {'key': m.archetype.key, 'name': m.archetype.name, 'title': m.archetype.title,
      'text': m.archetype.text, 'country': m.archetype.country, 'position': m.archetype.position, 'percent': m.percent};
    return {
      'best': v(ranked.first),
      'sameCountry': ranked.skip(1).where((m) => m.archetype.country == c['nationality']).take(2).map(v).toList(),
      'myPerGame': pg,
    };
  }

  Map<String, dynamic>? _legend(Row c) {
    final id = numOf(c, 'id');
    final counts = <String, int>{};
    for (final s in seasonsOf(id).where((s) => s['path'] == 'PROFESSIONAL' && numOf(s, 'games') > 0)) {
      counts[s['team_id']] = (counts[s['team_id']] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    final top = counts.entries.toList()
      ..sort((a, b) {
        final x = b.value.compareTo(a.value);
        return x != 0 ? x : a.key.compareTo(b.key);
      });
    if (top.first.value < 6) return null;
    final teamId = top.first.key;
    final seasonTeam = {for (final s in seasonsOf(id)) s['id']: s['team_id']};
    final honors = db.count('awards', (a) => a['career_id'] == id && seasonTeam[a['season_id']] == teamId && (a['kind'] == 'TROPHY' || a['award_key'] == 'mvp'));
    if (honors == 0 && numOf(c, 'fame') < 30) return null;
    return {'teamId': teamId, 'teamName': cat.affiliation(teamId).name, 'seasons': top.first.value, 'jerseyNumber': c['jersey_number']};
  }

  void _finishRetirement(int careerId) {
    final c = careerById(careerId);
    final s = _similar(c);
    final legend = _legend(c);
    c['similar_archetype_key'] = (s['best'] as Map)['key'];
    c['similar_percent'] = (s['best'] as Map)['percent'];
    c['legend_team_id'] = legend?['teamId'];
    final seasons = seasonsOf(careerId);
    if (seasons.isNotEmpty) {
      _createReactions(careerId, numOf(c, 'seed'), numOf(seasons.last, 'season_no'), legend != null ? 'retireLegend' : 'retire', {
        'name': c['nickname'], 'team': legend != null ? legend['teamName'] : cat.affiliation(c['team_id']).name,
        'number': '${c['jersey_number']}', 'age': '${c['age']}',
      });
    }
    _registerRanking(careerId);
  }

  // ================= 랭킹(RankingService) =================

  /// 시연용 8명을 오늘 날짜로 넣는다(원래 서버는 005_demo_rankings.sql로 넣었다).
  void ensureDemoRankings() {
    final today = todayIso();
    if (db.count('ranking_entries', (r) => r['user_id'] == 'demo' && r['ranking_date'] == today) > 0) return;
    var minute = 5;
    for (final d in demoRankings) {
      db.insert('ranking_entries', {
        'career_id': null, 'user_id': 'demo', 'nickname': d[0], 'position': d[1], 'nationality': d[2], 'avatar_id': d[3],
        'mvp_count': d[4], 'peak_ovr': d[5], 'award_count': d[6], 'career_points': d[7], 'seasons': d[8], 'games': d[9],
        'rebounds': d[10], 'assists': d[11], 'steals': d[12], 'blocks': d[13], 'avg_rating': d[14], 'trophy_count': d[15],
        'one_club': d[16], 'registered_at': '${today}T00:${two(minute++)}:00', 'ranking_date': today,
      });
    }
  }

  void _registerRanking(int careerId) {
    final c = careerById(careerId);
    final pro = _proSums(careerId, onlyPlayed: true);
    if (pro.g == 0) return;
    if (db.count('ranking_entries', (r) => r['career_id'] == careerId) > 0) return;
    final today = todayIso();
    if (db.count('ranking_entries', (r) => r['user_id'] == c['user_id'] && r['ranking_date'] == today) >= 3) return;
    final awards = db.where('awards', (a) => a['career_id'] == careerId).toList();
    db.insert('ranking_entries', {
      'career_id': careerId, 'user_id': c['user_id'], 'nickname': c['nickname'], 'position': c['position'], 'nationality': c['nationality'],
      'avatar_id': c['avatar_id'], 'mvp_count': awards.where((a) => a['kind'] == 'AWARD' && a['award_key'] == 'mvp').length,
      'peak_ovr': c['peak_ovr'], 'award_count': awards.where((a) => a['kind'] == 'AWARD').length, 'career_points': pro.p,
      'seasons': seasonsOf(careerId).length, 'games': pro.g, 'rebounds': pro.r, 'assists': pro.a, 'steals': pro.s, 'blocks': pro.b,
      'avg_rating': pro.rs == null ? null : jround(pro.rs! / pro.g * 100) / 100.0,
      'trophy_count': awards.where((a) => a['kind'] == 'TROPHY').length, 'one_club': pro.teams == 1,
      'registered_at': nowIso(), 'ranking_date': today,
    });
  }

  static DateTime _cutoff(DateTime now) => DateTime(now.year, now.month, now.day, now.hour, now.minute < 30 ? 0 : 30);

  Map<String, dynamic> board(String? userId, String? dateParam, String? filter) {
    ensureDemoRankings();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime date;
    if (dateParam == null || dateParam.trim().isEmpty) {
      date = today;
    } else {
      final p = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dateParam) ? DateTime.tryParse(dateParam) : null;
      if (p == null) throw ApiProblem(400, 'VALIDATION_ERROR', '날짜 형식을 확인해 주세요.', {'date': 'YYYY-MM-DD 형식이어야 합니다.'});
      date = p;
    }
    if (date.isAfter(today) || date.isBefore(today.subtract(const Duration(days: 6)))) {
      throw ApiProblem(400, 'VALIDATION_ERROR', '최근 7일만 볼 수 있어요.', {'date': '최근 7일 안의 날짜를 고르세요.'});
    }
    final f = filter ?? 'all';
    if (!const {'all', 'guard', 'forward', 'center', 'oneclub'}.contains(f)) {
      throw ApiProblem(400, 'VALIDATION_ERROR', '필터를 확인해 주세요.', {'filter': 'all, guard, forward, center, oneclub 중 하나'});
    }
    final isToday = date == today;
    final cut = isToday ? _cutoff(now) : date.add(const Duration(days: 1));
    final dateStr = date.toIso8601String().substring(0, 10);
    final entries = db
        .where('ranking_entries', (r) => r['ranking_date'] == dateStr && !DateTime.parse(r['registered_at']).isAfter(cut))
        .map((r) => _entry(r, userId))
        .toList();
    final all = _ranked(entries);
    bool matches(Map<String, dynamic> e) => switch (f) {
          'guard' => e['position'] == 'PG' || e['position'] == 'SG',
          'forward' => e['position'] == 'SF' || e['position'] == 'PF',
          'center' => e['position'] == 'C',
          'oneclub' => e['oneClub'] == true,
          _ => true,
        };
    final dates = [
      for (var i = 0; i < 7; i++)
        () {
          final d = today.subtract(Duration(days: i));
          return {'date': d.toIso8601String().substring(0, 10), 'label': '${i == 0 ? '오늘 ' : ''}${d.month}.${d.day}'};
        }(),
    ];
    return {
      'date': dateStr, 'dates': dates, 'aggregatedAt': isToday ? '${two(cut.hour)}:${two(cut.minute)}' : '24:00', 'total': all.length,
      'best5': [for (final pos in GameRules.positions) {'position': pos, 'entry': all.where((e) => e['position'] == pos).firstOrNull}],
      'top100': all.where(matches).take(100).toList(), 'mine': userId == null ? [] : _mine(userId),
    };
  }

  Map<String, dynamic> _entry(Row r, String? userId) => {
        'id': r['id'], 'careerId': r['career_id'], 'nickname': r['nickname'], 'position': r['position'], 'nationality': r['nationality'],
        'avatarId': r['avatar_id'], 'mvpCount': r['mvp_count'], 'peakOvr': r['peak_ovr'], 'awardCount': r['award_count'],
        'careerPoints': r['career_points'], 'seasons': r['seasons'], 'games': r['games'], 'trophyCount': r['trophy_count'],
        'oneClub': r['one_club'], 'registeredAt': r['registered_at'], 'rank': 0, 'mine': userId != null && userId == r['user_id'],
        'stats': {'rebounds': r['rebounds'], 'assists': r['assists'], 'steals': r['steals'], 'blocks': r['blocks'],
          'avgRating': (r['avg_rating'] as num?)?.toDouble()},
      };

  static List<Map<String, dynamic>> _ranked(List<Map<String, dynamic>> list) {
    final sorted = [...list]..sort((a, b) {
        for (final k in ['mvpCount', 'peakOvr', 'awardCount', 'careerPoints']) {
          final c = (b[k] as int).compareTo(a[k] as int);
          if (c != 0) return c;
        }
        return (a['registeredAt'] as String).compareTo(b['registeredAt'] as String);
      });
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < sorted.length; i++) {
      final e = sorted[i];
      var rank = i + 1;
      if (i > 0) {
        final p = sorted[i - 1];
        if (['mvpCount', 'peakOvr', 'awardCount', 'careerPoints'].every((k) => p[k] == e[k])) rank = out[i - 1]['rank'] as int;
      }
      out.add({...e, 'rank': rank});
    }
    return out;
  }

  List<Map<String, dynamic>> _mine(String userId) => [
        for (final c in _retiredOf(userId))
          () {
            final id = numOf(c, 'id');
            final reg = db.count('ranking_entries', (r) => r['career_id'] == id) > 0;
            final pro = seasonsOf(id).where((s) => s['path'] == 'PROFESSIONAL' && numOf(s, 'games') > 0).length;
            return {
              'careerId': id, 'nickname': c['nickname'], 'position': c['position'], 'seasons': seasonsOf(id).length, 'peakOvr': c['peak_ovr'],
              'trophies': db.count('awards', (a) => a['career_id'] == id && a['kind'] == 'TROPHY'), 'registered': reg,
              'statusText': reg ? '랭킹에 등록됐어요' : pro == 0 ? '성인 무대 기록이 없어 랭킹 대상이 아니에요' : '하루 등록 한도를 넘어 랭킹에 들어가지 않았어요',
              'retiredAt': (c['retired_at'] as String?)?.substring(0, 10),
            };
          }(),
      ];

  List<Map<String, dynamic>> todayTop(int n) => (board(null, null, 'all')['top100'] as List).cast<Map<String, dynamic>>().take(n).toList();

  // ================= 대결(BattleService) =================

  static List<double> _scaleTo(String position, List<double> attrs, int target) {
    if (GameRules.ovr(position, attrs) == target) return [...attrs];
    final w = GameRules.ovrWeights[position]!;
    var exact = 0.0;
    for (var i = 0; i < 7; i++) exact += attrs[i] * w[i];
    if (exact <= 0) return [...attrs];
    final f = target / exact;
    return [for (final a in attrs) math.min(99, a * f)];
  }

  Map<String, dynamic> _snapCareer(Row c) {
    final pos = c['position'] as String;
    var a = attrsOf(c);
    final active = c['status'] == 'ACTIVE';
    if (!active) a = _scaleTo(pos, a, numOf(c, 'peak_ovr'));
    return {'nickname': c['nickname'], 'position': pos, 'ovr': GameRules.ovr(pos, a), 'avatarId': c['avatar_id'],
      'status': active ? 'ACTIVE' : 'RETIRED', 'attrs': a};
  }

  Map<String, dynamic> _snapEntry(Row e) {
    final pos = e['position'] as String;
    final peak = numOf(e, 'peak_ovr');
    final career = e['career_id'] == null ? null : db.first('careers', (c) => c['id'] == e['career_id']);
    List<double> a;
    if (career != null) {
      a = _scaleTo(pos, attrsOf(career), peak);
    } else {
      final shapes = (cat.archetypes.where((x) => x.position == pos).toList()..sort((x, y) => x.key.compareTo(y.key))).map((x) => x.attrs).toList();
      final six = shapes.isEmpty ? [60.0, 60.0, 60.0, 60.0, 60.0, 60.0] : shapes[floorMod(numOf(e, 'id'), shapes.length)];
      final mean = six.fold<double>(0, (s, v) => s + v / 6);
      a = _scaleTo(pos, [...six.take(6), mean], peak);
    }
    return {'nickname': e['nickname'], 'position': pos, 'ovr': GameRules.ovr(pos, a), 'avatarId': e['avatar_id'], 'status': 'RANKED', 'attrs': a};
  }

  static Side _side(Map<String, dynamic> s) =>
      Side(s['nickname'], s['position'], s['ovr'], [for (final x in s['attrs'] as List) (x as num).toDouble()]);
  static List<int> _visible(List a) => [for (var i = 0; i < 6; i++) jround((a[i] as num).toDouble())];

  List<Row> _myCareers(String userId) => db.where('careers', (c) => c['user_id'] == userId).toList()
    ..sort((a, b) {
      final s = (a['status'] == 'ACTIVE' ? 0 : 1).compareTo(b['status'] == 'ACTIVE' ? 0 : 1);
      if (s != 0) return s;
      final t = ((b['retired_at'] as String?) ?? '').compareTo((a['retired_at'] as String?) ?? '');
      return t != 0 ? t : numOf(b, 'id').compareTo(numOf(a, 'id'));
    });

  Map<String, dynamic> _player(Row c) {
    final s = _snapCareer(c);
    return {'careerId': c['id'], 'nickname': s['nickname'], 'position': s['position'], 'ovr': s['ovr'], 'status': s['status'],
      'avatarId': s['avatarId'], 'attrs': _visible(s['attrs'])};
  }

  Row _pickCareer(String userId, int? careerId) {
    final all = _myCareers(userId);
    if (all.isEmpty) throw ApiProblem(404, 'NO_CAREER', '대결에 내보낼 선수가 없어요. 먼저 선수를 만들어 주세요.');
    if (careerId == null) return all.first;
    final c = all.where((c) => c['id'] == careerId).firstOrNull;
    if (c == null) throw ApiProblem(404, 'NOT_FOUND', '내 선수를 찾을 수 없어요.');
    return c;
  }

  List<Row> _candidateEntries(String userId) {
    final list = db.where('ranking_entries', (r) {
      if (r['user_id'] == userId) return false;
      if (r['career_id'] != null) return true;
      return !db.t('ranking_entries').any((n) => n['career_id'] == null && n['user_id'] == r['user_id'] && n['nickname'] == r['nickname'] &&
          ((n['ranking_date'] as String).compareTo(r['ranking_date']) > 0 || (n['ranking_date'] == r['ranking_date'] && numOf(n, 'id') > numOf(r, 'id'))));
    }).toList()
      ..sort((a, b) {
        final c = numOf(b, 'peak_ovr').compareTo(numOf(a, 'peak_ovr'));
        return c != 0 ? c : numOf(a, 'id').compareTo(numOf(b, 'id'));
      });
    return list;
  }

  Row _representative(Row e) {
    if (e['career_id'] != null) return e;
    final rows = db.where('ranking_entries', (r) => r['career_id'] == null && r['user_id'] == e['user_id'] && r['nickname'] == e['nickname']).toList()
      ..sort((a, b) {
        final d = (b['ranking_date'] as String).compareTo(a['ranking_date'] as String);
        return d != 0 ? d : numOf(b, 'id').compareTo(numOf(a, 'id'));
      });
    return rows.isEmpty ? e : rows.first;
  }

  Map<String, dynamic> opponents(String userId, int? careerId, int page) {
    ensureDemoRankings();
    if (page < 0) throw ApiProblem(400, 'VALIDATION_ERROR', '입력값을 확인하세요.', {'page': '0 이상'});
    final mine = _myCareers(userId).map(_player).toList();
    final meRow = _pickCareer(userId, careerId);
    final me = _snapCareer(meRow);
    final mePlayer = _player(meRow);
    final today = todayIso();
    final fought = db.where('battles', (b) => b['user_id'] == userId && b['battle_date'] == today).map((b) => b['opponent_entry_id']).toSet();
    final all = <Map<String, dynamic>>[];
    for (final e in _candidateEntries(userId)) {
      final id = numOf(e, 'id');
      final done = fought.contains(id);
      final s = _snapEntry(e);
      all.add({
        'entryId': id, 'nickname': e['nickname'], 'position': e['position'], 'peakOvr': e['peak_ovr'], 'avatarId': e['avatar_id'],
        'nationality': e['nationality'], 'attrs': _visible(s['attrs']),
        'demo': e['career_id'] == null && (e['nickname'] as String).startsWith('시연용 '), 'available': !done,
        'reason': done ? '오늘 이미 대결했어요' : null, 'winChance': BattleEngine.expectedWinPercent(_side(me), _side(s)),
      });
    }
    final suggested = all.where((o) => o['available'] == true).toList()
      ..sort((a, b) {
        final x = ((a['peakOvr'] as int) - (mePlayer['ovr'] as int)).abs().compareTo(((b['peakOvr'] as int) - (mePlayer['ovr'] as int)).abs());
        return x != 0 ? x : (a['entryId'] as int).compareTo(b['entryId'] as int);
      });
    return {'myPlayers': mine, 'me': mePlayer, 'suggested': suggested.take(3).toList(), 'items': all.skip(page * 20).take(20).toList(),
      'page': page, 'total': all.length};
  }

  Map<String, dynamic> fight(String userId, Map<String, dynamic>? body) {
    onlyKeys(body, {'myCareerId', 'opponentEntryId'});
    int? pos(Object? v) => v is int && v >= 1 ? v : null;
    final career = pos(body!['myCareerId']), entryId = pos(body['opponentEntryId']);
    final errors = <String, String>{
      if (career == null) 'myCareerId': '내 선수 ID(1 이상의 정수)를 보내 주세요.',
      if (entryId == null) 'opponentEntryId': '상대 랭킹 ID(1 이상의 정수)를 보내 주세요.',
    };
    if (errors.isNotEmpty) throw ApiProblem(400, 'VALIDATION_ERROR', '입력값을 확인하세요.', errors);
    final meRow = _pickCareer(userId, career);
    final found = db.first('ranking_entries', (r) => r['id'] == entryId);
    if (found == null) throw ApiProblem(404, 'NOT_FOUND', '상대 선수를 찾을 수 없어요.');
    final entry = _representative(found);
    if (entry['user_id'] == userId) throw ApiProblem(400, 'SELF_OPPONENT', '내 선수와는 대결할 수 없어요.');
    final oppId = numOf(entry, 'id');
    final date = todayIso();
    if (db.count('battles', (b) => b['user_id'] == userId && b['opponent_entry_id'] == oppId && b['battle_date'] == date) > 0) {
      throw ApiProblem(409, 'SAME_OPPONENT_TODAY', '오늘은 이미 이 선수와 대결했어요. 내일 다시 도전해 주세요.');
    }
    final me = _snapCareer(meRow), opp = _snapEntry(entry);
    final epochDay = DateTime.parse(date).difference(DateTime(1970)).inDays;
    final seed = BattleEngine.seed(career!, oppId, epochDay);
    final r = BattleEngine.play(_side(me), _side(opp), seed);
    final saved = db.insert('battles', {
      'user_id': userId, 'career_id': career, 'opponent_entry_id': oppId, 'opponent_user_id': entry['user_id'], 'battle_date': date,
      'seed': seed, 'rules_version': BattleEngine.rulesVersion, 'my_snapshot': me, 'opp_snapshot': opp, 'my_score': r.myScore,
      'opp_score': r.oppScore, 'result': r.win ? 'WIN' : 'LOSS', 'quarters': r.quarters.map((q) => '${q[0]}-${q[1]}').join(','),
      'box_score': {'me': r.me, 'opp': r.opp}, 'highlights': r.highlights,
    });
    return battle(userId, numOf(saved, 'id'));
  }

  Map<String, dynamic> battle(String userId, int id) {
    final b = db.first('battles', (b) => b['id'] == id && b['user_id'] == userId);
    if (b == null) throw ApiProblem(404, 'NOT_FOUND', '대결 기록을 찾을 수 없어요.');
    final quarters = [
      for (final q in (b['quarters'] as String).split(','))
        {'my': int.parse(q.split('-')[0]), 'opp': int.parse(q.split('-')[1])},
    ];
    final box = b['box_score'] as Map;
    Map<String, dynamic> fighter(int? careerId, int? entryId, Map s, Map line) => {
          'careerId': careerId, 'entryId': entryId, 'nickname': s['nickname'], 'position': s['position'], 'ovr': s['ovr'],
          'avatarId': s['avatarId'], 'status': s['status'], 'points': line['points'], 'rebounds': line['rebounds'],
          'assists': line['assists'], 'steals': line['steals'], 'blocks': line['blocks'],
        };
    return {
      'id': id, 'battleDate': b['battle_date'], 'result': b['result'], 'myScore': b['my_score'], 'oppScore': b['opp_score'],
      'quarters': quarters, 'overtimes': quarters.length - 4,
      'me': fighter(b['career_id'] as int?, null, b['my_snapshot'] as Map, box['me'] as Map),
      'opp': fighter(null, b['opponent_entry_id'] as int?, b['opp_snapshot'] as Map, box['opp'] as Map),
      'highlights': b['highlights'], 'reward': null,
    };
  }

  // ================= 설정·의견(SettingsController, FeedbackController) =================

  Map<String, dynamic> settings(String userId) {
    final r = db.first('user_settings', (s) => s['user_id'] == userId);
    return r == null
        ? {'themeMode': 'SYSTEM', 'fontSize': 'NORMAL', 'updatedAt': null}
        : {'themeMode': r['theme_mode'], 'fontSize': r['font_size'], 'updatedAt': r['updated_at']};
  }

  Map<String, dynamic> putSettings(String userId, Map<String, dynamic>? body) {
    onlyKeys(body, {'themeMode', 'fontSize'});
    final theme = body!['themeMode'], font = body['fontSize'];
    final errors = <String, String>{};
    if (theme == null && font == null) errors['themeMode'] = 'themeMode 또는 fontSize 중 하나는 보내 주세요.';
    if (theme != null && !(theme is String && const {'LIGHT', 'DARK', 'SYSTEM'}.contains(theme))) errors['themeMode'] = 'LIGHT, DARK, SYSTEM 중 하나여야 합니다.';
    if (font != null && !(font is String && const {'SMALL', 'NORMAL', 'LARGE', 'XLARGE'}.contains(font))) errors['fontSize'] = 'SMALL, NORMAL, LARGE, XLARGE 중 하나여야 합니다.';
    if (errors.isNotEmpty) throw ApiProblem(400, 'VALIDATION_ERROR', '설정 값을 확인해 주세요.', errors);
    final now = settings(userId);
    var r = db.first('user_settings', (s) => s['user_id'] == userId);
    r ??= db.insert('user_settings', {'user_id': userId});
    r
      ..['theme_mode'] = theme ?? now['themeMode']
      ..['font_size'] = font ?? now['fontSize']
      ..['updated_at'] = nowIso();
    return settings(userId);
  }

  Map<String, dynamic> feedback(String userId, Map<String, dynamic>? body) {
    onlyKeys(body, {'q1', 'q2'});
    final errors = <String, String>{};
    if (!(body!['q1'] is String && const {'GREAT', 'GOOD', 'OK', 'BAD'}.contains(body['q1']))) errors['q1'] = 'GREAT, GOOD, OK, BAD 중 하나를 고르세요.';
    if (!(body['q2'] is String && const {'EVENTS', 'BALANCE', 'SCREENS', 'BUGS'}.contains(body['q2']))) errors['q2'] = 'EVENTS, BALANCE, SCREENS, BUGS 중 하나를 고르세요.';
    if (errors.isNotEmpty) throw ApiProblem(400, 'VALIDATION_ERROR', '답을 모두 골라 주세요.', errors);
    final today = todayIso();
    if (db.count('feedback', (f) => f['user_id'] == userId && (f['created_at'] as String).startsWith(today)) >= 3) {
      throw ApiProblem(409, 'FEEDBACK_LIMIT', '의견은 하루에 3번까지 보낼 수 있어요.');
    }
    final f = db.insert('feedback', {'user_id': userId, 'q1': body['q1'], 'q2': body['q2']});
    return {'id': f['id'], 'q1': f['q1'], 'q2': f['q2'], 'createdAt': f['created_at']};
  }

  // ================= 정적 내용(ReferenceController, ContentController) =================

  Map<String, dynamic> schools(String? country) {
    if (country == null || !const {'KR', 'US'}.contains(country)) {
      throw ApiProblem(400, 'VALIDATION_ERROR', '입력값을 확인하세요.', {'country': 'KR 또는 US로 지정하세요.'});
    }
    return {'items': [for (final s in cat.highSchools(country)) {'id': s.id, 'name': s.name, 'subtitle': s.subtitle, 'logoUrl': s.logoUrl}]};
  }

  List<dynamic> _contentList(String key) => (cat.content[key] as List).cast<Map<String, dynamic>>();

  Object content(String path) {
    if (path == '/api/game-guide') return _contentList('gameGuide');
    if (path == '/api/guides') return [for (final g in _contentList('guides')) Map<String, dynamic>.from(g)..remove('body')];
    if (path == '/api/notices') return [for (final n in _contentList('notices')) Map<String, dynamic>.from(n)..remove('body')];
    if (path == '/api/leagues') {
      return [
        for (final l in cat.leagues)
          {
            'id': l.id, 'name': l.name, 'division': l.division, 'country': l.country,
            'teams': [
              for (final t in (cat.teamsIn(l.id)..sort((a, b) => b.strength.compareTo(a.strength))))
                {'id': t.id, 'name': t.name, 'shortName': t.shortName, 'strength': t.strength, 'logoUrl': t.logoUrl},
            ],
          },
      ];
    }
    Map<String, dynamic> find(String key, bool Function(Map<String, dynamic>) test, String msg) =>
        _contentList(key).cast<Map<String, dynamic>>().where(test).firstOrNull ?? (throw ApiProblem(404, 'NOT_FOUND', msg));
    var m = RegExp(r'^/api/guides/([^/]+)$').firstMatch(path);
    if (m != null) return find('guides', (g) => g['slug'] == m!.group(1), '공략을 찾을 수 없습니다.');
    m = RegExp(r'^/api/notices/(\d+)$').firstMatch(path);
    if (m != null) return find('notices', (n) => (n['id'] as num).toInt() == int.parse(m!.group(1)!), '공지를 찾을 수 없습니다.');
    m = RegExp(r'^/api/pages/([^/]+)$').firstMatch(path);
    if (m != null) return find('pages', (p) => p['slug'] == m!.group(1), '페이지를 찾을 수 없습니다.');
    throw ApiProblem(404, 'NOT_FOUND', '요청한 경로를 찾을 수 없습니다.');
  }
}
