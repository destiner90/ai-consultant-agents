#!/usr/bin/env bash
# 하루 한 번 velog 자동 발행: 예산 판단 → 후보 확보 → 글 작성 → 품질 검사 → 업로드
# 예산은 config/velog_budget.json의 monthly_usd. 현황: python3 scripts/velog_budget.py report
#
#   scripts/daily_velog.sh                 # 기본: 검사 통과 시 공개 발행
#   VELOG_MODE=draft scripts/daily_velog.sh  # 임시저장만 (처음 1~2주 권장)
#
# 같은 날 두 번 실행해도 한 번만 올린다 (logs/velog_published.txt).
set -euo pipefail
# Windows(Git Bash): python3가 없거나 스토어 안내용 가짜면 python을 쓴다. 한글 깨짐 방지.
export PYTHONUTF8=1 PYTHONIOENCODING=utf-8
if ! python3 -c "" >/dev/null 2>&1; then python3() { python "$@"; }; fi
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

notify() {  # PC 알림 (macOS / Linux 데스크톱). 없으면 로그만 남긴다.
  if command -v osascript >/dev/null; then osascript -e "display notification \"$1\" with title \"velog\"" || true
  elif command -v notify-send >/dev/null; then notify-send velog "$1" || true
  elif command -v powershell.exe >/dev/null; then  # Windows: 15초 뒤 자동으로 닫히는 알림 창
    MSG="$1" powershell.exe -NoProfile -Command '(New-Object -ComObject WScript.Shell).Popup($env:MSG, 15, "velog", 64) | Out-Null' >/dev/null 2>&1 &
  fi
}

# 0) 예산 판단: 이번 달 남은 돈으로 오늘 쓸지, 어떤 모델로 쓸지
POST="$(ls -t outputs/velog/posts/${TODAY}_*.md 2>/dev/null | head -1 || true)"
if [ -z "$POST" ]; then
  eval "$(python3 scripts/velog_budget.py plan | tr -d '\r')"
  log "예산 \$${SPENT}/\$${BUDGET} 사용, 하루 할당 \$${ALLOWANCE} → ${DECISION} ${AGENT} (${REASON})"
  if [ "$DECISION" != "write" ]; then notify "오늘은 쉽니다: ${REASON}"; exit 0; fi

  # 1) 대기열 후보가 2개 미만이면 트렌드 후보 탐색
  if [ "$SCOUT" = "1" ]; then
    log "후보 부족 → trend-scout 실행 (상한 \$${SCOUT_CAP})"
    scripts/run_agent.sh trend-scout "오늘 날짜 기준으로 velog에 쓸 트렌드 주제 후보를 찾아 점수표와 상위 5개 상세를 만들고 queue.md에 추가해줘." "$SCOUT_CAP" >> "$LOG" 2>&1
  fi

  # 2) 글 작성 (예산에 따라 velog-writer 또는 velog-writer-lite)
  log "${AGENT} 실행 (예상 \$${EST}, 상한 \$${CAP})"
  scripts/run_agent.sh "$AGENT" "queue.md에서 총점이 가장 높은 미작성 후보로 오늘 velog 글을 써줘. 검사(velog_gate.py)를 통과시켜." "$CAP" >> "$LOG" 2>&1 || true
  POST="$(ls -t outputs/velog/posts/${TODAY}_*.md 2>/dev/null | head -1 || true)"
fi
[ -n "$POST" ] || { log "글이 만들어지지 않았습니다. 중단"; exit 1; }
log "오늘 글: $POST"

# 3) 품질 검사 → 4) 업로드
if python3 scripts/velog_gate.py "$POST" >> "$LOG" 2>&1 && [ "$MODE" = "publish" ]; then FLAG="--publish"; else FLAG="--draft"; fi
OUT="$(node scripts/velog_publish.mjs post "$POST" $FLAG --headless --keep-open=false 2>&1 | tee -a "$LOG")"
RESULT="$(echo "$OUT" | tr -d '\r' | sed -n 's/^RESULT=//p' | tail -1)"
log "업로드 결과: ${RESULT:-failed}"
notify "${RESULT:-failed}: ${POST##*/}"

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
  git add outputs/velog 2>/dev/null && git commit -qm "velog ${RESULT}: ${POST##*/}" >/dev/null 2>&1 || true
  [ "${VELOG_PUSH:-0}" = "1" ] && git push -q 2>/dev/null || true
else
  exit 2
fi
