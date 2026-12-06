// 화면 표시용 형식. 금액은 서버에서 원 단위 정수로 온다(api-spec 4-3).

/// 1억 이상 "N억 M만 원", 1만 이상 "N만 원", 그 밖은 "N원".
String formatWon(num? value) {
  if (value == null) return '-';
  final v = value.round();
  if (v.abs() >= 100000000) {
    final eok = v ~/ 100000000;
    final man = (v % 100000000) ~/ 10000;
    return man == 0 ? '$eok억 원' : '$eok억 ${_comma(man)}만 원';
  }
  if (v.abs() >= 10000) return '${_comma(v ~/ 10000)}만 원';
  return '${_comma(v)}원';
}

String _comma(int v) {
  final s = v.abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// 받침에 맞는 조사. 예: withJosa('인천 스톰즈', '와', '과') → "인천 스톰즈와".
/// 한글로 끝나지 않으면(영문 팀 이름 등) 받침 없음으로 본다.
String withJosa(String word, String noBatchim, String batchim) {
  if (word.isEmpty) return word;
  final last = word.runes.last;
  final has = last >= 0xAC00 && last <= 0xD7A3 && (last - 0xAC00) % 28 != 0;
  return '$word${has ? batchim : noBatchim}';
}

/// 역할 코드 → 표시(서버 OfferGenerator의 라벨과 같게).
String roleLabel(String? role) => switch (role) {
      null => '-',
      'CORE' => '핵심 선수',
      'STARTER' => '주전',
      'ROTATION' => '로테이션',
      'BENCH' => '후보',
      _ => '육성',
    };

/// 증감 표시. null이면 빈 문자열(첫 시즌 전), 0이면 "변화 없음" 대신 호출하는 쪽에서 숨긴다.
String signed(int v) => v > 0 ? '+$v' : '$v';
