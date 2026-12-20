#!/usr/bin/env python3
"""velog 운영 예산 관리: 이번 달 쓴 돈을 보고 오늘 쓸지, 어떤 모델로 쓸지 정한다.

  python3 scripts/velog_budget.py plan     # daily_velog.sh가 eval로 읽는 KEY=값 출력
  python3 scripts/velog_budget.py report   # 사람이 보는 이번 달 현황

규칙 (config/velog_budget.json)
- 이번 달 velog 에이전트 비용만 센다 (logs/usage.jsonl, 다른 에이전트·지난달 제외).
- 남은 예산 ÷ 남은 일수 = 하루 할당.
  할당 ≥ Opus 글 단가 → velog-writer(Opus), 할당 ≥ Sonnet 단가 → velog-writer-lite,
  그보다 적으면 Sonnet 단가를 모을 만큼 며칠 간격을 두고 쓴다.
- 대기열이 2개 미만이면 trend-scout 비용도 남은 예산에서 먼저 뗀다.
- 단가는 최근 5회 실측 평균, 실측이 없으면 config의 defaults.
"""
import calendar
import datetime as dt
import json
import math
import shlex
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VELOG_AGENTS = ("trend-scout", "velog-writer", "velog-writer-lite")


def estimate(records, agent, cfg):
    costs = [r["total_cost_usd"] for r in records if r.get("agent") == agent and r.get("total_cost_usd")]
    return sum(costs[-5:]) / len(costs[-5:]) if costs else cfg["defaults"][agent]


def published_dates(lines):
    out = []
    for line in lines:
        try:
            out.append(dt.date.fromisoformat(line.split()[0]))
        except (ValueError, IndexError):
            pass
    return out


def plan(today, records, cfg, pending, published):
    month = today.strftime("%Y-%m")
    spent = sum(r.get("total_cost_usd") or 0 for r in records
                if r.get("agent") in VELOG_AGENTS and str(r.get("ts", "")).startswith(month))
    budget = float(cfg["monthly_usd"])
    remain = budget - spent
    days_left = calendar.monthrange(today.year, today.month)[1] - today.day + 1
    allowance = remain / days_left

    need_scout = pending < 2
    scout = estimate(records, "trend-scout", cfg) if need_scout else 0.0
    opus = estimate(records, "velog-writer", cfg)
    lite = estimate(records, "velog-writer-lite", cfg)

    dates = published_dates(published)
    week = today.isocalendar()[:2]
    this_week = sum(1 for d in dates if d.isocalendar()[:2] == week)
    last = max((d for d in dates if d < today), default=None)

    p = {"SPENT": round(spent, 2), "BUDGET": budget, "REMAIN": round(remain, 2),
         "ALLOWANCE": round(allowance, 2), "SCOUT": "1" if need_scout else "0",
         "SCOUT_CAP": round(max(scout * 2, 0.5), 2), "AGENT": "", "EST": "", "CAP": "",
         "DECISION": "skip", "REASON": ""}

    if this_week >= cfg.get("max_posts_per_week", 7):
        p["REASON"] = f"주간 상한 {cfg['max_posts_per_week']}편 도달"
        return p
    if remain < scout + lite:
        p["REASON"] = f"예산 부족: 남은 ${remain:.2f} < 필요 ${scout + lite:.2f}"
        return p

    if allowance >= opus and remain - scout >= opus:
        agent, est = "velog-writer", opus
    elif allowance >= lite:
        agent, est = "velog-writer-lite", lite
    else:
        gap = math.ceil(lite / allowance)
        since = (today - last).days if last else gap
        if since < gap:
            p["REASON"] = f"예산에 맞춰 {gap}일 간격으로 발행 (마지막 발행 {since}일 전)"
            return p
        agent, est = "velog-writer-lite", lite

    p.update(DECISION="write", AGENT=agent, EST=round(est, 4),
             CAP=round(min(remain - scout, est * 2), 2),
             REASON=f"하루 할당 ${allowance:.2f} → {agent}")
    return p


def load():
    cfg = json.loads((ROOT / "config/velog_budget.json").read_text(encoding="utf-8"))
    records, seen = [], set()
    for log in (ROOT / "logs/usage.jsonl", ROOT / "outputs/velog/usage.jsonl"):  # 이 PC 기록 + git 장부
        if not log.exists():
            continue
        for line in log.read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            r = json.loads(line)
            key = r.get("session_id") or (r.get("agent"), r.get("ts"), r.get("total_cost_usd"))
            if key in seen:
                continue
            seen.add(key)
            records.append(r)
    q = ROOT / "outputs/velog/queue.md"
    pending = sum(1 for l in q.read_text(encoding="utf-8").splitlines() if l.startswith("- [ ]")) if q.exists() else 0
    done = ROOT / "logs/velog_published.txt"
    published = done.read_text(encoding="utf-8").splitlines() if done.exists() else []
    return cfg, records, pending, published


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "report"
    cfg, records, pending, published = load()
    p = plan(dt.date.today(), records, cfg, pending, published)
    if cmd == "plan":
        for k, v in p.items():
            print(f"{k}={shlex.quote(str(v))}")
        return
    month = dt.date.today().strftime("%Y-%m")
    n = sum(1 for d in published_dates(published) if d.strftime("%Y-%m") == month)
    print(f"{month} velog 예산 ${p['BUDGET']:.2f} | 사용 ${p['SPENT']:.2f} | 남음 ${p['REMAIN']:.2f} | 하루 할당 ${p['ALLOWANCE']:.2f}")
    print(f"이번 달 올린 글 {n}편 | 대기 후보 {pending}개")
    print(f"오늘 판단: {p['DECISION']} {p['AGENT']} — {p['REASON']}")


if __name__ == "__main__":
    main()
