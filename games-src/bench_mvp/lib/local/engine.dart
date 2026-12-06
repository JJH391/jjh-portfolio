// 서버 없는 체험판: 서버 bench/engine·career 패키지의 순수 계산을 Dart로 옮긴 것.
// 규칙과 숫자는 원래 Java 코드와 같다. DB를 모른다.
import 'dart:math' as math;

import 'rng.dart';

// ---------- 금액 표시(Money) ----------

String won(int v) {
  if (v == 0) return '0원';
  if (v >= 1000000000000) return '${(v / 1e12).toStringAsFixed(1)}조 원';
  if (v >= 100000000) return '${(v / 1e8).toStringAsFixed(1)}억 원';
  if (v >= 10000) return '${commas(v ~/ 10000)}만 원';
  return '${commas(v)}원';
}

// ---------- GameRules ----------

class Style {
  final String id;
  final List<String> keywords;
  final List<double> emphasis;
  final Map<String, String> names;
  const Style(this.id, this.keywords, this.emphasis, this.names);
}

class GameRules {
  static const attrs = ['SPEED', 'SHOOTING', 'PASSING', 'DRIBBLING', 'DEFENSE', 'PHYSICAL'];
  static const attrKeys = ['speed', 'shooting', 'passing', 'dribbling', 'defense', 'physical'];
  static const attrColumns = ['attr_speed', 'attr_shooting', 'attr_passing', 'attr_dribbling', 'attr_defense', 'attr_physical', 'attr_sense'];
  static const positions = ['PG', 'SG', 'SF', 'PF', 'C'];
  static const _labels = {'SPEED': '스피드', 'SHOOTING': '슈팅', 'PASSING': '패스', 'DRIBBLING': '드리블', 'DEFENSE': '수비', 'PHYSICAL': '점프력'};
  static String attrLabel(String a) => _labels[a] ?? a;

  static const candidateSum = 240, candidateOvr = 45, candidateMin = 25, candidateMax = 66;

  static const ovrWeights = <String, List<double>>{
    'PG': [.15, .20, .30, .25, .05, .00, .05],
    'SG': [.15, .35, .10, .20, .10, .05, .05],
    'SF': [.15, .25, .05, .10, .20, .15, .10],
    'PF': [.05, .15, .10, .05, .20, .25, .20],
    'C': [.00, .10, .05, .05, .25, .30, .25],
  };

  static Map<String, String> _n(String pg, String sg, String sf, String pf, String c) => {'PG': pg, 'SG': sg, 'SF': sf, 'PF': pf, 'C': c};

  static final styles = <Style>[
    Style('balanced', ['핵심 능력치를 고르게 육성'], [0, 0, 0, 0, 0, 0, 0], _n('올라운드 가드', '올라운드 슈팅가드', '스윙맨', '올라운드 빅포워드', '올라운드 센터')),
    Style('speed', ['스피드', '드리블', '오프볼 움직임'], [1.1, 0, 0, .4, 0, 0, .4], _n('스피드 가드', '슬래셔', '트랜지션 윙', '런닝 빅', '롤맨 센터')),
    Style('power', ['점프력', '슈팅', '몸싸움'], [0, .4, 0, 0, .3, 1.2, 0], _n('터프 가드', '파워 슈팅가드', '파워 윙', '파워 포워드', '로포스트 센터')),
    Style('finisher', ['슈팅', '코트 센스'], [0, 1.25, 0, 0, 0, 0, .65], _n('스코어링 가드', '슈터', '스코어러 윙', '스트레치 포워드', '스트레치 센터')),
    Style('playmaker', ['패스', '코트 센스', '볼 핸들링'], [0, 0, 1.1, .4, 0, 0, .4], _n('퓨어 포인트가드', '콤보 가드', '포인트 포워드', '플레이메이킹 포워드', '플레이메이킹 센터')),
    Style('dribbler', ['드리블', '스피드', '패스'], [.4, 0, .3, 1.2, 0, 0, 0], _n('볼 핸들러', '아이솔레이션 스코어러', '크리에이터 윙', '모던 포워드', '모던 센터')),
    Style('defender', ['수비', '코트 센스', '점프력'], [0, 0, 0, 0, 1.1, .4, .4], _n('수비형 가드', '3&D 가드', '3&D 윙', '리바운더', '림 프로텍터')),
  ];

  static Style style(String id) => styles.firstWhere((s) => s.id == id);

  static int ovr(String position, List<double> a) {
    final w = ovrWeights[position]!;
    var sum = 0.0;
    for (var i = 0; i < 7; i++) sum += a[i] * w[i];
    return jround(sum + 1e-9);
  }
}

// ---------- 선수 만들기 후보(CandidateGenerator) ----------

class CandidateGenerator {
  static List<int> generate(String position, Style style, Rng random) {
    final w = GameRules.ovrWeights[position]!;
    for (var attempt = 0; attempt < 20000; attempt++) {
      final positionFactor = 3.0 + attempt * 0.002;
      final raw = List<double>.generate(6, (i) => 1.0 + style.emphasis[i] * 1.2 + w[i] * positionFactor + random.nextDouble() * 0.6);
      final a = spread(raw, random);
      if (a == null) continue;
      final visible = shiftTowardOvr(a, w, style.emphasis, random);
      final guess = (GameRules.candidateOvr - visible) / w[6];
      var best = -1;
      final probe = List<double>.filled(7, 0);
      for (var i = 0; i < 6; i++) probe[i] = a[i].toDouble();
      for (var sense = GameRules.candidateMin; sense <= GameRules.candidateMax; sense++) {
        probe[6] = sense.toDouble();
        if (GameRules.ovr(position, probe) != GameRules.candidateOvr) continue;
        if (best < 0 || (sense - guess).abs() < (best - guess).abs()) best = sense;
      }
      if (best >= 0) return [...a, best];
    }
    throw StateError('candidate generation failed');
  }

  static double shiftTowardOvr(List<int> a, List<double> w, List<double> emphasis, Rng random) {
    final jitter = List<double>.generate(a.length, (_) => random.nextDouble() * 0.12);
    final lo = GameRules.candidateOvr - 0.5 - GameRules.candidateMax * w[6];
    final hi = GameRules.candidateOvr + 0.5 - GameRules.candidateMin * w[6];
    var visible = 0.0;
    for (var i = 0; i < 6; i++) visible += w[i] * a[i];
    double fromKey(int i, bool up) => (up ? w[i] : -w[i]) + emphasis[i] - a[i] * 0.01;
    double toKey(int i, bool up) => (up ? w[i] : -w[i]) - a[i] * 0.01;
    for (var step = 0; step < 400 && (visible < lo || visible >= hi); step++) {
      final up = visible < lo;
      var from = -1, to = -1;
      for (var i = 0; i < 6; i++) {
        if (a[i] > GameRules.candidateMin && (from < 0 || fromKey(i, up) + jitter[i] < fromKey(from, up) + jitter[from])) from = i;
        if (a[i] < GameRules.candidateMax && (to < 0 || toKey(i, up) + jitter[i] > toKey(to, up) + jitter[to])) to = i;
      }
      if (from < 0 || to < 0 || from == to || (up ? w[to] <= w[from] : w[to] >= w[from])) break;
      a[from]--;
      a[to]++;
      visible += w[to] - w[from];
    }
    return visible;
  }

  static List<int>? spread(List<double> raw, Rng random) {
    final n = raw.length;
    final val = List<double>.filled(n, 0);
    final capped = List<bool>.filled(n, false);
    final pool = (GameRules.candidateSum - GameRules.candidateMin * n).toDouble();
    for (var round = 0; round < n; round++) {
      var share = 0.0, fixed = 0.0;
      for (var i = 0; i < n; i++) {
        if (capped[i]) {
          fixed += GameRules.candidateMax - GameRules.candidateMin;
        } else {
          share += raw[i];
        }
      }
      var changed = false;
      for (var i = 0; i < n; i++) {
        if (capped[i]) {
          val[i] = GameRules.candidateMax.toDouble();
          continue;
        }
        val[i] = GameRules.candidateMin + (pool - fixed) * raw[i] / share;
        if (val[i] > GameRules.candidateMax) {
          capped[i] = true;
          changed = true;
        }
      }
      if (!changed) break;
    }
    final out = List<int>.filled(n, 0);
    var total = 0;
    final order = <int>[];
    for (var i = 0; i < n; i++) {
      out[i] = val[i].floor();
      total += out[i];
      order.add(i);
    }
    random.shuffle(order);
    final frac = [for (final v in val) v - v.floorToDouble()];
    _stableSort(order, (x, y) => frac[y].compareTo(frac[x]));
    for (var k = 0; total < GameRules.candidateSum; k++, total++) {
      out[order[k % n]]++;
    }
    for (final v in out) {
      if (v < GameRules.candidateMin || v > GameRules.candidateMax) return null;
    }
    return out;
  }

  static List<Style> pickStyles(Rng random) {
    final pool = GameRules.styles.where((s) => s.id != 'balanced').toList();
    random.shuffle(pool);
    return pool.sublist(0, 3);
  }
}

/// 자바 List.sort처럼 같은 값의 순서를 유지하는 정렬.
void _stableSort<T>(List<T> list, int Function(T, T) cmp) {
  final indexed = [for (var i = 0; i < list.length; i++) MapEntry(i, list[i])];
  indexed.sort((a, b) {
    final c = cmp(a.value, b.value);
    return c != 0 ? c : a.key.compareTo(b.key);
  });
  for (var i = 0; i < list.length; i++) list[i] = indexed[i].value;
}

void stableSort<T>(List<T> list, int Function(T, T) cmp) => _stableSort(list, cmp);

// ---------- 숨은 값(HiddenProfile) ----------

class HiddenProfile {
  final int potential;
  final String hiddenCurve;
  final String? curveState;
  final double growthSpeed, durability;
  final String agingType;
  final bool generationalTalent;
  HiddenProfile(this.potential, this.hiddenCurve, this.curveState, this.growthSpeed, this.durability, this.agingType, this.generationalTalent);

  static int _between(Rng r, int lo, int hi) => lo + r.nextInt(hi - lo + 1);

  static HiddenProfile roll(Rng r) {
    final p = r.nextDouble() * 100;
    int potential;
    var generational = false;
    if (p < 18) {
      potential = _between(r, 70, 77);
    } else if (p < 60) {
      potential = _between(r, 78, 84);
    } else if (p < 92.4) {
      potential = _between(r, 85, 89);
    } else if (p < 96.4) {
      potential = _between(r, 90, 94);
    } else if (p < 99.4) {
      potential = _between(r, 95, 98);
    } else {
      potential = 99;
      generational = true;
    }
    final c = r.nextDouble() * 100;
    String curve;
    String? state;
    if (c < 20.2) {
      curve = 'EARLY';
    } else if (c < 66.4) {
      curve = 'NORMAL';
    } else if (c < 73.1) {
      curve = 'LATE';
    } else if (c < 76.4) {
      curve = 'LONG';
    } else if (c < 88.2) {
      curve = 'STEP';
      final a1 = _between(r, 17, 18), a2 = _between(r, 21, 23);
      state = '{"stepAges":[$a1,$a2,26]}';
    } else if (c < 94.9) {
      curve = 'BURST';
      state = '{"burstAge":${_between(r, 18, 24)}}';
    } else {
      curve = 'BLOOM';
      state = '{"bloomStartAge":${_between(r, 27, 31)}}';
    }
    final speed = generational ? 1.35 + 0.2 * r.nextDouble() : 0.75 + 0.5 * r.nextDouble();
    final durability = 0.65 + 0.9 * r.nextDouble();
    final g = r.nextDouble() * 100;
    final aging = g < 15 ? 'FAST' : g < 70 ? 'NORMAL' : g < 92 ? 'LATE' : 'IRON';
    return HiddenProfile(potential, curve, state, round3(speed), round3(durability), aging, generational);
  }
}

// ---------- 시즌 계산(SeasonEngine) ----------

class CompetitionTemplate {
  final String key, name, type;
  final int games, teams, playoffTeams, minGames, maxGames;
  final List<String> rounds;
  CompetitionTemplate(this.key, this.name, this.type, this.games, this.teams, this.playoffTeams, this.rounds, this.minGames, this.maxGames);
}

class SeasonInput {
  final int seed, seasonNo, age, gradeYear, teamStrength, potential, aclCount;
  final String stage, role, position, styleId, curve, agingType;
  final String? curveState;
  final List<int> opponentStrengths;
  final List<String> focus;
  final List<double> attrs;
  final double growthSpeed, durability, agingShield;
  final List<CompetitionTemplate> competitions;
  SeasonInput({
    required this.seed, required this.seasonNo, required this.age, required this.stage, required this.gradeYear,
    required this.teamStrength, required this.opponentStrengths, required this.role, required this.position,
    required this.styleId, required this.focus, required this.attrs, required this.potential, required this.curve,
    required this.curveState, required this.growthSpeed, required this.durability, required this.agingType,
    required this.aclCount, required this.competitions, this.agingShield = 0,
  });
}

class CompResult {
  final String key, name;
  final bool league;
  final int games, starts, minutes, points, rebounds, assists, steals, blocks;
  final double? avgRating;
  final String resultLabel;
  CompResult(this.key, this.name, this.league, this.games, this.starts, this.minutes, this.points, this.rebounds, this.assists,
      this.steals, this.blocks, this.avgRating, this.resultLabel);
}

class Injury {
  final String level, text;
  final int weeks, weeksLeft;
  Injury(this.level, this.weeks, this.weeksLeft, this.text);
}

class Outcome {
  final List<CompResult> competitions;
  final int games, starts, minutes, points, rebounds, assists, steals, blocks;
  final double? avgRating;
  final int? teamRank;
  final Injury? injury;
  final List<double> attrsStart, attrsEnd;
  final int ovrStart, ovrEnd;
  final double ovrDelta;
  Outcome(this.competitions, this.games, this.starts, this.minutes, this.points, this.rebounds, this.assists, this.steals,
      this.blocks, this.avgRating, this.teamRank, this.injury, this.attrsStart, this.attrsEnd, this.ovrStart, this.ovrEnd, this.ovrDelta);
}

class _Stat {
  int games = 0, starts = 0, minutes = 0;
  final v = List<int>.filled(5, 0);
  double ratingSum = 0;
  double avgRating() => games == 0 ? 0 : ratingSum / games;
}

class SeasonEngine {
  static const base36 = <String, List<double>>{
    'PG': [14, 4, 7, 1.5, 0.2],
    'SG': [16, 4, 3.5, 1.2, 0.3],
    'SF': [15, 6, 3, 1.2, 0.6],
    'PF': [14, 8, 2.5, 0.9, 1.0],
    'C': [13, 10, 2, 0.7, 1.6],
  };
  static const role = <String, List<double>>{
    'CORE': [.85, 1.0], 'STARTER': [.70, .9], 'ROTATION': [.45, .2], 'BENCH': [.20, 0], 'PROSPECT': [.08, 0],
  };
  static const ageShare = [.15, .17, .19, .20, .20, .19, .19, .18, .18, .17, .16, .08, .05, .03];

  static int level(String stage, int gradeYear, int teamStrength) {
    switch (stage) {
      case 'SCHOOL':
        return 42 + 2 * gradeYear;
      case 'UNIVERSITY':
        return 49 + 2 * gradeYear;
      case 'KBL':
        return 66 + (teamStrength - 3) * 2;
      case 'NBA':
        return 75 + (teamStrength - 3) * 3;
    }
    throw ArgumentError(stage);
  }

  static int gameMinutes(String stage) => stage == 'SCHOOL' ? 32 : stage == 'NBA' ? 48 : 40;
  static double gamesPerWeek(String stage) => stage == 'KBL' ? 1.5 : stage == 'NBA' ? 3.5 : 1.0;

  static Rng rng(int seed, String purpose, int seasonNo) => Rng.purpose(seed, purpose, seasonNo);

  static Outcome idle(String position, List<double> attrs) {
    final start = [...attrs];
    final ovr = GameRules.ovr(position, start);
    return Outcome(const [], 0, 0, 0, 0, 0, 0, 0, 0, null, null, null, start, [...attrs], ovr, ovr, 0);
  }

  static Outcome play(SeasonInput inp) {
    final start = [...inp.attrs];
    final ovr = GameRules.ovr(inp.position, start);
    final lvl = level(inp.stage, inp.gradeYear, inp.teamStrength);
    final gameLen = gameMinutes(inp.stage);

    final injury = rollInjury(inp, rng(inp.seed, 'injury', inp.seasonNo));
    var missLeft = injury == null ? 0 : jround(injury.weeks * gamesPerWeek(inp.stage));

    final games = rng(inp.seed, 'games', inp.seasonNo);
    final teams = rng(inp.seed, 'teams', inp.seasonNo);
    final teamBase = inp.stage == 'KBL' || inp.stage == 'NBA' ? 40.0 + inp.teamStrength * 4 : 50.0;

    final results = <CompResult>[];
    int? leagueRank;
    var impact = (ovr - lvl) * 0.3;
    var teamGames = 0;
    for (final c in inp.competitions) {
      final s = _Stat();
      String? label;
      if (c.type == 'LEAGUE') {
        for (var g = 0; g < c.games; g++) {
          missLeft = _playGame(inp, ovr, lvl, gameLen, games, s, missLeft);
        }
        teamGames += c.games;
        impact = s.games > 0 ? (s.avgRating() - 6.5) * 3 + (ovr - lvl) * 0.3 : impact;
        final rank = _leagueRank(inp, c, teamBase + impact, teams);
        leagueRank ??= rank;
        label = '$rank위';
      } else if (c.type == 'TOURNAMENT') {
        for (var r = 0; r < c.rounds.length; r++) {
          missLeft = _playGame(inp, ovr, lvl, gameLen, games, s, missLeft);
          teamGames++;
          final opp = 50 + teams.nextGaussian() * 6 + r * 1.5;
          if (!_win(teamBase + impact, opp, teams)) {
            label = r == c.rounds.length - 1 ? '준우승' : c.rounds[r];
            break;
          }
        }
        label ??= '우승';
      } else if (c.type == 'PLAYOFF') {
        final regular = inp.competitions[0];
        if (leagueRank == null || leagueRank > regular.playoffTeams) continue;
        for (var r = 0; r < c.rounds.length; r++) {
          final n = c.minGames + teams.nextInt(c.maxGames - c.minGames + 1);
          for (var g = 0; g < n; g++) {
            missLeft = _playGame(inp, ovr, lvl, gameLen, games, s, missLeft);
          }
          teamGames += n;
          final opp = teamBase + 2 + teams.nextGaussian() * 4 + r * 1.5;
          if (!_win(teamBase + impact, opp, teams)) {
            label = r == c.rounds.length - 1 ? '준우승' : c.rounds[r];
            break;
          }
        }
        label ??= '우승';
      } else {
        throw ArgumentError(c.type);
      }
      results.add(CompResult(c.key, c.name, c.type == 'LEAGUE', s.games, s.starts, s.minutes, s.v[0], s.v[1], s.v[2], s.v[3], s.v[4],
          s.games == 0 ? null : s.avgRating(), label));
    }

    final total = _Stat();
    for (final r in results) {
      total.games += r.games;
      total.starts += r.starts;
      total.minutes += r.minutes;
      total.v[0] += r.points;
      total.v[1] += r.rebounds;
      total.v[2] += r.assists;
      total.v[3] += r.steals;
      total.v[4] += r.blocks;
      if (r.avgRating != null) total.ratingSum += r.avgRating! * r.games;
    }
    final participation = teamGames == 0 ? 0.0 : total.minutes / (teamGames * gameLen);
    final end = grow(inp, start, ovr, lvl, participation, total.games == 0 ? null : total.avgRating(), rng(inp.seed, 'growth', inp.seasonNo));
    final ovrEnd = GameRules.ovr(inp.position, end);
    final delta = _weighted(inp.position, end) - _weighted(inp.position, start);
    return Outcome(results, total.games, total.starts, total.minutes, total.v[0], total.v[1], total.v[2], total.v[3], total.v[4],
        total.games == 0 ? null : round2(total.avgRating()), leagueRank, injury, start, end, ovr, ovrEnd, delta);
  }

  static int _playGame(SeasonInput inp, int ovr, int lvl, int gameLen, Rng r, _Stat s, int missLeft) {
    if (missLeft > 0) return missLeft - 1;
    final rl = role[inp.role]!;
    final minutes = gameLen * rl[0] * (1 + (r.nextDouble() * 0.3 - 0.15));
    final factor = minutes / 36.0 * math.exp((ovr - lvl) / 12.0);
    final base = base36[inp.position]!;
    final got = List<int>.filled(5, 0);
    final exp = List<double>.filled(5, 0);
    for (var i = 0; i < 5; i++) {
      exp[i] = base[i] * factor;
      got[i] = poisson(exp[i], r);
      s.v[i] += got[i];
    }
    final rating = 6.35 + 0.045 * (got[0] - exp[0]) + 0.06 * (got[1] - exp[1]) + 0.08 * (got[2] - exp[2]) +
        0.12 * (got[3] + got[4]) + 0.4 * (ovr - lvl) / 10.0;
    s.ratingSum += clampD(rating, 3.0, 10.0);
    s.games++;
    s.minutes += jround(minutes);
    if (r.nextDouble() < rl[1]) s.starts++;
    return 0;
  }

  static int poisson(double lambda, Rng r) {
    if (lambda <= 0) return 0;
    if (lambda > 30) return math.max(0, jround(lambda + math.sqrt(lambda) * r.nextGaussian()));
    final l = math.exp(-lambda);
    var p = 1.0;
    var k = 0;
    do {
      k++;
      p *= r.nextDouble();
    } while (p > l);
    return k - 1;
  }

  static int _leagueRank(SeasonInput inp, CompetitionTemplate c, double mine, Rng r) {
    var better = 0;
    final pro = inp.stage == 'KBL' || inp.stage == 'NBA';
    for (var t = 0; t < c.teams - 1; t++) {
      final other = pro && t < inp.opponentStrengths.length
          ? 40 + inp.opponentStrengths[t] * 4 + r.nextGaussian() * 4
          : 50 + r.nextGaussian() * 6;
      if (other > mine) better++;
    }
    return better + 1;
  }

  static bool _win(double mine, double opp, Rng r) => r.nextDouble() < clampD(0.5 + (mine - opp) / 40.0, 0.15, 0.85);

  static Injury? rollInjury(SeasonInput inp, Rng r) {
    final dur = clampD(inp.durability, 0.75, 1.25);
    final acl = 0.00036 * dur * (inp.age >= 30 ? 1.3 : 1.0);
    final seasonWeeks = _seasonGames(inp) / gamesPerWeek(inp.stage);
    if (r.nextDouble() < acl) return _injury('ACL', 44 + r.nextInt(9), seasonWeeks, '십자인대 파열로 긴 재활이 필요해요');
    final ageFactor = inp.age < 19 ? 0.85 : inp.age >= 34 ? 1.1 : 1.0;
    final p = 0.15 * ageFactor / dur;
    final roll = r.nextDouble();
    if (roll < p) {
      final stage = r.nextDouble();
      if (stage < 0.80) return _injury('MINOR', 1 + r.nextInt(3), seasonWeeks, '가벼운 부상으로 잠시 휴식');
      if (stage < 0.96) return _injury('MODERATE', 5 + r.nextInt(5), seasonWeeks, '회복이 필요한 부상');
      return _injury('SEVERE', 14 + r.nextInt(15), seasonWeeks, '긴 재활이 필요한 부상');
    }
    if (roll < p + 0.05) return _injury('ILLNESS', 1 + r.nextInt(2), seasonWeeks, '잠시 쉬어가는 컨디션');
    return null;
  }

  static Injury _injury(String level, int weeks, double seasonWeeks, String text) =>
      Injury(level, weeks, math.max(0, (weeks - seasonWeeks).ceil()), text);

  static int _seasonGames(SeasonInput inp) {
    var n = 0;
    for (final c in inp.competitions) {
      n += c.type == 'LEAGUE' ? c.games : c.type == 'TOURNAMENT' ? 3 : 0;
    }
    return math.max(n, 1);
  }

  static List<double> grow(SeasonInput inp, List<double> start, int ovr, int lvl, double participation, double? avgRating, Rng r) {
    final age = inp.age;
    final share = curveShare(inp.curve, inp.curveState, age, r);
    final perfIndex = avgRating == null ? 0.0 : clampD((avgRating - 5.5) / 3.0, 0, 1);
    final perf = clampD(0.5 + 0.5 * participation + 0.3 * (perfIndex - 0.5), 0.3, 1.2);
    final gap = (ovr - lvl).toDouble();
    final levelMult = gap > 3 ? math.max(0.4, 1 - 0.06 * ((gap - 3) / 3.0)) : 1.0;
    final growth = math.max(0, inp.potential - ovr) * share * inp.growthSpeed * perf * levelMult;
    final decline = agingDecline(inp, r);
    final end = [...start];
    final style = GameRules.style(inp.styleId);
    final w = GameRules.ovrWeights[inp.position]!;
    if (growth > 0) {
      final part = List<double>.generate(7, (i) {
        final focus = i < 6 && inp.focus.contains(GameRules.attrs[i]);
        return (1 + style.emphasis[i]) * (focus ? 2 : 1);
      });
      _apply(end, part, w, growth);
    }
    if (decline > 0) _apply(end, [2, 1, 1, 1, 1, 2, 1], w, -decline);
    return end;
  }

  static void _apply(List<double> a, List<double> part, List<double> w, double amount) {
    var denom = 0.0;
    for (var i = 0; i < 7; i++) denom += w[i] * part[i];
    if (denom <= 0) return;
    final k = amount / denom;
    for (var i = 0; i < 7; i++) {
      a[i] = jround(clampD(a[i] + part[i] * k, 1, 99) * 1000) / 1000.0;
    }
  }

  static double curveShare(String curve, String? state, int age, Rng r) {
    final base = age >= 16 && age <= 29 ? ageShare[age - 16] : 0.0;
    switch (curve) {
      case 'EARLY':
        return base * (age <= 20 ? 1.45 : age <= 23 ? 1.15 : age <= 26 ? 0.8 : 0.5);
      case 'LATE':
        switch (age) {
          case 27:
            return 0.22;
          case 28:
            return 0.18;
          case 29:
            return 0.13;
          case 30:
            return 0.08;
        }
        return base * (age <= 20 ? 0.6 : age <= 23 ? 0.85 : age <= 26 ? 1.3 : 1.0);
      case 'LONG':
        return age >= 27 && age <= 29 ? 0.12 : base * (age <= 20 ? 0.8 : age <= 26 ? 0.9 : 1.0);
      case 'STEP':
        return base * (_stateHas(state, 'stepAges', age) ? 2.5 : 0.7);
      case 'BURST':
        return _stateInt(state, 'burstAge') == age ? 0.55 : base * 0.8;
      case 'BLOOM':
        final s = _stateInt(state, 'bloomStartAge');
        if (age >= s && age <= s + 2) return 0.33 + r.nextDouble() * 0.12;
        return age >= 30 ? 0 : base * 0.55;
    }
    return base;
  }

  static double agingDecline(SeasonInput inp, Rng r) {
    var shift = switch (inp.agingType) { 'FAST' => -2, 'LATE' => 2, 'IRON' => 3, _ => 0 };
    var slope = switch (inp.agingType) { 'FAST' => 1.3, 'LATE' => 0.85, 'IRON' => 0.7, _ => 1.0 };
    final acl = math.min(2, inp.aclCount);
    shift -= acl;
    slope *= 1 + 0.15 * acl;
    if (inp.age < 30 + shift) return 0;
    var d = (0.7 + r.nextDouble() * 0.6) * slope;
    if (inp.age >= 31 && r.nextDouble() < 0.10) d *= 2;
    return d * (1 - clampD(inp.agingShield, 0, 0.6));
  }

  static bool _stateHas(String? state, String key, int age) {
    if (state == null) return false;
    final m = RegExp('"$key":\\[([^\\]]*)\\]').firstMatch(state);
    if (m == null) return false;
    return m.group(1)!.split(',').any((p) => int.parse(p.trim()) == age);
  }

  static int _stateInt(String? state, String key) {
    if (state == null) return -1;
    final m = RegExp('"$key":(\\d+)').firstMatch(state);
    return m == null ? -1 : int.parse(m.group(1)!);
  }

  static double _weighted(String position, List<double> a) {
    final w = GameRules.ovrWeights[position]!;
    var s = 0.0;
    for (var i = 0; i < 7; i++) s += a[i] * w[i];
    return s;
  }
}

/// 약손 숙련도(OffHand).
class OffHand {
  static double growth(int games, int age) {
    var g = 1.0 + math.min(math.max(games, 0), 40) * 0.05;
    if (age <= 22) {
      g *= 1.5;
    } else if (age >= 31) {
      g *= 0.5;
    }
    return jround(g * 100) / 100.0;
  }

  static double next(double current, int games, int age) => math.min(100, jround((current + growth(games, age)) * 100) / 100.0);
}

// ---------- 리그 순위표(Standings) ----------

class StandCandidate {
  final String id, name;
  final String? logoUrl;
  final int strength;
  StandCandidate(this.id, this.name, this.logoUrl, this.strength);
}

class Standings {
  static List<Map<String, dynamic>> build(int seed, int seasonNo, StandCandidate me, List<StandCandidate> pool, int teamCount, int games, int myRank) {
    final r = SeasonEngine.rng(seed, 'standings', seasonNo);
    final n = math.max(2, teamCount);
    final rank = math.max(1, math.min(myRank, n));
    final others = pool.where((c) => c.id != me.id).toList();
    for (var i = 1; others.length < n - 1; i++) {
      others.add(StandCandidate('virtual-$i', '가상 리그 팀 $i', null, 0));
    }
    final keyed = <List<double>>[];
    for (var i = 0; i < others.length; i++) {
      keyed.add([others[i].strength * 4 + r.nextGaussian() * 6, i.toDouble()]);
    }
    stableSort<List<double>>(keyed, (a, b) => b[0].compareTo(a[0]));
    final ordered = <StandCandidate>[for (var i = 0; i < n - 1; i++) others[keyed[i][1].toInt()]];
    ordered.insert(rank - 1, me);
    final wins = List<int>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final share = 0.82 - 0.64 * i / (n - 1) + r.nextGaussian() * 0.04;
      wins[i] = jround(clampD(share, 0, 1) * games);
    }
    for (var i = 1; i < n; i++) {
      wins[i] = math.min(wins[i], wins[i - 1]);
    }
    return [
      for (var i = 0; i < n; i++)
        {
          'rank': i + 1, 'teamId': ordered[i].id, 'teamName': ordered[i].name, 'logoUrl': ordered[i].logoUrl,
          'wins': wins[i], 'losses': games - wins[i], 'mine': identical(ordered[i], me),
        },
    ];
  }
}

// ---------- 수상(Awards) ----------

class Award {
  final String kind, key, name;
  final String? competitionKey, detail;
  final int fame;
  Award(this.kind, this.key, this.name, this.competitionKey, this.detail, this.fame);
}

class Awards {
  static String prefix(String stage) => switch (stage) { 'NBA' => 'NBA', 'KBL' => 'KBL', 'UNIVERSITY' => '대학리그', _ => '고교 리그' };

  static List<double> leaderLine(String stage) => switch (stage) {
        'NBA' => [28, 12, 10],
        'KBL' => [22, 11, 8],
        'UNIVERSITY' => [22, 11, 8],
        _ => [24, 12, 8],
      };

  static List<Award> of({required String stage, required bool rookie, required int games, required int starts, required int points,
      required int rebounds, required int assists, required double? avgRating, required int? teamRank, required List<CompResult> comps}) {
    final out = <Award>[];
    for (final c in comps) {
      if (c.games == 0) continue;
      if (c.resultLabel == '우승' || (c.league && c.resultLabel == '1위')) {
        out.add(Award('TROPHY', 'champion', '${c.name} 우승', c.key, c.resultLabel, 1));
      }
    }
    if (games == 0 || avgRating == null) return out;
    final p = prefix(stage);
    final rating = avgRating;
    final regular = starts >= games * 0.5;
    if (rating >= 7.5 && regular && teamRank != null && teamRank <= 3 && starts >= games * 0.7) {
      out.add(Award('AWARD', 'mvp', '$p MVP', null, '평점 ${_jd(rating)}', 5));
    }
    if (rating >= 7.1 && regular) {
      out.add(Award('AWARD', 'best5', stage == 'NBA' ? '올-NBA 퍼스트 팀' : '$p 베스트 5', null, null, 2));
    }
    final line = leaderLine(stage);
    final ppg = points / games, rpg = rebounds / games, apg = assists / games;
    if (ppg >= line[0]) out.add(Award('AWARD', 'scoring', '$p 득점왕', null, '경기당 ${ppg.toStringAsFixed(1)}득점', 2));
    if (rpg >= line[1]) out.add(Award('AWARD', 'rebound', '$p 리바운드왕', null, '경기당 ${rpg.toStringAsFixed(1)}리바운드', 2));
    if (apg >= line[2]) out.add(Award('AWARD', 'assist', '$p 어시스트왕', null, '경기당 ${apg.toStringAsFixed(1)}어시스트', 2));
    if (rookie && rating >= 6.8 && (stage == 'NBA' || stage == 'KBL')) {
      out.add(Award('AWARD', 'rookie', stage == 'NBA' ? 'NBA 신인왕' : 'KBL 신인상', null, null, 2));
    }
    return out;
  }

  static int fame(List<Award> a) => a.fold(0, (s, x) => s + x.fame);
}

/// 자바 Double.toString처럼(7.0 → "7.0", 7.25 → "7.25").
String _jd(double v) => v == v.roundToDouble() ? v.toStringAsFixed(1) : v.toString();
String jdouble(double v) => _jd(v);

// ---------- 진로 제안(OfferGenerator) ----------

class TeamInfo {
  final String id, league, name;
  final int strength;
  TeamInfo(this.id, this.league, this.name, this.strength);
}

class OfferContext {
  final String path, currentTeamId, currentTeamName, country;
  final int gradeYear, ovr, newAge;
  final double? avgRating;
  final int? contractYearsLeft;
  final bool firstPro;
  final List<TeamInfo> proTeams, universities;
  OfferContext(this.path, this.gradeYear, this.ovr, this.newAge, this.avgRating, this.currentTeamId, this.currentTeamName,
      this.contractYearsLeft, this.firstPro, this.country, this.proTeams, this.universities);
}

class OfferDraft {
  final String kind, teamId, title, subtitle;
  final String? role, placement;
  final int wage, fee;
  final int? years;
  OfferDraft(this.kind, this.teamId, this.title, this.subtitle, this.role, this.wage, this.years, this.fee, this.placement);
}

class OfferGenerator {
  static List<OfferDraft> make(OfferContext c, Rng r) {
    final out = <OfferDraft>[];
    switch (c.path) {
      case 'SCHOOL':
        if (c.gradeYear < 3) {
          out.add(_promotion(c, '고${c.gradeYear + 1} 진급', '${c.gradeYear + 1}학년의 고교 대회와 다음 시즌을 준비합니다.'));
        } else {
          final n = c.ovr >= 55 ? 2 + r.nextInt(2) : c.ovr >= 50 ? 1 + r.nextInt(2) : 0;
          out.addAll(_proOffers(c, n, false, r));
          out.addAll(_universityOffers(c, 1 + r.nextInt(2), r));
        }
      case 'UNIVERSITY':
        if (c.gradeYear < 4) {
          out.add(_promotion(c, '대학 ${c.gradeYear + 1}학년 진급', '${c.gradeYear + 1}학년의 대학 리그와 다음 시즌을 준비합니다.'));
          if (c.gradeYear == 2 && c.ovr >= 58) out.addAll(_proOffers(c, 1 + r.nextInt(2), false, r));
        } else {
          out.addAll(_proOffers(c, math.max(1, c.ovr >= 58 ? 2 + r.nextInt(2) : 1), true, r));
        }
      case 'PROFESSIONAL':
        if (c.contractYearsLeft != null && c.contractYearsLeft! > 0) break;
        if (c.avgRating != null && c.avgRating! >= 6.0) {
          final own = c.proTeams.where((t) => t.id == c.currentTeamId).firstOrNull;
          if (own != null) out.add(_proDraft(c, own, 'RENEWAL', r));
        }
        out.addAll(_proOffers(c, 1 + r.nextInt(3), false, r).where((d) => d.teamId != c.currentTeamId));
        if (out.isEmpty) {
          final league = leagueFor(c);
          final weakest = c.proTeams.where((t) => t.league == league).reduce((a, b) => b.strength < a.strength ? b : a);
          out.add(_proDraft(c, weakest, 'PRO', r, 'BENCH'));
        }
    }
    return out;
  }

  static OfferDraft _promotion(OfferContext c, String title, String subtitle) =>
      OfferDraft('PROMOTION', c.currentTeamId, title, subtitle, null, 0, null, 0, null);

  static List<OfferDraft> _universityOffers(OfferContext c, int n, Rng r) {
    final pool = [...c.universities];
    r.shuffle(pool);
    return [for (var i = 0; i < math.min(n, pool.length); i++) OfferDraft('UNIVERSITY', pool[i].id, pool[i].name, '대학 진학', null, 0, null, 0, null)];
  }

  static List<OfferDraft> _proOffers(OfferContext c, int n, bool guaranteeOne, Rng r) {
    if (n <= 0) return [];
    final home = leagueFor(c);
    final pool = c.proTeams.where((t) => t.league == home || (c.ovr >= 72 && t.league == 'NBA')).toList();
    r.shuffle(pool);
    final jitter = List<double>.generate(pool.length, (_) => r.nextDouble() * 4);
    final idx = [for (var i = 0; i < pool.length; i++) i];
    double key(int i) => (teamLevel(pool[i]) - (c.ovr - 2)).abs() + jitter[i];
    stableSort<int>(idx, (a, b) => key(a).compareTo(key(b)));
    final out = <OfferDraft>[for (var k = 0; k < math.min(n, idx.length); k++) _proDraft(c, pool[idx[k]], 'PRO', r)];
    if (out.isEmpty && guaranteeOne && pool.isNotEmpty) out.add(_proDraft(c, pool.first, 'PRO', r));
    return out;
  }

  static OfferDraft _proDraft(OfferContext c, TeamInfo t, String kind, Rng r, [String? forcedRole]) {
    final role = forcedRole ?? roleFor(c.ovr - teamLevel(t));
    final years = contractYears(c.firstPro, c.newAge, r);
    final w = wage(t, role, c.ovr);
    final placement = switch (role) { 'CORE' || 'STARTER' => '1군 주전 경쟁', 'PROSPECT' => '육성군', _ => '1군 출전 경쟁' };
    return OfferDraft(kind, t.id, t.name, '${roleLabel(role)} · 연봉 ${won(w)}', role, w, years, 0, placement);
  }

  static String leagueFor(OfferContext c) {
    if (c.path == 'PROFESSIONAL') {
      return c.proTeams.where((t) => t.id == c.currentTeamId).map((t) => t.league).firstOrNull ?? 'KBL';
    }
    return c.country == 'US' ? 'NBA' : 'KBL';
  }

  static int teamLevel(TeamInfo t) => SeasonEngine.level(t.league, 0, t.strength);

  static String roleFor(int diff) {
    if (diff >= 6) return 'CORE';
    if (diff >= 2) return 'STARTER';
    if (diff >= -3) return 'ROTATION';
    if (diff >= -8) return 'BENCH';
    return 'PROSPECT';
  }

  static int contractYears(bool firstPro, int age, Rng r) {
    if (firstPro) return 2 + r.nextInt(2);
    if (age <= 29) return 4 + r.nextInt(2);
    if (age <= 32) return 2 + r.nextInt(2);
    return 1 + r.nextInt(2);
  }

  static int wage(TeamInfo t, String role, int ovr) {
    final nba = t.league == 'NBA';
    final base = nba ? 14000000000.0 : 300000000.0;
    final baseOvr = nba ? 78 : 66;
    final min = nba ? 1900000000.0 : 30000000.0;
    final max = nba ? 70000000000.0 : 1000000000.0;
    final teamIndex = 0.8 + (t.strength - 1) * 0.1;
    final roleMult = switch (role) { 'CORE' => 1.0, 'STARTER' => 0.6, 'ROTATION' => 0.35, 'BENCH' => 0.18, _ => 0.08 };
    final w = clampD(base * teamIndex * roleMult * math.exp((ovr - baseOvr) / 11.0), min, max);
    return jround(w / 1000000) * 1000000;
  }

  static String roleLabel(String role) =>
      switch (role) { 'CORE' => '핵심 선수', 'STARTER' => '주전', 'ROTATION' => '로테이션', 'BENCH' => '후보', _ => '육성' };
}

// ---------- 프로 규칙(ProRules) ----------

class ProRules {
  static const sangmuMaxAge = 27, sangmuMinOvr = 55, forcedEnlistAge = 30, minApplyAge = 20, serviceMonths = 18, monthsPerSeason = 12;

  static String fameLabel(int fame) => fame >= 60 ? '슈퍼스타' : fame >= 30 ? '스타' : fame >= 10 ? '주목받는 선수' : '무명';

  static int requestedWage(int wage) {
    final v = math.max(30000000, jround(wage * 1.25));
    return ((v + 999999) ~/ 1000000) * 1000000;
  }

  static double raiseChance(double? lastRating, int fame, int age) {
    final r = lastRating ?? 6.0;
    final p = 0.25 + (r - 6.5) * 0.4 + math.min(fame, 50) / 200.0 - (age >= 30 ? 0.15 : 0);
    return clampD(p, 0.05, 0.8);
  }

  static bool raiseAccepted(int seed, int seasonNo, double chance) => SeasonEngine.rng(seed, 'raise', seasonNo).nextDouble() < chance;

  static String raiseText(bool accepted, int requested, int previous) => accepted
      ? '협상 성공: 연봉 ${won(previous)} → ${won(requested)}'
      : '협상 거절: 요청 연봉 ${won(requested)} · 이전 연봉 ${won(previous)} — 구단이 현재 역할의 연봉 예산 범위를 유지하기로 했습니다.';

  static String? sangmuRejection(int age, int ovr) {
    if (age > sangmuMaxAge) return '상무는 $sangmuMaxAge세까지 지원할 수 있어요.';
    if (ovr < sangmuMinOvr) return '상무 선발 기준(종합 능력치 $sangmuMinOvr)에 미치지 못했어요.';
    return null;
  }

  static int seasonsLeft(int months) {
    final left = serviceMonths - months;
    return left <= 0 ? 0 : (left + monthsPerSeason - 1) ~/ monthsPerSeason;
  }

  static String? militaryLabel(String? status, int months) {
    if (status == null) return null;
    return switch (status) {
      'PENDING' => '미필',
      'APPLIED' => '입대 신청',
      'ACTIVE' => '현역 복무 중 · ${seasonsLeft(months)}시즌 남음',
      'SANGMU' => '상무 복무 중 · ${seasonsLeft(months)}시즌 남음',
      'EXEMPT' => '면제',
      _ => '군필',
    };
  }
}

// ---------- 전환점(TurningPoints) ----------

class EventCondition {
  final int? minAge, maxAge, focusYears, maxSeen;
  final List<String>? paths, positions;
  final double? chance;
  EventCondition(this.minAge, this.maxAge, this.paths, this.positions, this.focusYears, this.maxSeen, this.chance);
}

class EventChoice {
  final String title;
  final String? hint, focus;
  final Map<String, int> effects;
  EventChoice(this.title, this.hint, this.effects, this.focus);
}

class FocusSet {
  final String name;
  final String? hint;
  final List<String> targets;
  FocusSet(this.name, this.targets, this.hint);
}

class GameEvent {
  final String key, kind, title, text;
  final EventCondition condition;
  final List<EventChoice> choices;
  final List<FocusSet> focusSets;
  GameEvent(this.key, this.kind, this.title, this.text, this.condition, this.choices, this.focusSets);
}

class ChoiceView {
  final int index;
  final String title;
  final String? hint;
  final Map<String, int> effects;
  final List<String>? focusTargets;
  ChoiceView(this.index, this.title, this.hint, this.effects, this.focusTargets);
}

class TurningPoints {
  static const focusKind = 'focus';

  static GameEvent? pick(List<GameEvent> pool, {required int seed, required int seasonNo, required int age, required String path,
      required String position, required int focusYears, required Map<String, int> seen}) {
    final r = SeasonEngine.rng(seed, 'event', seasonNo);
    bool fits(GameEvent e) {
      final c = e.condition;
      if (c.minAge != null && age < c.minAge!) return false;
      if (c.maxAge != null && age > c.maxAge!) return false;
      final p = path == 'ACADEMY' ? 'SCHOOL' : path;
      if (c.paths != null && !c.paths!.contains(p)) return false;
      return c.positions == null || c.positions!.contains(position);
    }

    for (final e in pool) {
      if (e.kind != focusKind || !fits(e)) continue;
      final c = e.condition;
      final seenCount = seen[e.key] ?? 0;
      final yearsOk = c.focusYears == null || focusYears >= c.focusYears!;
      final seenOk = c.maxSeen == null || seenCount < c.maxSeen!;
      final chance = c.chance ?? 1.0;
      if (yearsOk && seenOk && r.nextDouble() < chance) return e;
    }
    final fit = pool.where((e) => e.kind != focusKind && fits(e)).toList();
    if (fit.isEmpty) return null;
    final fresh = fit.where((e) => !seen.containsKey(e.key)).toList();
    final from = fresh.isEmpty ? fit : fresh;
    return from[r.nextInt(from.length)];
  }

  static bool _sameSet(List<String> a, List<String> b) => a.toSet().length == b.toSet().length && a.toSet().containsAll(b);

  static List<ChoiceView> choices(GameEvent e, List<String> currentFocus) {
    final out = <ChoiceView>[];
    final currentName = focusName(e, currentFocus);
    for (final c in e.choices) {
      out.add(ChoiceView(out.length, c.title.replaceAll('{focus}', currentName), c.hint, c.effects, null));
    }
    if (e.kind == focusKind) {
      for (final s in e.focusSets) {
        if (out.length >= 3) break;
        if (_sameSet(currentFocus, s.targets)) continue;
        out.add(ChoiceView(out.length, '${s.name} 세트로 바꾼다', s.hint, const {}, [...s.targets]));
      }
    }
    return out;
  }

  static String focusName(GameEvent e, List<String> currentFocus) {
    for (final s in e.focusSets) {
      if (_sameSet(currentFocus, s.targets)) return s.name;
    }
    return currentFocus.map(GameRules.attrLabel).join('·');
  }

  static String text(GameEvent e, List<String> currentFocus) => e.text.replaceAll('{focus}', focusName(e, currentFocus));

  static List<double> applyAttrs(List<double> attrs, Map<String, int> effects) {
    final out = [...attrs];
    for (var i = 0; i < 6; i++) {
      final d = effects[GameRules.attrKeys[i]];
      if (d != null) out[i] = clampD(out[i] + d, 0, 99);
    }
    return out;
  }

  static String effectText(String choiceTitle, Map<String, int> effects, List<String>? newFocus) {
    final parts = <String>[choiceTitle];
    for (var i = 0; i < 6; i++) {
      final d = effects[GameRules.attrKeys[i]];
      if (d != null && d != 0) parts.add('${GameRules.attrLabel(GameRules.attrs[i])} ${d > 0 ? '+' : ''}$d');
    }
    final morale = effects['morale'] ?? 0;
    if (morale > 0) parts.add('사기가 올랐어요');
    if (morale < 0) parts.add('사기가 떨어졌어요');
    if ((effects['fame'] ?? 0) > 0) parts.add('명성이 올랐어요');
    if (newFocus != null) parts.add('집중 육성: ${newFocus.map(GameRules.attrLabel).join(', ')}');
    final s = parts.join(' · ');
    return s.length <= 100 ? s : s.substring(0, 100);
  }
}

// ---------- 대표팀(NationalTeam) ----------

class Series {
  final String type, name;
  final int firstYear, every, minAge, maxAge, games, priority;
  final List<String> countries;
  final bool aMatch;
  Series(this.type, this.name, this.firstYear, this.every, this.countries, this.minAge, this.maxAge, this.games, this.aMatch, this.priority);
  bool get youth => type == 'U19';
}

class Edition {
  final String key, host, dates;
  final Series series;
  final int year;
  Edition(this.key, this.series, this.year, this.host, this.dates);
  String get name => '$year ${series.name}';
}

class NationalCall {
  final Edition edition;
  final String role;
  NationalCall(this.edition, this.role);
}

class NationalResult {
  final String key, name, resultLabel;
  final bool aMatch, medal, gold;
  final int games, starts, minutes, points, rebounds, assists, steals, blocks;
  final double avgRating;
  NationalResult(this.key, this.name, this.aMatch, this.games, this.starts, this.minutes, this.points, this.rebounds, this.assists,
      this.steals, this.blocks, this.avgRating, this.resultLabel, this.medal, this.gold);
}

class NationalTeam {
  static const fictionalCities = ['청운시', '새빛시', '하람시', '누리시', '다온시', '솔빛시', '가람시', '온새시'];

  static List<Edition> editions(List<Series> all, Map<String, dynamic> known, String country, int year) {
    final out = <Edition>[];
    for (final s in all) {
      if (!s.countries.contains(country)) continue;
      if (year < s.firstYear || (year - s.firstYear) % s.every != 0) continue;
      final key = '${s.type}-$year';
      final k = (known[key] as Map?) ?? const {};
      final host = k['host'] as String? ?? '가상 개최지 ${fictionalCities[floorMod(javaHash(key), fictionalCities.length)]}';
      final dates = k['dates'] as String? ?? _fictionalDates(s, year);
      out.add(Edition(key, s, year, host, dates));
    }
    stableSort<Edition>(out, (a, b) => a.series.priority.compareTo(b.series.priority));
    return out;
  }

  static String _fictionalDates(Series s, int year) {
    final when = switch (s.type) {
      'OLYMPICS' => '7월 말~8월 초',
      'WORLDCUP' => '8월 말~9월 중순',
      'ASIANGAMES' => '9월 말~10월 초',
      'U19' => '7월 초~중순',
      _ => '8월',
    };
    return '$year년 $when (가상 일정)';
  }

  static List<Edition> schedule(List<Series> all, Map<String, dynamic> known, String country, int fromYear, int years) =>
      [for (var y = fromYear; y < fromYear + years; y++) ...editions(all, known, country, y)];

  static NationalCall? call(List<Edition> thisYear, Map<String, dynamic> thresholds, int age, int ovr, int? lastGames, double? lastRating,
      bool nationalRetired, bool activeDuty) {
    if (nationalRetired || activeDuty) return null;
    if (lastGames == null || lastGames < 10 || lastRating == null || lastRating < 6.4) return null;
    for (final e in thisYear) {
      final s = e.series;
      if (age < s.minAge || age > s.maxAge) continue;
      final need = (thresholds[s.youth ? 'youth' : 'adult'] as num).toInt();
      if (ovr < need) continue;
      return NationalCall(e, ovr >= need + 8 ? '주전' : '로테이션');
    }
    return null;
  }

  static List<List<Object>> _table(String country, Series s) {
    if (country == 'US') return [['우승', .55], ['준우승', .2], ['3위', .15], ['8강', .1]];
    return switch (s.type) {
      'ASIANGAMES' || 'ASIACUP' => [['우승', .2], ['준우승', .2], ['3위', .25], ['8강', .35]],
      'U19' => [['4강', .05], ['8강', .25], ['16강', .4], ['조별리그 탈락', .3]],
      _ => [['4위', .1], ['8강', .3], ['조별리그 탈락', .6]],
    };
  }

  static NationalResult play(int seed, int seasonNo, String country, NationalCall call, String position, int ovr, int need) {
    final r = SeasonEngine.rng(seed, 'national', seasonNo);
    final s = call.edition.series;
    String? label;
    final roll = r.nextDouble();
    var acc = 0.0;
    final table = _table(country, s);
    for (final row in table) {
      acc += row[1] as double;
      if (roll < acc) {
        label = row[0] as String;
        break;
      }
    }
    label ??= table.last[0] as String;
    final starter = call.role == '주전';
    final games = s.games;
    final share = starter ? .6 : .35;
    final lift = 1 + (ovr - need) / 40.0;
    final base = SeasonEngine.base36[position]!;
    final minutes = jround(games * 40 * share);
    final per36 = minutes / 36.0;
    final pts = jround(base[0] * per36 * lift * (0.85 + r.nextDouble() * 0.3));
    final reb = jround(base[1] * per36 * lift * (0.85 + r.nextDouble() * 0.3));
    final ast = jround(base[2] * per36 * lift * (0.85 + r.nextDouble() * 0.3));
    final stl = jround(base[3] * per36 * (0.8 + r.nextDouble() * 0.4));
    final blk = jround(base[4] * per36 * (0.8 + r.nextDouble() * 0.4));
    var rating = clampD(6.3 + (ovr - need) / 30.0 + (r.nextDouble() - 0.5) * 0.6, 5.0, 9.5);
    rating = jround(rating * 100) / 100.0;
    final gold = label == '우승';
    final medal = gold || label == '준우승' || label == '3위';
    return NationalResult(call.edition.key, call.edition.name, s.aMatch, games, starter ? games : 0, minutes, pts, reb, ast, stl, blk,
        rating, label, medal, gold);
  }

  static bool exemption(String country, Series s, NationalResult r) {
    if (country != 'KR') return false;
    return (s.type == 'ASIANGAMES' && r.gold) || (s.type == 'OLYMPICS' && r.medal);
  }
}

// ---------- 닮은 선수(Lookalike) ----------

class Archetype {
  final String key, name, country, position, title, text;
  final List<double> attrs, perGame;
  Archetype(this.key, this.name, this.country, this.position, this.title, this.text, this.attrs, this.perGame);
}

class LookMatch {
  final Archetype archetype;
  final int percent;
  LookMatch(this.archetype, this.percent);
}

class Lookalike {
  static List<double> _vector(List<double> attrs, List<double> perGame) {
    var mean = 0.0;
    for (var i = 0; i < 6; i++) mean += attrs[i];
    mean /= 6;
    return [for (var i = 0; i < 6; i++) (attrs[i] - mean) / 10.0, for (var i = 0; i < 3; i++) perGame[i] / 10.0];
  }

  static double _cosine(List<double> a, List<double> b) {
    var dot = 0.0, na = 0.0, nb = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      na += a[i] * a[i];
      nb += b[i] * b[i];
    }
    return na == 0 || nb == 0 ? 0 : dot / math.sqrt(na * nb);
  }

  static int _percent(double cos, bool samePosition) => math.min(99, jround(50 + 49 * math.max(0, cos)) + (samePosition ? 5 : 0));

  static List<LookMatch> rank(List<Archetype> all, String position, List<double> attrs, List<double> perGame) {
    final me = _vector(attrs, perGame);
    final list = [for (final a in all) LookMatch(a, _percent(_cosine(me, _vector(a.attrs, a.perGame)), a.position == position))];
    list.sort((x, y) {
      final c = y.percent.compareTo(x.percent);
      return c != 0 ? c : x.archetype.key.compareTo(y.archetype.key);
    });
    return list;
  }
}

// ---------- 대결(BattleEngine) ----------

class Side {
  final String nickname, position;
  final int ovr;
  final List<double> attrs;
  Side(this.nickname, this.position, this.ovr, this.attrs);
}

class _BTeam {
  final Side side;
  final double off, def, reb, threeRate;
  int pts = 0, rebs = 0, asts = 0, stls = 0, blks = 0, threes = 0, lateBlocks = 0, score = 0;
  _BTeam(this.side)
      : off = BattleEngine._team(BattleEngine._offense(side.attrs)),
        def = BattleEngine._team(BattleEngine._defense(side.attrs)),
        reb = BattleEngine._team(BattleEngine._rebound(side.attrs)),
        threeRate = clampD(0.30 + (side.attrs[1] - 50) / 300.0, 0.20, 0.45);
  double a(int i) => side.attrs[i];
  Map<String, int> line() => {'points': pts, 'rebounds': rebs, 'assists': asts, 'steals': stls, 'blocks': blks};
}

class _Flow {
  int runTeam = -1, run = 0, bestRun = 0, bestRunTeam = -1, bestRunPeriod = 0;
  void scored(int teamIdx, int points, int period) {
    if (teamIdx == runTeam) {
      run += points;
    } else {
      runTeam = teamIdx;
      run = points;
    }
    if (run > bestRun) {
      bestRun = run;
      bestRunTeam = teamIdx;
      bestRunPeriod = period;
    }
  }
}

class BattleResult {
  final List<List<int>> quarters;
  final int overtimes, myScore, oppScore;
  final bool win;
  final Map<String, int> me, opp;
  final List<String> highlights;
  BattleResult(this.quarters, this.overtimes, this.myScore, this.oppScore, this.win, this.me, this.opp, this.highlights);
}

class BattleEngine {
  static const rulesVersion = 1;
  static const _aceWeight = 0.4, _possessions = 22, _otPossessions = 10, _maxOt = 3;
  static const _shotShare = {'PG': .25, 'SG': .30, 'SF': .30, 'PF': .27, 'C': .25};
  static const _rebShare = {'PG': .10, 'SG': .12, 'SF': .18, 'PF': .25, 'C': .30};
  static const _blockMult = {'PG': .5, 'SG': .5, 'SF': 1.0, 'PF': 1.5, 'C': 2.0};

  static double _offense(List<double> a) => .35 * a[1] + .20 * a[3] + .15 * a[2] + .15 * a[0] + .15 * a[6];
  static double _defense(List<double> a) => .50 * a[4] + .25 * a[5] + .25 * a[6];
  static double _rebound(List<double> a) => .60 * a[5] + .40 * a[6];
  static double _team(double ace) => 50 * (1 - _aceWeight) + ace * _aceWeight;

  static int expectedWinPercent(Side me, Side opp) {
    final d = _team(_offense(me.attrs)) + _team(_defense(me.attrs)) + _team(_rebound(me.attrs)) -
        _team(_offense(opp.attrs)) - _team(_defense(opp.attrs)) - _team(_rebound(opp.attrs));
    final p = 1 / (1 + math.exp(-d / 12));
    return jround(p * 20) * 5;
  }

  static int seed(int careerId, int entryId, int epochDay) => hash32('battle|$careerId|$entryId|$epochDay');

  static int _possession(_BTeam att, _BTeam def, Rng r, bool late) {
    final turnover = clampD(0.12 + (def.def - att.off) / 400, 0.06, 0.20);
    if (r.nextDouble() < turnover) {
      if (r.nextDouble() < 0.35 * def.a(4) / 99) def.stls++;
      return 0;
    }
    final make = clampD(0.47 + (att.off - def.def) / 200, 0.32, 0.62);
    for (var attempt = 0; attempt < 2; attempt++) {
      final ace = r.nextDouble() < _shotShare[att.side.position]!;
      final rate = ace ? att.threeRate : 0.30;
      final three = r.nextDouble() < rate;
      if (r.nextDouble() < (three ? make * 0.75 : make)) {
        final p = three ? 3 : 2;
        if (ace) {
          att.pts += p;
          if (three) att.threes++;
        } else {
          final assist = att.a(2) / 250 * (att.side.position == 'PG' ? 1.5 : 1.0);
          if (r.nextDouble() < assist) att.asts++;
        }
        return p;
      }
      if (!three && r.nextDouble() < 0.08 * def.a(5) / 99 * _blockMult[def.side.position]!) {
        def.blks++;
        if (late) def.lateBlocks++;
      }
      final offReb = clampD(0.25 + (att.reb - def.reb) / 200, 0.12, 0.38);
      if (r.nextDouble() < offReb) {
        if (r.nextDouble() < _rebShare[att.side.position]! * (0.8 + att.a(5) / 250)) att.rebs++;
        continue;
      }
      if (r.nextDouble() < _rebShare[def.side.position]! * (0.8 + def.a(5) / 250)) def.rebs++;
      return 0;
    }
    return 0;
  }

  static void _period(_BTeam me, _BTeam opp, Rng r, int possessions, int period, bool late, _Flow flow, List<List<int>> out) {
    var my = 0, op = 0;
    for (var i = 0; i < possessions; i++) {
      var p = _possession(me, opp, r, late);
      if (p > 0) {
        my += p;
        flow.scored(0, p, period);
      }
      p = _possession(opp, me, r, late);
      if (p > 0) {
        op += p;
        flow.scored(1, p, period);
      }
    }
    me.score += my;
    opp.score += op;
    out.add([my, op]);
  }

  static BattleResult play(Side mySide, Side oppSide, int seed) {
    final r = SeasonEngine.rng(seed, 'battle', rulesVersion);
    final me = _BTeam(mySide), opp = _BTeam(oppSide);
    final flow = _Flow();
    final quarters = <List<int>>[];
    for (var q = 1; q <= 4; q++) {
      _period(me, opp, r, _possessions, q, q == 4, flow, quarters);
    }
    var ot = 0;
    while (me.score == opp.score && ot < _maxOt) {
      ot++;
      _period(me, opp, r, _otPossessions, 4 + ot, true, flow, quarters);
    }
    if (me.score == opp.score) {
      final mine = me.a(6) != opp.a(6) ? me.a(6) > opp.a(6) : me.off >= opp.off;
      final t = mine ? me : opp;
      t.score++;
      t.pts++;
      final last = quarters.removeLast();
      quarters.add(mine ? [last[0] + 1, last[1]] : [last[0], last[1] + 1]);
    }
    final win = me.score > opp.score;
    return BattleResult(quarters, ot, me.score, opp.score, win, me.line(), opp.line(), _highlights(me, opp, quarters, ot, flow, win, r));
  }

  static String _periodName(int p) => p <= 4 ? '$p쿼터' : (p == 5 ? '연장' : '연장 ${p - 4}차');

  static List<String> _highlights(_BTeam me, _BTeam opp, List<List<int>> qs, int ot, _Flow flow, bool win, Rng r) {
    final out = <String>[];
    final myTeam = '${me.side.nickname} 팀', oppTeam = '${opp.side.nickname} 팀';
    final q1 = qs.first;
    out.add(q1[0] == q1[1]
        ? '1쿼터는 ${q1[0]}:${q1[1]}로 팽팽하게 시작했어요.'
        : '1쿼터는 ${q1[0] > q1[1] ? myTeam : oppTeam}이 ${math.max(q1[0], q1[1])}:${math.min(q1[0], q1[1])}로 앞섰어요.');
    if (flow.bestRun >= 6) {
      out.add('${_periodName(flow.bestRunPeriod)}, ${flow.bestRunTeam == 0 ? myTeam : oppTeam}이 연속 ${flow.bestRun}점을 몰아쳤어요.');
    }
    for (final t in [me, opp]) {
      final name = '${t.side.nickname} 선수';
      final picks = <String>[];
      if (t.pts >= 20) picks.add('$name가 ${t.pts}점을 올렸어요.');
      if (t.threes >= 3) picks.add('$name가 3점슛 ${t.threes}개를 꽂았어요.');
      if (t.rebs >= 8) picks.add('$name가 리바운드 ${t.rebs}개로 골밑을 지켰어요.');
      if (t.lateBlocks > 0) picks.add('승부처에서 $name의 블록슛이 나왔어요.');
      if (t.asts >= 6) picks.add('$name가 어시스트 ${t.asts}개로 동료를 살렸어요.');
      if (picks.isNotEmpty) out.add(picks[r.nextInt(picks.length)]);
    }
    final margin = (me.score - opp.score).abs();
    if (ot > 0) {
      out.add('승부는 연장${ot > 1 ? ' $ot차' : ''}까지 이어졌어요.');
    } else if (margin <= 5) {
      out.add('마지막 쿼터까지 승부를 알 수 없었어요.');
    } else if (margin >= 20) {
      out.add('${win ? myTeam : oppTeam}이 일찍 승부를 갈랐어요.');
    }
    out.add('최종 점수 ${me.score}:${opp.score}, ${win ? myTeam : oppTeam} 승리.');
    return out;
  }
}
