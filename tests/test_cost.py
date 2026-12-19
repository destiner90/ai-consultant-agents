import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

from estimate_cost import job_cost, monthly_cost, load_pricing  # noqa: E402
from cost_report import summarize  # noqa: E402

P = load_pricing()


def test_job_cost_opus_matches_hand_calc():
    job = {"uncached_input": 1_000_000, "cache_write": 1_000_000, "cache_read": 1_000_000,
           "output": 1_000_000, "web_searches": 1000}
    # 4 + 5(5분 캐시) + 0.2 + 20 + 10
    assert abs(job_cost(job, "opus", P, cache_key="cache_write_5m") - 39.2) < 1e-9
    # 1시간 캐시(기본값)는 캐시 쓰기 $8
    assert abs(job_cost(job, "opus", P) - 42.2) < 1e-9


def test_measured_tech_radar_matches_logged_cost():
    from estimate_cost import JOB_PROFILES
    # 실측 total_cost_usd = 0.347774
    assert abs(job_cost(JOB_PROFILES["tech_radar"], "sonnet", P) - 0.347774) < 0.002


def test_summarize_counts_searches_from_model_usage(tmp_path):
    log = tmp_path / "u.jsonl"
    log.write_text(json.dumps({"agent": "x", "total_cost_usd": 1, "usage": {"server_tool_use": {"web_search_requests": 0}},
                               "modelUsage": {"a": {"webSearchRequests": 0}, "b": {"webSearchRequests": 8}}}))
    assert summarize(log)["x"]["web_searches"] == 8


def test_batch_discount_halves_token_cost_not_search():
    job = {"uncached_input": 1_000_000, "cache_write": 0, "cache_read": 0,
           "output": 0, "web_searches": 1000}
    assert abs(job_cost(job, "sonnet", P, batch=True) - (1.0 + 10.0)) < 1e-9


def test_monthly_cost_sums_jobs():
    jobs = {"a": {"uncached_input": 1_000_000, "cache_write": 0, "cache_read": 0, "output": 0, "web_searches": 0}}
    plan = [{"job": "a", "model": "haiku", "per_month": 3}]
    assert abs(monthly_cost(plan, jobs, P)["total_usd"] - 0.3) < 1e-9


def test_summarize_reads_claude_json_logs(tmp_path):
    log = tmp_path / "usage.jsonl"
    rows = [
        {"agent": "tech-radar", "total_cost_usd": 0.5, "num_turns": 10, "duration_ms": 60000,
         "usage": {"input_tokens": 100, "output_tokens": 50, "cache_read_input_tokens": 1000,
                   "cache_creation_input_tokens": 200, "server_tool_use": {"web_search_requests": 3}}},
        {"agent": "tech-radar", "total_cost_usd": 1.5, "usage": {}},
        {"agent": "paper-writer", "total_cost_usd": 2.0},
    ]
    log.write_text("\n".join(json.dumps(r) for r in rows) + "\nnot-json\n")
    s = summarize(log)
    assert s["tech-radar"]["runs"] == 2
    assert abs(s["tech-radar"]["cost_usd"] - 2.0) < 1e-9
    assert s["tech-radar"]["web_searches"] == 3
    assert s["paper-writer"]["runs"] == 1


def test_measured_proposal_matches_logged_cost():
    from estimate_cost import JOB_PROFILES
    # 실측 total_cost_usd = 0.6987299
    assert abs(job_cost(JOB_PROFILES["proposal"], "opus", P) - 0.6987299) < 0.002


def test_measured_review_matches_logged_cost():
    from estimate_cost import JOB_PROFILES
    # 실측 total_cost_usd = 0.3233864
    assert abs(job_cost(JOB_PROFILES["review"], "sonnet", P) - 0.3233864) < 0.002


def test_measured_paper_plan_matches_logged_cost():
    from estimate_cost import JOB_PROFILES, PAPER_SESSIONS
    # 실측 total_cost_usd = 1.0573783
    one = job_cost(JOB_PROFILES["paper_plan"], "opus", P)
    assert abs(one - 1.0573783) < 0.002
    assert abs(job_cost(JOB_PROFILES["paper"], "opus", P) - one * PAPER_SESSIONS) < 1e-6
