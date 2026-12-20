---
type: 학습
aliases: [OTel 트레이싱 실습, LLM·MCP 호출 트레이싱]
updated: 2026-12-20
sources:
  - outputs/tech-radar/2026-12-19_weekly.md
  - knowledge/radar_focus.md
---
# LLM 관측성 구성

이번 주 학습 추천 1개다. 로컬 OTel Collector와 Grafana(또는 Jaeger)를 띄워 MCP 서버까지 `traceparent`가 전파되는지 확인한다. 약 4~6시간(작성자 추정).

## 관계
- 배울 기술: [[OpenTelemetry]], [[MCP 요청 트레이싱]]
- 활용: [[에이전트 관측성·감사 체계 PoC 제안]]

## 메모
- 2026-12-19 테크 레이더: 재사용 범위가 가장 넓고 1차 출처로 확인돼 선정 ([출처](outputs/tech-radar/2026-12-19_weekly.md))
- 관측성은 LLMOps 관심 분야 ([출처](knowledge/radar_focus.md))
