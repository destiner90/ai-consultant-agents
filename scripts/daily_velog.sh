#!/usr/bin/env bash
# 하루 한 번 velog 자동 발행: 후보 확보 → 글 작성 → 품질 검사 → 업로드
#
#   scripts/daily_velog.sh                 # 기본: 검사 통과 시 공개 발행
#   VELOG_MODE=draft scripts/daily_velog.sh  # 임시저장만 (처음 1~2주 권장)
#
# 같은 날 두 번 실행해도 한 번만 올린다 (logs/velog_published.txt).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p logs outputs/velog/posts
TODAY="$(date +%F)"
MODE="${VELOG_MODE:-publish}"
LOG="logs/velog_daily.log"
DONE="logs/velog_published.txt"
log() { echo "[$(date '+%F %T')] $*" | tee -a "$LOG"; }

if [ -f "$DONE" ] && grep -q "^$TODAY " "$DONE"; then
  log "오늘은 이미 올렸습니다: $(grep "^$TODAY " "$DONE")"; exit 0
fi

# 1) 대기열에 쓸 후보가 2개 미만이면 트렌드 후보 탐색
PENDING=$(grep -c '^- \[ \]' outputs/velog/queue.md 2>/dev/null || true)
if [ "${PENDING:-0}" -lt 2 ]; then
  log "후보 ${PENDING:-0}개 → trend-scout 실행"
  scripts/run_agent.sh trend-scout "오늘 날짜 기준으로 velog에 쓸 트렌드 주제 후보를 찾아 점수표와 상위 5개 상세를 만들고 queue.md에 추가해줘." 4 >> "$LOG" 2>&1
fi

# 2) 오늘 글이 없으면 velog-writer 실행
POST="$(ls -t outputs/velog/posts/${TODAY}_*.md 2>/dev/null | head -1 || true)"
if [ -z "$POST" ]; then
  log "velog-writer 실행"
  scripts/run_agent.sh velog-writer "queue.md에서 총점이 가장 높은 미작성 후보로 오늘 velog 글을 써줘. 검사(velog_gate.py)를 통과시켜." 5 >> "$LOG" 2>&1
  POST="$(ls -t outputs/velog/posts/${TODAY}_*.md 2>/dev/null | head -1 || true)"
fi
[ -n "$POST" ] || { log "글이 만들어지지 않았습니다. 중단"; exit 1; }
log "오늘 글: $POST"

# 3) 품질 검사 → 4) 업로드
if python3 scripts/velog_gate.py "$POST" >> "$LOG" 2>&1 && [ "$MODE" = "publish" ]; then FLAG="--publish"; else FLAG="--draft"; fi
OUT="$(node scripts/velog_publish.mjs post "$POST" $FLAG --headless --keep-open=false 2>&1 | tee -a "$LOG")"
RESULT="$(echo "$OUT" | sed -n 's/^RESULT=//p' | tail -1)"
log "업로드 결과: ${RESULT:-failed}"

if [ "$RESULT" = "published" ] || [ "$RESULT" = "draft" ]; then
  echo "$TODAY $RESULT $POST" >> "$DONE"
  python3 - "$POST" "$TODAY" "$RESULT" <<'PY'
import sys
from pathlib import Path
post, today, result = sys.argv[1:]
q = Path("outputs/velog/queue.md")
lines = q.read_text(encoding="utf-8").splitlines()
mark = f" ({'발행' if result == 'published' else '임시저장'} {today})"
q.write_text("\n".join(l + mark if post in l and mark not in l else l for l in lines) + "\n", encoding="utf-8")
PY
  # 기록용 커밋. VELOG_PUSH=1이면 원격에도 올린다.
  git add outputs/velog 2>/dev/null && git commit -qm "velog ${RESULT}: ${POST##*/}" 2>/dev/null || true
  [ "${VELOG_PUSH:-0}" = "1" ] && git push -q 2>/dev/null || true
else
  exit 2
fi
