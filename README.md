# JJH.EXE — 정지훈 포트폴리오 (Vite 버전)

`../portfolio.html`(단일 HTML)을 여러 파일 + 라이브러리 구조로 옮기고 기능을 더한 버전입니다.

## 실행
```bash
npm install      # 처음 한 번
npm run dev      # 개발 서버 http://localhost:5173
npm run build    # dist/ 에 배포용 파일 생성 (포트폴리오 · /resume/ 이력서 페이지 · 404 GAME OVER)
npm run preview  # 빌드 결과 미리 보기
npm run build:file  # 서버 없이 더블클릭으로 여는 한 파일 → ../01_완성본/index.html
```

## 배포 (GitHub Pages — 공개 저장소면 무료, 기간 제한 없음)
```bash
npm run deploy   # 실제 주소에 맞춰 빌드 → dist/ 를 gh-pages 브랜치로 올림
```
주소는 `https://jjh391.github.io/jjh-portfolio/` 이고, 공유 미리보기(OG) 주소도 여기에 맞춰 자동으로 채워집니다.
소스를 고친 뒤에는 `git push`(소스 저장)와 `npm run deploy`(사이트 반영)를 하면 됩니다.

## 사용한 기술
| 라이브러리 | 쓰인 곳 |
|---|---|
| Vite | 개발 서버, 번들링, 단일 파일 빌드 |
| GSAP ScrollTrigger | 선언문 고정 + 단어 켜짐, 프로젝트 가로 스크롤 고정, 로드맵 선, 등장 연출, 네비 활성화 |
| GSAP SplitText / ScrambleText | 히어로 글자 등장, 섹션 라벨 · 메뉴 글자 섞기 |
| Lenis | 부드러운 스크롤 (ScrollTrigger와 연결) |
| iframe | PLAY 섹션에서 실제 게임(Pixel Isle · 포켓몬 카드 게임)을 누를 때만 불러와 실행 |
| canvas-confetti | SR 카드 · 배틀 승리 · 이메일 복사 때 픽셀 색종이 |
| Web Audio API | 8비트 효과음 (기본 꺼짐, 네비 SND 버튼) |
| vanilla-tilt | 벤토 카드 · 프로젝트 · 좋아하는 것 3D 틸트 + 글레어 |
| vite-plugin-singlefile | JS · CSS를 HTML 한 파일에 넣어 서버 없이 열리게 |

## 구조
```
src/
  main.js            진입점 · 하나의 gsap.ticker 루프
  content.js         튜너 · 터미널이 함께 쓰는 정보 (사실만)
  lib/               util, 픽셀 스프라이트
  modules/           field(히어로 ASCII) · scroll · cursor · play · gallery · terminal · sound · fx · art · minis · boot
  styles/main.css
```

## 터미널
` 키 또는 네비의 `>_` 버튼. `help`, `whoami`, `projects`, `awards`, `certs`, `likes`, `future`, `contact`, `ls`, `goto <섹션>`, `sound on|off`, `boot`, `clear`, `exit`.

## 단일 파일 빌드 (서버 없이 열기)

`npm run build:file` → `../01_완성본/` 폴더에 파일 2개와 `img/` · `play/` 폴더가 생깁니다. **같은 폴더에 함께** 두세요.

| 파일 | 내용 |
|---|---|
| `index.html` | 사이트 본체 (약 300KB, 더블클릭으로 열림) |
| `play/` | 실제로 플레이할 수 있는 게임 2개 (Pixel Isle · 포켓몬 카드 게임, 원본은 `public/play`) |
| `og.png` | 링크 공유 미리보기 이미지 (1200×630) |
| `img/` | 프로젝트 스크린샷 25장 (WebP, 원본은 `public/img`) |

※ 배포 후에는 `index.html`의 `og:image`를 `https://주소/og.png` 같은 절대 주소로 바꿔야 카카오톡·인스타 미리보기가 뜹니다.
