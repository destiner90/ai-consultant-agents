#!/usr/bin/env bash
# 에이전트를 헤드리스로 실행하고 실측 비용을 logs/usage.jsonl에 남긴다.
#
# 사용: scripts/run_agent.sh <agent> "<요청>" [예산USD]
#   예) scripts/run_agent.sh tech-radar "이번 주 AI 에이전트 분야 주간 브리핑 작성" 3
#
# - 구독(Pro/Max/Ultra) 로그인 상태면 구독 한도 안에서 실행되고,
#   total_cost_usd는 "API로 했으면 얼마였을지" 환산값으로 기록된다.
# - API 키/Console 로그인 상태면 실제 청구액이다. --max-budget-usd로 1회 상한을 건다.
set -euo pipefail
# Windows(Git Bash): python3가 없거나 스토어 안내용 가짜면 python을 쓴다. 한글 깨짐 방지.
export PYTHONUTF8=1 PYTHONIOENCODING=utf-8
if ! python3 -c "" >/dev/null 2>&1; then python3() { python "$@"; }; fi

AGENT="${1:?agent 이름 (proposal-writer|tech-radar|paper-writer|critic-reviewer)}"
PROMPT="${2:?요청 내용}"
BUDGET="${3:-5}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p logs

OUT="$(mktemp)"
trap 'rm -f "$OUT"' EXIT

claude -p "$PROMPT" \
  --agent "$AGENT" \
  --output-format json \
  --max-budget-usd "$BUDGET" \
  --permission-mode acceptEdits \
  --allowedTools "Read Write Edit Glob Grep WebSearch WebFetch Bash(python3 scripts/graph_tool.py *) Bash(python3 scripts/velog_gate.py *) Bash(python scripts/velog_gate.py *) Bash(python scripts/graph_tool.py *) Bash(node scripts/render_figure.mjs *) Bash(node scripts/make_thumbnail.mjs *) Bash(python3 scripts/shorts_gate.py *) Bash(python scripts/shorts_gate.py *)" \
  > "$OUT"

python3 - "$OUT" "$AGENT" >> logs/usage.jsonl <<'PY'
import json, sys, datetime
r = json.load(open(sys.argv[1]))
r["agent"] = sys.argv[2]
r["ts"] = datetime.datetime.now().isoformat(timespec="seconds")
r.pop("result", None)  # 본문은 파일로 저장되므로 로그에서는 뺀다
print(json.dumps(r, ensure_ascii=False))
# velog 에이전트 비용은 git에 올라가는 장부에도 남긴다 (다른 PC·클라우드 실행분까지 예산에 반영)
if r["agent"] in ("trend-scout", "velog-writer", "velog-writer-lite"):
    with open("outputs/velog/usage.jsonl", "a", encoding="utf-8") as f:
        f.write(json.dumps({k: r.get(k) for k in ("agent", "total_cost_usd", "ts", "session_id")}, ensure_ascii=False) + "\n")
# 쇼츠 대본 비용은 쇼츠 장부에 따로 남긴다 (scripts/shorts_plan.py가 월 예산 판단에 쓴다)
if r["agent"] == "shorts-writer":
    with open("outputs/shorts/usage.jsonl", "a", encoding="utf-8") as f:
        f.write(json.dumps({k: r.get(k) for k in ("agent", "total_cost_usd", "ts", "session_id")}, ensure_ascii=False) + "\n")
PY


python3 - "$OUT" <<'PY'
import json, sys
r = json.load(open(sys.argv[1]))
print(r.get("result", "")[-2000:])
print(f"\n[비용] ${r.get('total_cost_usd', 0):.3f}  턴 {r.get('num_turns')}  {r.get('duration_ms', 0)/1000:.0f}s")
PY
