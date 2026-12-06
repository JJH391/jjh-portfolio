/// 전환점 사건 그림 매핑(docs/image-prompts.md 7장).
/// 찾는 순서: ① 사건별 `art/turning/{사건 key}.png` → ② 묶음별 `art/turning/group_{묶음}.png`
/// → ③ 종류별 `art/event_{kind}.png` → ④ 아이콘. 개별로 만들든 묶음으로 만들든 둘 다 쓸 수 있다.
const turningGroups = <String, String>{
  // skill: 기술 훈련
  'shooting_coach': 'skill', 'three_form': 'skill', 'post_up': 'skill', 'press_break': 'skill',
  'afterschool_lesson': 'skill', 'personal_trainer': 'skill',
  // athletic: 몸 만들기
  'sprint_coach': 'athletic', 'altitude_camp': 'athletic', 'boxing_cross': 'athletic', 'volleyball_jump': 'athletic',
  'pilates_offer': 'athletic', 'offseason_camp': 'athletic',
  // analysis: 영상·데이터·전술
  'video_step': 'analysis', 'analyst_session': 'analysis', 'data_app': 'analysis', 'new_tactic': 'analysis',
  // team: 팀 안의 역할
  'senior_practice': 'team', 'set_play_role': 'team', 'role_change_talk': 'team', 'team_rival': 'team',
  // recovery: 회복·컨디션
  'nutritionist': 'recovery', 'sleep_coach': 'recovery', 'weight_program': 'recovery', 'cryo_room': 'recovery',
  'recovery_routine': 'recovery', 'long_away_trip': 'recovery',
  // medical: 검진
  'checkup_result': 'medical',
  // mentor: 상담·멘토
  'mental_coach': 'mentor', 'rookie_mentor': 'mentor', 'legend_mentoring': 'mentor', 'senior_advice': 'mentor',
  // scouting: 스카우트
  'pro_scout_visit': 'scouting', 'youth_coach_eye': 'scouting', 'coach_watching': 'scouting',
  // trip: 캠프·투어·여행
  'age_group_camp': 'trip', 'overseas_camp': 'trip', 'preseason_tour': 'trip', 'finals_trip': 'trip',
  // fans: 팬·미디어·스폰서
  'sneaker_sponsor': 'fans', 'fan_signing': 'fans', 'documentary': 'fans', 'cheer_again': 'fans',
  'community_service': 'fans',
  // life: 학교·일상
  'friend_investment': 'life', 'school_festival': 'life', 'exam_week': 'life', 'sports_car': 'life',
  'teammate_birthday': 'life', 'jinx': 'life',
  // focus: 육성 방향
  'focus_change': 'focus',
};
