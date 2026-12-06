// 선수 만들기 입력값(SPEC C1~C5, api-spec 4-1·4-2). 단계가 넘어갈 때 임시 저장한다(SPEC_UI 2-5).

const positions = {
  'PG': '포인트가드',
  'SG': '슈팅가드',
  'SF': '스몰포워드',
  'PF': '파워포워드',
  'C': '센터',
};

/// 국적·시작 국가(SPEC_UI 4-1 C2: 한국, 미국).
const countries = {'KR': ('🇰🇷', '대한민국'), 'US': ('🇺🇸', '미국')};

String countryLabel(String code) {
  final c = countries[code];
  return c == null ? code : '${c.$1} ${c.$2}';
}

/// 능력치 6개. 후보 응답은 소문자 키, trainingTargets는 대문자(api-spec 4-1, 4-2).
const attributes = ['speed', 'shooting', 'passing', 'dribbling', 'defense', 'physical'];
const attributeLabels = {
  'speed': '스피드',
  'shooting': '슈팅',
  'passing': '패스',
  'dribbling': '드리블',
  'defense': '수비',
  'physical': '점프력',
};

/// 점프력 설명(2026-11-12 발표 피드백: "피지컬" → "점프력", 내부 이름 physical은 그대로).
const attributeHint = '점프력: 리바운드·블록·골밑 마무리에 영향을 줘요. 센터와 파워포워드의 종합 능력치에 크게 들어가요.';

const handLabels ={'RIGHT': '오른손', 'LEFT': '왼손'};

/// 아바타 개수(SPEC 부록 D C1: 25개).
const avatarCount = 25;

class School {
  final String id;
  final String name;
  final String subtitle;
  final String? logoUrl;
  const School(this.id, this.name, this.subtitle, this.logoUrl);

  factory School.fromJson(Map<String, dynamic> j) =>
      School(j['id'] as String, j['name'] as String, (j['subtitle'] ?? '') as String, j['logoUrl'] as String?);
}

class Candidate {
  final int id;
  final String styleId;
  final String styleName;
  final List<String> keywords;
  final Map<String, int> attributes;
  final List<String> topAttributes;
  final int ovr;
  const Candidate(this.id, this.styleId, this.styleName, this.keywords, this.attributes, this.topAttributes, this.ovr);

  int get total => attributes.values.fold(0, (a, b) => a + b);

  factory Candidate.fromJson(Map<String, dynamic> j) => Candidate(
        (j['id'] as num).toInt(),
        j['styleId'] as String,
        j['styleName'] as String,
        (j['keywords'] as List).cast<String>(),
        (j['attributes'] as Map).map((k, v) => MapEntry(k as String, (v as num).toInt())),
        (j['topAttributes'] as List).cast<String>(),
        (j['ovr'] as num).toInt(),
      );
}

class CandidateBatch {
  final int batchNo;
  final String position;
  final DateTime expiresAt;
  final List<Candidate> candidates;
  const CandidateBatch(this.batchNo, this.position, this.expiresAt, this.candidates);

  bool get expired => DateTime.now().isAfter(expiresAt);

  factory CandidateBatch.fromJson(Map<String, dynamic> j) => CandidateBatch(
        (j['batchNo'] as num).toInt(),
        j['position'] as String,
        DateTime.parse(j['expiresAt'] as String),
        (j['candidates'] as List).map((e) => Candidate.fromJson(e as Map<String, dynamic>)).toList(),
      );
}

class CreationDraft {
  static const storageKey = 'createDraft';
  static const lastSetupKey = 'setupLast';

  String nickname = '';
  int? jerseyNumber = 9;
  String position = 'PG';
  String hand = 'RIGHT';
  String nationality = 'KR';
  String startCountry = 'KR';
  String? schoolId;
  String? schoolName;
  int? candidateId;
  String? styleName;
  List<String> trainingTargets = []; // 소문자 키, 고른 순서
  int avatarId = 1;

  String get trimmedName => nickname.trim();
  int get jerseyOrDefault => jerseyNumber ?? 9;

  Map<String, dynamic> toJson() => {
        'nickname': nickname,
        'jerseyNumber': jerseyNumber,
        'position': position,
        'hand': hand,
        'nationality': nationality,
        'startCountry': startCountry,
        'schoolId': schoolId,
        'schoolName': schoolName,
        'candidateId': candidateId,
        'styleName': styleName,
        'trainingTargets': trainingTargets,
        'avatarId': avatarId,
      };

  /// 저장된 값이 형식에 맞지 않으면 그 항목만 기본값으로 둔다.
  static CreationDraft fromJson(Map<String, dynamic> j) {
    final d = CreationDraft();
    T? pick<T>(String k) => j[k] is T ? j[k] as T : null;
    d.nickname = pick<String>('nickname') ?? '';
    d.jerseyNumber = j.containsKey('jerseyNumber') ? pick<int>('jerseyNumber') : 9;
    final p = pick<String>('position');
    if (positions.containsKey(p)) d.position = p!;
    final h = pick<String>('hand');
    if (handLabels.containsKey(h)) d.hand = h!;
    final n = pick<String>('nationality');
    if (countries.containsKey(n)) d.nationality = n!;
    final s = pick<String>('startCountry');
    if (countries.containsKey(s)) d.startCountry = s!;
    d.schoolId = pick<String>('schoolId');
    d.schoolName = pick<String>('schoolName');
    d.candidateId = pick<int>('candidateId');
    d.styleName = pick<String>('styleName');
    d.trainingTargets = (j['trainingTargets'] is List)
        ? (j['trainingTargets'] as List).whereType<String>().where(attributes.contains).take(2).toList()
        : [];
    final a = pick<int>('avatarId');
    if (a != null && a >= 1 && a <= avatarCount) d.avatarId = a;
    return d;
  }

  /// 지난 설정 불러오기(SPEC C2): 이름, 번호, 포지션, 손, 국적, 시작 국가, 학교를 복원.
  Map<String, dynamic> toLastSetup() => {
        'nickname': nickname,
        'jerseyNumber': jerseyNumber,
        'position': position,
        'hand': hand,
        'nationality': nationality,
        'startCountry': startCountry,
        'schoolId': schoolId,
        'schoolName': schoolName,
        'styleName': styleName,
        'avatarId': avatarId,
      };

  void applyLastSetup(Map<String, dynamic> j) {
    final last = CreationDraft.fromJson(j);
    nickname = last.nickname;
    jerseyNumber = last.jerseyNumber;
    position = last.position;
    hand = last.hand;
    nationality = last.nationality;
    startCountry = last.startCountry;
    schoolId = last.schoolId;
    schoolName = last.schoolName;
    if (j['avatarId'] is int) avatarId = last.avatarId; // 예전 저장에는 아바타가 없을 수 있다
  }

  /// POST /api/career 본문(api-spec 4-2). 이름은 앞뒤 공백 제거.
  Map<String, dynamic> toCreateBody() => {
        'candidateId': candidateId,
        'nickname': trimmedName,
        'jerseyNumber': jerseyOrDefault,
        'avatarId': avatarId,
        'hand': hand,
        'nationality': nationality,
        'startCountry': startCountry,
        'schoolId': schoolId,
        'trainingTargets': trainingTargets.map((e) => e.toUpperCase()).toList(),
      };
}
