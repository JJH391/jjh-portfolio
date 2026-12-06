import { defineConfig } from 'vite';
import { viteSingleFile } from 'vite-plugin-singlefile';
import { copyFileSync, cpSync } from 'node:fs';
import { resolve } from 'node:path';

// npm run build      → dist/ (GitHub Pages 배포용, 여러 페이지: 포트폴리오 · /resume/ · 404)
//   BASE=/저장소이름/  SITE_URL=https://아이디.github.io/저장소이름/  을 주면 주소 · 공유 미리보기(OG)를 맞춰 줌
// npm run build:file → JS · CSS를 HTML 하나에 모두 넣어 ../01_완성본/index.html 로 복사 (서버 없이 더블클릭으로 열림)
const SITE_URL = process.env.SITE_URL || '';

// 카카오톡 · 인스타 공유 미리보기는 이미지 주소가 https로 시작해야 나온다
const absoluteMeta = () => ({
  name: 'absolute-meta',
  transformIndexHtml(html, ctx) {
    if (!SITE_URL) return html;
    const page = new URL(ctx.path.replace(/index\.html$/, '').replace(/^\//, ''), SITE_URL).href;
    return html
      .replace(/(<meta property="og:image" content=")([^"]+)"/, (_, a, img) => `${a}${new URL(img, SITE_URL).href}"`)
      .replace('</head>', `<meta property="og:url" content="${page}">\n<link rel="canonical" href="${page}">\n</head>`);
  },
});

export default defineConfig(({ mode }) => {
  const file = mode === 'file';
  return {
    base: file ? './' : (process.env.BASE || './'),
    plugins: file ? [
      viteSingleFile(),
      { name: 'copy-out', closeBundle() {
        copyFileSync(resolve('dist-file/index.html'), resolve('../01_완성본/index.html'));
        copyFileSync(resolve('dist-file/og.png'), resolve('../01_완성본/og.png'));
        cpSync(resolve('dist-file/img'), resolve('../01_완성본/img'), { recursive: true }); // 프로젝트 스크린샷
        cpSync(resolve('dist-file/play'), resolve('../01_완성본/play'), { recursive: true }); // 실제 게임
      } },
    ] : [absoluteMeta()],
    build: {
      target: 'es2020',
      outDir: file ? 'dist-file' : 'dist',
      chunkSizeWarningLimit: 1200,
      rollupOptions: file ? undefined : {
        input: { main: resolve('index.html'), resume: resolve('resume/index.html'), notFound: resolve('404.html') },
      },
    },
  };
});
