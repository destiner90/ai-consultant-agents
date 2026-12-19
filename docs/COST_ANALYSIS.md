# 로컬 자동화 비용 분석

- 기준일: 2026-12-19
- 가격 출처: [Anthropic API 가격](https://platform.claude.com/docs/en/about-claude/pricing), [Claude 플랜](https://claude.com/pricing)
- 재생성: `python3 scripts/estimate_cost.py` (가격은 `scripts/pricing.json`에서 수정)

## 측정 방법 (2단계)
1. **사전 추정 (이 문서)**: 작업 1회당 토큰 사용량을 가정값으로 넣고 공식 단가로 계산했다. 아직 실행 데이터가 없어서 **표의 금액은 추정치**다.
2. **실측**: `scripts/run_agent.sh`가 Claude Code의 `--output-format json` 결과(`total_cost_usd`, 토큰, 검색 횟수, 턴 수)를 `logs/usage.jsonl`에 쌓는다. 2~3주 쓴 뒤 다음 명령의 출력값을 `estimate_cost.py`의 `JOB_PROFILES`에 넣으면 추정이 실측 기반으로 바뀐다.
   ```bash
   python3 scripts/cost_report.py --calibrate
   ```

## 단가 (USD / 100만 토큰)
| 모델 | 입력 | 캐시 쓰기(5분) | 캐시 읽기 | 출력 |
|---|---:|---:|---:|---:|
| Opus 5.5 | 4.00 | 5.00 | 0.20 | 20.00 |
| Sonnet 5.5 | 2.00 | 2.50 | 0.10 | 10.00 |
| Haiku 5.5 (10만 토큰 이하) | 0.10 | 0.125 | 0.01 | 0.50 |

웹 검색은 1,000회당 $10, 웹 페이지 가져오기(fetch)는 추가 요금 없이 토큰만 과금된다. Batch API는 토큰 비용이 50% 할인된다(실시간성이 필요 없는 주간 리포트에 해당).

## 작업 1회당 토큰 가정
| 작업 | 신규 입력 | 캐시 쓰기 | 캐시 읽기 | 출력 | 웹검색 |
|---|---:|---:|---:|---:|---:|
| 제안서 1건 (~25턴) | 30K | 150K | 1.5M | 40K | 10 |
| 주간 테크 레이더 (~30턴) | 40K | 200K | 2.1M | 30K | 40 |
| 논문 1편 (여러 세션, ~120턴) | 150K | 800K | 12M | 200K | 60 |
| 검토 1회 (~10턴) | 20K | 100K | 0.8M | 15K | 0 |

Claude Code는 턴마다 전체 컨텍스트를 다시 보내지만 대부분이 프롬프트 캐시로 처리된다. Opus 5.5 기준 캐시 읽기 단가는 입력 단가의 5%다. 그래서 비용의 대부분은 **출력 토큰과 캐시 쓰기**에서 나온다.

## 1. 작업 1회당 API 환산 비용 (USD)

| 작업 | Opus 5.5 | Sonnet 5.5 | Haiku 5.5 | Opus + Batch |
|---|---:|---:|---:|---:|
| 제안서 1건 초안 | $2.07 | $1.08 | $0.16 | $1.08 |
| 주간 테크 레이더 1회 | $2.58 | $1.49 | $0.47 | $1.49 |
| 논문 1편 (여러 세션 합계) | $11.60 | $6.10 | $0.94 | $6.10 |
| critic-reviewer 검토 1회 | $1.04 | $0.52 | $0.03 | $0.52 |

## 2. 월간 시나리오

| 시나리오 | 월 API 비용 (USD) | 원화 환산 | 내역 |
|---|---:|---:|---|
| 권장 (혼합 모델) | $24.20 | ₩33,880 | proposal×4(opus) $8.3, tech_radar×4(sonnet) $6.0, paper×0.5(opus) $5.8, review×8(sonnet) $4.2 |
| 전부 Opus | $32.72 | ₩45,808 | proposal×4(opus) $8.3, tech_radar×4(opus) $10.3, paper×0.5(opus) $5.8, review×8(opus) $8.3 |
| 절약형 (Sonnet + Haiku) | $9.49 | ₩13,286 | proposal×4(sonnet) $4.3, tech_radar×4(haiku) $1.9, paper×0.5(sonnet) $3.0, review×8(haiku) $0.2 |
| 헤비 사용 (권장 모델 x3 작업량) | $72.60 | ₩101,640 | proposal×12(opus) $24.8, tech_radar×12(sonnet) $17.9, paper×1.5(opus) $17.4, review×24(sonnet) $12.5 |

## 3. 구독 플랜 (정액, Claude Code 포함)

| 플랜 | 월 USD | 원화 |
|---|---:|---:|
| Pro | $20 | ₩28,000 |
| Max | $100 | ₩140,000 |
| Ultra | $200 | ₩280,000 |

## 4. 로컬 오픈모델 자체 운영 (가정값)

- 하드웨어 감가상각: ₩125,000/월 (₩4,500,000 ÷ 36개월)
- 전기료: ₩4,860/월 (0.45kW × 60h × ₩180/kWh)
- 합계: ₩129,860/월 (+ 설치·유지보수 시간, 품질 격차)

## 5. 고정 프롬프트 파일 크기 (실측)

| 파일 | 글자 수 |
|---|---:|
| `.claude/agents/critic-reviewer.md` | 487 |
| `.claude/agents/paper-writer.md` | 937 |
| `.claude/agents/proposal-writer.md` | 830 |
| `.claude/agents/tech-radar.md` | 749 |
| `.claude/skills/academic-paper/SKILL.md` | 1,374 |
| `.claude/skills/consulting-proposal/SKILL.md` | 853 |
| `.claude/skills/fde-tech-radar/SKILL.md` | 1,064 |
| `CLAUDE.md` | 797 |

## 해석과 권장
1. **처음 1개월은 Pro($20) 구독으로 시작한다.** 권장 구성의 API 환산액이 약 $24라서 Pro 가격과 비슷하다. 구독은 금액이 아니라 5시간/주간 사용량 한도로 제한되므로, 한도에 자주 걸리면 Max($100)로 올린다. 논문 작업처럼 Opus를 긴 세션으로 쓰면 한도에 먼저 닿는다.
2. **무인 자동화(cron)가 많아지면 API 종량제를 같이 쓴다.** 주간 리포트처럼 정해진 작업은 1회 $1.5 수준이고, `--max-budget-usd`로 1회 상한을 걸 수 있다. Max/Ultra 플랜에는 매달 API 크레딧이 포함되니 먼저 확인한다([안내](https://platform.claude.com/docs/en/about-claude/api-credits-for-subscribers)).
3. **비용을 줄이는 순서:** 검토 에이전트를 Haiku로 내린다(품질 영향이 작다) → 테크 레이더 검색 횟수를 줄인다(검색은 1회 1센트이지만 결과가 입력 토큰으로 쌓인다) → 그다음에 제안서와 논문 모델을 바꿀지 검토한다.
4. **로컬 GPU 자체 운영은 비용 면에서 이득이 없다.** 월 약 13만 원(감가상각 위주)으로 권장 구성 API 비용의 약 4배다. 기밀 데이터를 외부로 보낼 수 없을 때만 쓸 이유가 있다.

## 사용자 PC에서 드는 비용 (API 외)
- Claude Code CLI: 무료 (구독 또는 API 사용료만 발생)
- 상시 실행 PC 전기료: cron 실행 시간만 켜져 있으면 되므로 무시할 수준
- Node.js 18+, Python 3.10+: 무료
