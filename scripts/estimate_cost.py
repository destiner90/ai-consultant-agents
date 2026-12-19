#!/usr/bin/env python3
"""월 비용 시나리오 추정기.

토큰 사용량 프로파일(가정값)과 pricing.json으로 에이전트별·월별 비용을 계산한다.
실제 사용 후에는 scripts/cost_report.py --calibrate 로 측정값을 뽑아
JOB_PROFILES를 실측치로 바꾸면 추정이 정확해진다.

사용: python3 scripts/estimate_cost.py [--markdown]
"""
import argparse
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent

# 1회 작업당 토큰 프로파일 (가정값 — Claude Code 에이전트 루프 기준)
# Claude Code는 매 턴 컨텍스트를 다시 보내므로 대부분이 cache_read로 잡힌다.
JOB_PROFILES = {
    "proposal": {   # 실측 (2026-12-19, Opus 5.5, 가상 RFP, 10턴, 178초, $0.699, 25.6KB 초안)
        "desc": "제안서 1건 초안 (실측)",
        "uncached_input": 10, "cache_write": 35_625, "cache_read": 54_481,
        "output": 18_935, "web_searches": 2,
        "aux_haiku": {"input": 29_977, "output": 2_192},
    },
    "tech_radar": {  # 실측 (2026-12-19, Sonnet 5.5, 19턴, 97초, $0.348)
        "desc": "주간 테크 레이더 1회 (실측)",
        "uncached_input": 16, "cache_write": 33_074, "cache_read": 106_930,
        "output": 10_405, "web_searches": 8,
        "aux_haiku": {"input": 154_455, "output": 10_515},
    },
    "paper_plan": {  # 실측 (2026-12-19, Opus 5.5, 투고처 선정+기여 정리, 27턴, 182초, $1.057)
        "desc": "논문 1~2단계 (투고처+기여 정리, 실측)",
        "uncached_input": 24, "cache_write": 60_357, "cache_read": 398_134,
        "output": 15_929, "web_searches": 15,
        "aux_haiku": {"input": 198_780, "output": 12_683},
    },
    "review": {     # 실측 (2026-12-19, Sonnet 5.5, 제안서 검토, 7턴, 125초, $0.323)
        "desc": "critic-reviewer 검토 1회 (실측)",
        "uncached_input": 10, "cache_write": 37_089, "cache_read": 81_004,
        "output": 16_691, "web_searches": 0,
    },
}

# 논문 1편 전체 = 1~2단계 실측 세션 x PAPER_SESSIONS (관련연구, 초안, 점검, rebuttal 포함 가정)
PAPER_SESSIONS = 5
JOB_PROFILES["paper"] = {
    "desc": f"논문 1편 전체 (1~2단계 실측 x {PAPER_SESSIONS}세션, 추정)",
    **{k: v * PAPER_SESSIONS for k, v in JOB_PROFILES["paper_plan"].items() if k not in ("desc", "aux_haiku")},
    "aux_haiku": {k: v * PAPER_SESSIONS for k, v in JOB_PROFILES["paper_plan"]["aux_haiku"].items()},
}

# 월간 작업량 시나리오 (에이전트별 모델 배정)
SCENARIOS = {
    "권장 (혼합 모델)": [
        {"job": "proposal", "model": "opus", "per_month": 4},
        {"job": "tech_radar", "model": "sonnet", "per_month": 4},
        {"job": "paper", "model": "opus", "per_month": 0.5},
        {"job": "review", "model": "sonnet", "per_month": 8},
    ],
    "전부 Opus": [
        {"job": "proposal", "model": "opus", "per_month": 4},
        {"job": "tech_radar", "model": "opus", "per_month": 4},
        {"job": "paper", "model": "opus", "per_month": 0.5},
        {"job": "review", "model": "opus", "per_month": 8},
    ],
    "절약형 (Sonnet + Haiku)": [
        {"job": "proposal", "model": "sonnet", "per_month": 4},
        {"job": "tech_radar", "model": "haiku", "per_month": 4},
        {"job": "paper", "model": "sonnet", "per_month": 0.5},
        {"job": "review", "model": "haiku", "per_month": 8},
    ],
    "헤비 사용 (권장 모델 x3 작업량)": [
        {"job": "proposal", "model": "opus", "per_month": 12},
        {"job": "tech_radar", "model": "sonnet", "per_month": 12},
        {"job": "paper", "model": "opus", "per_month": 1.5},
        {"job": "review", "model": "sonnet", "per_month": 24},
    ],
}

# 로컬 오픈모델(Ollama 등) 자체 운영 비교용 가정값
LOCAL_LLM = {
    "gpu_pc_krw": 4_500_000,      # 24GB급 GPU 워크스테이션 구매가 (가정)
    "amortize_months": 36,
    "power_kw": 0.45,             # 추론 중 평균 소비전력 (가정)
    "hours_per_month": 60,        # 월 추론 시간 (가정)
    "krw_per_kwh": 180,           # 전기요금 (가정, 누진 구간에 따라 다름)
}


def load_pricing(path=HERE / "pricing.json"):
    return json.loads(Path(path).read_text())


def job_cost(job, model, pricing, batch=False, cache_key="cache_write_1h"):
    p = pricing["usd_per_mtok"][model]
    tokens = (
        job["uncached_input"] * p["input"]
        + job["cache_write"] * p.get(cache_key, p["cache_write_5m"])
        + job["cache_read"] * p["cache_read"]
        + job["output"] * p["output"]
    ) / 1_000_000
    # Claude Code가 웹 검색 등 보조 작업을 Haiku에 맡기는 분량
    aux = job.get("aux_haiku")
    if aux:
        h = pricing["usd_per_mtok"]["haiku"]
        tokens += (aux["input"] * h["input"] + aux["output"] * h["output"]) / 1_000_000
    if batch:
        tokens *= pricing["batch_discount"]
    search = job["web_searches"] * pricing["web_search_usd_per_1000"] / 1000
    return tokens + search


def monthly_cost(plan, jobs, pricing):
    lines = []
    for item in plan:
        unit = job_cost(jobs[item["job"]], item["model"], pricing)
        lines.append({**item, "unit_usd": unit, "month_usd": unit * item["per_month"]})
    return {"lines": lines, "total_usd": sum(l["month_usd"] for l in lines)}


def local_llm_monthly_krw(cfg=LOCAL_LLM):
    hw = cfg["gpu_pc_krw"] / cfg["amortize_months"]
    power = cfg["power_kw"] * cfg["hours_per_month"] * cfg["krw_per_kwh"]
    return hw, power


def measure_prompt_files(root=HERE.parent):
    """에이전트/스킬 파일 크기 실측 (매 실행 고정 컨텍스트에 더해지는 양)."""
    out = []
    for f in sorted(list((root / ".claude/agents").glob("*.md")) + list((root / ".claude/skills").glob("*/SKILL.md")) + [root / "CLAUDE.md"]):
        text = f.read_text()
        out.append((str(f.relative_to(root)), len(text)))
    return out


def render(pricing):
    krw = pricing["krw_per_usd"]
    o = []
    o.append("## 1. 작업 1회당 API 환산 비용 (USD)\n")
    o.append("| 작업 | Opus 5.5 | Sonnet 5.5 | Haiku 5.5 | Opus + Batch |")
    o.append("|---|---:|---:|---:|---:|")
    for k, j in JOB_PROFILES.items():
        o.append(f"| {j['desc']} | ${job_cost(j,'opus',pricing):.2f} | ${job_cost(j,'sonnet',pricing):.2f} "
                 f"| ${job_cost(j,'haiku',pricing):.2f} | ${job_cost(j,'opus',pricing,batch=True):.2f} |")
    o.append("\n## 2. 월간 시나리오\n")
    o.append("| 시나리오 | 월 API 비용 (USD) | 원화 환산 | 내역 |")
    o.append("|---|---:|---:|---|")
    for name, plan in SCENARIOS.items():
        m = monthly_cost(plan, JOB_PROFILES, pricing)
        detail = ", ".join(f"{l['job']}×{l['per_month']:g}({l['model']}) ${l['month_usd']:.1f}" for l in m["lines"])
        o.append(f"| {name} | ${m['total_usd']:.2f} | ₩{m['total_usd']*krw:,.0f} | {detail} |")
    o.append("\n## 3. 구독 플랜 (정액, Claude Code 포함)\n")
    o.append("| 플랜 | 월 USD | 원화 |")
    o.append("|---|---:|---:|")
    for k, v in pricing["subscriptions_usd_per_month"].items():
        o.append(f"| {k.capitalize()} | ${v} | ₩{v*krw:,.0f} |")
    hw, power = local_llm_monthly_krw()
    o.append("\n## 4. 로컬 오픈모델 자체 운영 (가정값)\n")
    o.append(f"- 하드웨어 감가상각: ₩{hw:,.0f}/월 (₩{LOCAL_LLM['gpu_pc_krw']:,} ÷ {LOCAL_LLM['amortize_months']}개월)")
    o.append(f"- 전기료: ₩{power:,.0f}/월 ({LOCAL_LLM['power_kw']}kW × {LOCAL_LLM['hours_per_month']}h × ₩{LOCAL_LLM['krw_per_kwh']}/kWh)")
    o.append(f"- 합계: ₩{hw+power:,.0f}/월 (+ 설치·유지보수 시간, 품질 격차)")
    o.append("\n## 5. 고정 프롬프트 파일 크기 (실측)\n")
    o.append("| 파일 | 글자 수 |")
    o.append("|---|---:|")
    for name, chars in measure_prompt_files():
        o.append(f"| `{name}` | {chars:,} |")
    return "\n".join(o)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.parse_args()
    print(render(load_pricing()))
