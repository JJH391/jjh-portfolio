// 픽셀 스프라이트 (원래 JJH.EXE 사이트의 캐릭터 · 고양이 · 커서)
export const SPRITE_HERO = ['.......kkkkkk.......', '.....kkppppppkk.....', '....kPhhhhhhhhPk....', '...kPhhHHhhhhhhPk...', '..kPhhHhhhhhhhhhPk..', '.kppkhhhhhhhhhhkppk.', '.kPpkhhhhhhhhhhkpPk.', '.kPpkhhhhhhhhhhkpPk.', '.kppkhhhhhhhhhhkppk.', '..kkkhhhhhhhhhhkkk..', '....khhhhhhhhhhk....', '.....kSssssssSk.....', '...kkJJJJJJJJJJkk...', '..kjjJjjjjjjjjJjjk..', '.kjjjjjJjjjjJjjjjjk.', 'kjjjjjjjjjjjjjjjjjjk', 'kjjljjjjjjjjjjjjljjk', 'kjjljjjjjjjjjjjjljjk', 'kjjjjjjjjjjjjjjjjjjk', 'kjjjjJJJJJJJJJJjjjjk', 'kssjjjjjjjjjjjjjjssk', 'kkkkkkkkkkkkkkkkkkkk'];
export const SPRITE_CAT = ['k......k...', 'kk....kk...', 'kCkkkkCk...', 'kcccccck...', 'kcCccccck..', '.kcccck....', 'kccccccck..', 'kcCcccccck.', 'kcccccccck.', 'kcccccccck.k', 'kcccccccckk', 'kkkkkkkkkk.'];
export const ARROW = ['k.........', 'kk........', 'kwk.......', 'kwwk......', 'kwwwk.....', 'kwwwwk....', 'kwwwwwk...', 'kwwwwwwk..', 'kwwwwwwwk.', 'kwwwwwwwwk', 'kwwwwwkkkk', 'kwwkwwk...', 'kwk.kwwk..', 'kk..kwwk..', 'k....kwwk.', '.....kkk..'];
export const HAND = ['....kk........', '...kwwk.......', '...kwwk.......', '...kwwk.......', '...kwwkkk.....', '...kwwkwwkkk..', '.kkkwwkwwkwwk.', 'kwwkwwwwwwwwwk', 'kwwkwwwwwwwwwk', '.kwwwwwwwwwwwk', '.kwwwwwwwwwwwk', '..kwwwwwwwwwk.', '..kwwwwwwwwwk.', '...kwwwwwwwk..', '...kkkkkkkkk..'];

export function spriteSVG(rows, map, attrs = '') {
  const h = rows.length, w = Math.max(...rows.map(r => r.length));
  let rects = '';
  rows.forEach((row, y) => [...row].forEach((ch, x) => { if (map[ch]) rects += `<rect x="${x}" y="${y}" width="1.02" height="1.02" fill="${map[ch]}"/>`; }));
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" ${attrs} shape-rendering="crispEdges">${rects}</svg>`;
}
