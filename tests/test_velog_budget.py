import datetime as dt
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from velog_budget import plan  # noqa: E402

CFG = {"monthly_usd": 15, "max_posts_per_week": 7,
       "defaults": {"velog-writer": 1.08, "velog-writer-lite": 0.55, "trend-scout": 0.49}}


def rec(agent, cost, ts):
    return {"agent": agent, "total_cost_usd": cost, "ts": ts}


def test_rich_budget_uses_opus():
    p = plan(dt.date(2026, 12, 1), [], {**CFG, "monthly_usd": 60}, pending=3, published=[])
    assert p["DECISION"] == "write" and p["AGENT"] == "velog-writer"


def test_mid_budget_uses_lite():
    # 15$ / 31일 = 0.48$/일 < 0.55 → 매일은 안 되지만, 1일차엔 쓸 수 있고 lite를 고른다
    p = plan(dt.date(2026, 12, 1), [], {**CFG, "monthly_usd": 30}, pending=3, published=[])
    assert p["DECISION"] == "write" and p["AGENT"] == "velog-writer-lite"


def test_low_budget_spaces_posts():
    # 하루 할당 0.48$ → lite 0.55$를 쓰려면 2일 간격
    pub = ["2026-12-01 published x.md"]
    p = plan(dt.date(2026, 12, 2), [rec("velog-writer-lite", 0.55, "2026-12-01T09:00:00")],
             CFG, pending=3, published=pub)
    assert p["DECISION"] == "skip" and "간격" in p["REASON"]
    p = plan(dt.date(2026, 12, 3), [rec("velog-writer-lite", 0.55, "2026-12-01T09:00:00")],
             CFG, pending=3, published=pub)
    assert p["DECISION"] == "write"


def test_exhausted_budget_skips():
    recs = [rec("velog-writer", 14.8, "2026-12-10T09:00:00")]
    p = plan(dt.date(2026, 12, 20), recs, CFG, pending=3, published=[])
    assert p["DECISION"] == "skip" and "예산" in p["REASON"]


def test_last_month_spend_ignored_and_other_agents_ignored():
    recs = [rec("velog-writer", 50, "2026-11-30T09:00:00"), rec("proposal-writer", 50, "2026-12-02T09:00:00")]
    p = plan(dt.date(2026, 12, 3), recs, {**CFG, "monthly_usd": 60}, pending=3, published=[])
    assert p["SPENT"] == 0 and p["DECISION"] == "write"


def test_scout_reserved_when_queue_low():
    # 남은 0.9$: lite 0.55만으로는 되지만 scout 0.49까지 필요하면 부족
    recs = [rec("velog-writer", 14.1, "2026-12-02T09:00:00")]
    assert plan(dt.date(2026, 12, 31), recs, CFG, pending=3, published=[])["DECISION"] == "write"
    p = plan(dt.date(2026, 12, 31), recs, CFG, pending=0, published=[])
    assert p["DECISION"] == "skip" and p["SCOUT"] == "1"


def test_weekly_cap():
    pub = [f"2026-12-{d:02d} published x.md" for d in (14, 15)]
    p = plan(dt.date(2026, 12, 17), [], {**CFG, "monthly_usd": 60, "max_posts_per_week": 2},
             pending=3, published=pub)
    assert p["DECISION"] == "skip" and "주간" in p["REASON"]


def test_estimates_learn_from_history():
    recs = [rec("velog-writer-lite", 0.30, f"2026-11-{d:02d}T09:00:00") for d in (1, 2, 3)]
    p = plan(dt.date(2026, 12, 1), recs, CFG, pending=3, published=[])
    assert abs(float(p["EST"]) - 0.30) < 1e-6
