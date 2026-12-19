#!/usr/bin/env bash
# 매주 테크 레이더 자동 실행 (cron/작업 스케줄러에서 호출)
cd "$(dirname "$0")/.."
scripts/run_agent.sh tech-radar "지난 7일간 AI 신기술 주간 브리핑을 fde-tech-radar 형식으로 작성하고, 이전 주 대비 변경점과 FDE 스킬 맵을 갱신해줘." 4 \
  >> logs/weekly_radar.log 2>&1
