import 'dart:math';

/// "랜덤" 버튼용 이름(SPEC_UI 4-1 C2: 국적에 맞는 이름). 실존 선수와 무관한 흔한 성·이름 조합.
const _krFamily = ['김', '이', '박', '최', '정', '강', '조', '윤', '장', '임', '한', '오', '서', '신', '권'];
const _krGiven = ['준우', '도윤', '서준', '하준', '지호', '은우', '시우', '유준', '민준', '지훈', '현우', '건우', '우진', '선우', '예준', '승현'];
const _usFirst = ['James', 'Michael', 'Tyler', 'Jordan', 'Marcus', 'Ethan', 'Caleb', 'Noah', 'Isaiah', 'Ryan', 'Darius', 'Owen'];
const _usLast = ['Smith', 'Johnson', 'Brown', 'Miller', 'Davis', 'Wilson', 'Moore', 'Taylor', 'Anderson', 'Carter', 'Walker', 'Hayes'];

String randomName(String nationality, Random r) {
  if (nationality == 'US') return '${_usFirst[r.nextInt(_usFirst.length)]} ${_usLast[r.nextInt(_usLast.length)]}';
  return '${_krFamily[r.nextInt(_krFamily.length)]}${_krGiven[r.nextInt(_krGiven.length)]}';
}
