---
type: 기술
aliases: [API 트레이싱 확대, MCP span]
status: Trial
updated: 2026-12-20
sources:
  - outputs/tech-radar/2026-12-19_weekly.md
  - outputs/blog/2026-12-20_사내문서AI검색PoC_10주.md
---
# MCP 요청 트레이싱

12/15부터 MCP 서버로 가는 `initialize`, `tools/list`, `tools/call`이 각각 span으로 기록되고, 서버가 받는 `traceparent`가 그 span을 참조한다. 에이전트 호출에서 도구 호출까지 한 trace로 묶는 기반이다.

## 관계
- 함께 쓰는 기술: [[OpenTelemetry]], [[MCP]], [[비용 태그 분해]]
- 사용처: [[에이전트 관측성·감사 체계 PoC 제안]]
- 배울 것: [[LLM 관측성 구성]]

## 메모
- 2026-12-19 테크 레이더: 12/16에는 advisor tool 호출과 Managed Agents compaction도 span이 추가됐다. 토큰 사용량 조회 쿼리는 수정이 필요할 수 있다 ([출처](outputs/tech-radar/2026-12-19_weekly.md))
- 2026-12-20 블로그: 질의에서 검색, 도구 호출까지 한 흐름으로 보이면 권한 문제의 원인을 찾기 쉽다고 서술 ([출처](outputs/blog/2026-12-20_사내문서AI검색PoC_10주.md))
