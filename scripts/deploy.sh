#!/usr/bin/env bash
# GitHub Pages 배포: 실제 주소에 맞춰 빌드한 뒤 dist/ 를 gh-pages 브랜치로 올린다.
# 사용: npm run deploy   (공개 저장소 + GitHub Pages는 무료, 기간 제한 없음)
set -euo pipefail
cd "$(dirname "$0")/.."
REMOTE=$(git remote get-url origin)
REPO=$(basename -s .git "$REMOTE")
OWNER=$(basename "$(dirname "$REMOTE")" | tr '[:upper:]' '[:lower:]')
if [ "$REPO" = "$OWNER.github.io" ]; then BASE="/"; else BASE="/$REPO/"; fi
BASE="$BASE" SITE_URL="https://$OWNER.github.io$BASE" npx vite build
touch dist/.nojekyll   # 밑줄(_)로 시작하는 파일도 그대로 올리기
cd dist
rm -rf .git
git init -q -b gh-pages
git add -A
git commit -q -m "deploy $(date '+%Y-%m-%d %H:%M')"
git push -q -f "$REMOTE" gh-pages
rm -rf .git
echo "배포 완료 → https://$OWNER.github.io$BASE"
