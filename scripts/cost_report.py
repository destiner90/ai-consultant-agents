#!/usr/bin/env python3
"""실측 비용 리포트: run_agent.sh가 남긴 logs/usage.jsonl을 에이전트별로 집계한다.

사용:
  python3 scripts/cost_report.py              # 에이전트별 합계
  python3 scripts/cost_report.py --calibrate  # 1회 평균 토큰(estimate_cost.py 프로파일 교체용)
"""
import argparse
import json
from collections import defaultdict
from pathlib import Path

LOG = Path(__file__).resolve().parents[1] / "logs" / "usage.jsonl"


def summarize(path=LOG):
    agg = defaultdict(lambda: {"runs": 0, "cost_usd": 0.0, "input": 0, "output": 0,
                               "cache_read": 0, "cache_write": 0, "web_searches": 0,
                               "turns": 0, "minutes": 0.0})
    if not Path(path).exists():
        return {}
    for line in Path(path).read_text().splitlines():
        try:
            r = json.loads(line)
        except json.JSONDecodeError:
            continue
        a = agg[r.get("agent", "unknown")]
        u = r.get("usage") or {}
        a["runs"] += 1
        a["cost_usd"] += float(r.get("total_cost_usd") or 0)
        a["input"] += u.get("input_tokens", 0)
        a["output"] += u.get("output_tokens", 0)
        a["cache_read"] += u.get("cache_read_input_tokens", 0)
        a["cache_write"] += u.get("cache_creation_input_tokens", 0)
        mu = r.get("modelUsage") or {}
        if mu:  # 보조 모델(Haiku)이 한 검색까지 포함
            a["web_searches"] += sum(m.get("webSearchRequests", 0) for m in mu.values())
        else:
            a["web_searches"] += (u.get("server_tool_use") or {}).get("web_search_requests", 0)
        a["turns"] += r.get("num_turns", 0) or 0
        a["minutes"] += (r.get("duration_ms", 0) or 0) / 60000
    return dict(agg)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--calibrate", action="store_true")
    args = ap.parse_args()
    s = summarize()
    if not s:
        print("logs/usage.jsonl이 없습니다. 먼저 scripts/run_agent.sh로 에이전트를 실행하세요.")
        return
    print("| 에이전트 | 실행 수 | 총 비용(USD) | 1회 평균 | 평균 턴 | 평균 분 | 검색 |")
    print("|---|---:|---:|---:|---:|---:|---:|")
    total = 0.0
    for name, a in sorted(s.items()):
        n = a["runs"]
        total += a["cost_usd"]
        print(f"| {name} | {n} | ${a['cost_usd']:.2f} | ${a['cost_usd']/n:.2f} | {a['turns']/n:.1f} "
              f"| {a['minutes']/n:.1f} | {a['web_searches']} |")
    print(f"\n총합: ${total:.2f}")
    if args.calibrate:
        print("\n# estimate_cost.py JOB_PROFILES에 넣을 1회 평균값")
        for name, a in sorted(s.items()):
            n = a["runs"]
            print(json.dumps({name: {"uncached_input": a["input"] // n, "cache_write": a["cache_write"] // n,
                                     "cache_read": a["cache_read"] // n, "output": a["output"] // n,
                                     "web_searches": a["web_searches"] // n}}, ensure_ascii=False))


if __name__ == "__main__":
    main()
