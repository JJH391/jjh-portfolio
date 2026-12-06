// 사이트 곳곳(튜너 · 터미널)에서 함께 쓰는 정지훈 정보 — 내용 문서에 있는 사실만
// 이메일은 페이지 원본에 통째로 적지 않고 실행할 때 조립 (스팸 수집기 대비)
const rev = t => [...t].reverse().join('');
export const EMAIL = rev('gnoej.600190noohij') + String.fromCharCode(64) + rev('moc.liamg');
export const LINKS = {
  instagram: { label: '@jjh_391', href: 'https://www.instagram.com/jjh_391/' },
  github: { label: 'JJH391', href: 'https://github.com/JJH391' },
  email: { label: EMAIL, href: 'mailto:' + EMAIL },
};

export const PROFILE = {
  name: '정지훈 (JJH)',
  school: '서울디지텍고등학교 2학년',
  dream: '풀스택 개발자',
  tagline: '불편함을 보면 만들어서 해결하고, 아이디어를 직접 구현하며, 밝게 소통하고 성실하게 성장하는 개발자',
  intro: [
    '새로운 아이디어를 떠올리고 직접 만들어 보는 것을 좋아합니다.',
    '화목하고 말이 많으며, 예의 바르고 성실하다는 말을 자주 듣습니다.',
    'AI에 관심이 많고, 취업을 목표로 Java 공부와 자격증, 포트폴리오를 준비하고 있습니다.',
  ],
};

export const PROJECTS = [
  { id: 'mouse', name: 'Pockipad (핸드폰 마우스 앱)', why: '맥북에서 USB 동글을 계속 꼈다 빼는 불편함 때문에 제작', what: '아이폰을 맥의 터치패드처럼 쓰는 앱 (Swift + Python)' },
  { id: 'voxel', name: 'Pixel Isle (픽셀 3D 게임)', badge: '개발 중', why: '유튜브에서 본, 픽셀을 겹쳐 입체로 보이게 하는 방식에 흥미를 느껴 시작', what: '멀티플레이, 펫, 탈것, 몬스터 포획 기능 추가', fix: '맵이 작고 재미가 부족했던 점을 콘텐츠를 더해 보완' },
  { id: 'cards', name: '포켓몬 카드 게임 시뮬레이터', what: '카드 팩 개봉, 카드 사고팔기, 카드 배틀, 원더픽' },
  { id: 'dex', name: 'AI 포켓몬 도감', badge: 'Spring 수업', what: 'Java · Spring Boot · MySQL 웹 서비스. 1025종 검색, 익명 댓글, AI 질문(RAG)' },
  { id: 'bench', name: '벤치에서 NBA MVP까지', badge: '숙련기술진흥원', what: 'Flutter 앱 + Spring Boot 서버 농구 커리어 게임' },
];
export const ROLE = ['아이디어 기획', '수정할 점 찾기', '피드백'];

export const AWARDS = [
  ['대상(1위), 서울시장상', '전국 단위 AI 활용 우수사례 공모전 — 출품작 FORTRESS (방과 후 탈출)'],
  ['본선 진출 (개발 중)', '하나 ‘원픽’컵 AI 게임창작대회'],
  ['참가', '교내 해커톤(1·2학년), 창의 아이디어 경진대회 등'],
];

export const CERTS = [
  [true, 'ITQ', '취득 (1학년)'],
  [true, '프로그래밍기능사 필기', '합격'],
  [false, '프로그래밍기능사 실기', '3학년 올라가는 겨울방학 취득 목표'],
];

export const LIKES = ['친구들과 농구', '혼자 누워서 노래 듣기', '친구들과 디스코드 하며 게임', '친구들과 만나서 수다 떨기', '몸을 움직이는 활동'];

export const FUTURE = [
  '프론트엔드와 백엔드를 아우르는 풀스택 개발자가 되고 싶습니다.',
  '회사에서는 열심히 일해 경제적으로 부족함 없이 살고,',
  '여가에는 친구들과 이야기하고 농구하는 삶을 꿈꿉니다.',
];

// 할 수 있는 것 — 각각 페이지 안의 실제 작품 · 기록으로 이어짐 (터미널 skills)
export const SKILLS = [
  ['A', '불편함을 앱으로 해결 (Swift · Python · Flutter)', 'Pockipad, 벤치에서 NBA MVP까지 · LOG_01'],
  ['B', '움직이는 웹 게임 · 화면 (HTML · CSS · JavaScript)', 'Pixel Isle, 포켓몬 카드 게임 · LOG_02'],
  ['C', '서버와 데이터베이스 (Java · Spring Boot · MySQL)', 'AI 포켓몬 도감, 농구 게임 서버'],
  ['D', 'AI를 제대로 쓰기 (바이브 코딩 · RAG)', '전국 공모전 대상(1위) · LOG_03'],
  ['E', '직접 써 보고 끝까지 고치기 (플레이 테스트 · 피드백)', 'LOG_02, LOG_04 — 서버 없이 돌아가게 옮김'],
];
