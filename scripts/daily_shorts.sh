#!/usr/bin/env bash
# 쇼츠 자동 제작: 예산·간격 판단 → velog 글로 영어 대본 작성 → 검사 → 영상 제작 → YouTube "비공개" 업로드
# 공개 전환은 사람이 YouTube Studio에서 영상을 보고 한다. 이 스크립트는 공개로 올리지 않는다.
#
#   scripts/daily_shorts.sh                    # 영상까지 만들고 업로드는 하지 않음 (기본)
#   SHORTS_UPLOAD=1 scripts/daily_shorts.sh    # 비공개 업로드까지 (youtube_upload.py auth 후)
#   SHORTS_SOURCE=outputs/velog/posts/x.md scripts/daily_shorts.sh   # 원본 글 직접 지정 (예산 판단 생략)
#
# 현황: python3 scripts/shorts_plan.py report
set -euo pipefail
export PYTHONUTF8=1 PYTHONIOENCODING=utf-8
if ! python3 -c "" >/dev/null 2>&1; then python3() { python "$@"; }; fi
cd "$(dirname "$0")/.."
mkdir -p logs outputs/shorts/scripts
TODAY="$(date +%F)"
LOG="logs/shorts_daily.log"
log() { echo "[$(date '+%F %T')] $*" | tee -a "$LOG"; }
notify() {
  if command -v osascript >/dev/null; then osascript -e "display notification \"$1\" with title \"shorts\"" || true
  elif command -v notify-send >/dev/null; then notify-send shorts "$1" || true
  elif command -v powershell.exe >/dev/null; then
    MSG="$1" powershell.exe -NoProfile -Command '(New-Object -ComObject WScript.Shell).Popup($env:MSG, 15, "shorts", 64) | Out-Null' >/dev/null 2>&1 &
  fi
}

# 0) 판단
if [ -n "${SHORTS_SOURCE:-}" ]; then
  SOURCE="$SHORTS_SOURCE"; SLUG="$(basename "$SOURCE" .md | sed 's/^[0-9-]*_//')"; CAP=1.00
  log "원본 직접 지정: $SOURCE"
else
  eval "$(python3 scripts/shorts_plan.py plan | tr -d '\r')"
  log "쇼츠 예산 \$${SPENT}/\$${BUDGET}, 이번 주 ${WEEK}편 → ${DECISION} ${SLUG} (${REASON})"
  [ "$DECISION" = "write" ] || exit 0
fi
SCRIPT="outputs/shorts/scripts/${TODAY}_${SLUG}.json"

# 1) 대본 (shorts-writer, Sonnet)
if [ ! -f "$SCRIPT" ]; then
  log "shorts-writer 실행 (상한 \$${CAP})"
  scripts/run_agent.sh shorts-writer "원본 글 ${SOURCE} 로 오늘(${TODAY}) 쇼츠 대본을 ${SCRIPT} 에 써줘. shorts_gate.py를 통과시켜." "$CAP" >> "$LOG" 2>&1 || true
fi
[ -f "$SCRIPT" ] || { log "대본이 만들어지지 않았습니다. 중단"; notify "쇼츠 대본 실패: ${SLUG}"; exit 1; }
python3 scripts/shorts_gate.py "$SCRIPT" >> "$LOG" 2>&1 || { log "대본 검사 실패. 중단"; notify "쇼츠 대본 검사 실패: ${SLUG}"; exit 1; }

# 2) 영상
python3 scripts/shorts_build.py "$SCRIPT" >> "$LOG" 2>&1 || { log "영상 제작 실패. 중단"; notify "쇼츠 영상 제작 실패"; exit 1; }
VIDEO="outputs/shorts/videos/${SLUG}.mp4"
python3 scripts/shorts_gate.py "$SCRIPT" --video "$VIDEO" >> "$LOG" 2>&1 || { log "영상 검사 실패. 중단"; notify "쇼츠 영상 검사 실패"; exit 1; }
log "영상 완성: $VIDEO"

# 3) 업로드 (비공개)
if [ "${SHORTS_UPLOAD:-0}" = "1" ]; then
  OUT="$(python3 scripts/youtube_upload.py upload "$SLUG" 2>&1 | tee -a "$LOG")" || true
  RESULT="$(echo "$OUT" | tr -d '\r' | sed -n 's/^RESULT=//p' | tail -1)"
  log "업로드 결과: ${RESULT:-failed}"
  notify "쇼츠 ${RESULT:-업로드 실패}: Studio에서 확인 후 공개하세요"
else
  notify "쇼츠 영상 완성: ${VIDEO} (업로드는 꺼져 있음)"
fi

# 4) 기록 (대본·메타·업로드 로그는 git에 남긴다. 영상 파일은 .gitignore)
git add "$SCRIPT" outputs/shorts/videos/*.json >/dev/null 2>&1 || true
git add outputs/shorts/usage.jsonl outputs/shorts/uploads.jsonl >/dev/null 2>&1 || true
git commit -m "shorts: ${TODAY} ${SLUG}" >/dev/null 2>&1 || true
