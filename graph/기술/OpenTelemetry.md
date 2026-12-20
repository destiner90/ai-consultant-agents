---
type: 기술
aliases: [OTel, 오픈텔레메트리]
status: Adopt
updated: 2026-12-20
sources:
  - outputs/tech-radar/2026-12-19_weekly.md
  - outputs/blog/2026-12-20_사내문서AI검색PoC_10주.md
  - knowledge/radar_focus.md
---
# OpenTelemetry

트레이스·메트릭을 표준 방식으로 내보내는 관측성 표준이다. Claude 플랫폼의 OTel export가 12/16 베타를 종료해, LLM·MCP 호출을 기존 APM에 붙이기 쉬워졌다.

## 관계
- 함께 쓰는 기술: [[MCP 요청 트레이싱]], [[비용 태그 분해]], [[MCP]]
- 사용처: [[에이전트 관측성·감사 체계 PoC 제안]]
- 배울 것: [[LLM 관측성 구성]]
- 연결: [[권한 필터링]] (권한 문제가 생겼을 때 원인 추적)
- 산업: [[금융·공공 감사 대응]]

## 메모
- 2026-12-19 테크 레이더: 12/16 베타 종료, 헤더 불필요. Adopt 후보. 1차 출처 확인(벤더 자체 문서) ([출처](outputs/tech-radar/2026-12-19_weekly.md))
- 2026-12-20 블로그: 블로그 본문은 "GA"가 아니라 원문대로 "베타 종료"로 표기했다 ([출처](outputs/blog/2026-12-20_사내문서AI검색PoC_10주.md))
- LLMOps 관측성으로 관심 분야에 지정됨 ([출처](knowledge/radar_focus.md))
