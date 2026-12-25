#!/usr/bin/env python3
"""오늘 쇼츠를 만들지, 어떤 velog 글로 만들지 정한다. daily_shorts.sh가 eval로 읽는다.

  python scripts/shorts_plan.py plan     # KEY=값 줄 (DECISION, REASON, SOURCE, SLUG, CAP)
  python scripts/shorts_plan.py report   # 사람용 요약

규칙(config/shorts.json): 월 예산(대본 작성 에이전트 비용), 주 최대 편수, 최소 간격(일).
원본: outputs/velog/posts/ 중 아직 쇼츠 대본이 없는 최신 글.
"""
import datetime as dt
import json
import re
import shlex
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CFG = json.loads((ROOT / "config/shorts.json").read_text(encoding="utf-8"))
LEDGER = ROOT / "outputs/shorts/usage.jsonl"
SCRIPTS = ROOT / "outputs/shorts/scripts"
POSTS = ROOT / "outputs/velog/posts"


def load_costs():
    if not LEDGER.is_file():
        return []
    out = []
    for line in LEDGER.read_text(encoding="utf-8").splitlines():
        try:
            out.append(json.loads(line))
        except json.JSONDecodeError:
            pass
    return out


def script_dates():
    out = {}
    for p in SCRIPTS.glob("*.json"):
        m = re.match(r"(\d{4}-\d{2}-\d{2})_(.+)\.json$", p.name)
        if m:
            out[m.group(2)] = dt.date.fromisoformat(m.group(1))
    return out


def candidates(done):
    posts = []
    for p in POSTS.glob("*.md"):
        m = re.match(r"(\d{4}-\d{2}-\d{2})_(.+)\.md$", p.name)
        if m and m.group(2) not in done:
            posts.append((m.group(1), m.group(2), p))
    return sorted(posts, reverse=True)


def plan(today, costs, scripts, posts, cfg=CFG):
    month = today.strftime("%Y-%m")
    spent = sum(float(r.get("total_cost_usd") or 0) for r in costs if str(r.get("ts", "")).startswith(month))
    budget = float(cfg["monthly_usd"])
    est = [float(r["total_cost_usd"]) for r in costs if r.get("total_cost_usd")][-5:]
    est = sum(est) / len(est) if est else float(cfg["est_writer_usd"])
    week_start = today - dt.timedelta(days=today.weekday())
    this_week = sum(1 for d in scripts.values() if d >= week_start)
    last = max(scripts.values(), default=None)
    res = {"SPENT": f"{spent:.2f}", "BUDGET": f"{budget:.2f}", "EST": f"{est:.2f}", "WEEK": str(this_week),
           "CAP": f"{max(0.3, min(1.5, est * 2.5)):.2f}", "SOURCE": "", "SLUG": "", "DECISION": "skip"}
    if this_week >= int(cfg["max_per_week"]):
        res["REASON"] = f"이번 주 {this_week}편으로 주 한도({cfg['max_per_week']}) 도달"
    elif last and (today - last).days < int(cfg["min_days_between"]):
        res["REASON"] = f"마지막 쇼츠({last}) 후 {cfg['min_days_between']}일이 안 됨"
    elif spent + est > budget:
        res["REASON"] = f"월 예산 부족 (사용 ${spent:.2f} + 예상 ${est:.2f} > ${budget:.2f})"
    elif not posts:
        res["REASON"] = "쇼츠로 만들 새 velog 글이 없음"
    else:
        _, slug, path = posts[0]
        res.update(DECISION="write", SOURCE=path.relative_to(ROOT).as_posix(), SLUG=slug,
                   REASON=f"남은 예산 ${budget - spent:.2f}, 이번 주 {this_week}편")
    return res


def main(argv):
    today = dt.date.today()
    scripts = script_dates()
    r = plan(today, load_costs(), scripts, candidates(scripts))
    if argv[:1] == ["report"]:
        print(f"{today:%Y-%m} 쇼츠 예산 ${r['BUDGET']} | 사용 ${r['SPENT']} | 1편 예상 ${r['EST']} | 이번 주 {r['WEEK']}편")
        print(f"오늘 판단: {r['DECISION']} {r['SLUG']} — {r['REASON']}")
    else:
        for k, v in r.items():
            print(f"{k}={shlex.quote(v)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
