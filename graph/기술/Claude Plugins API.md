---
type: 기술
aliases: [Plugins API]
status: Trial
updated: 2026-12-20
sources:
  - outputs/tech-radar/2026-12-19_weekly.md
---
# Claude Plugins API

12/14 베타가 끝나 정식이 된 플러그인 API다. `anthropic-version` 헤더는 필수이고, `content_scan.reason` 값이 하이픈에서 언더스코어로 바뀌었다. 코드에서 이 값을 비교하면 깨진다.

## 관계
- 연결: [[MCP]], [[에이전트 프레임워크]]
- 사용처: [[에이전트 스택 업그레이드 점검 제안]]

## 메모
- 2026-12-19 테크 레이더: 12/18 조직 소유 플러그인의 git 동기화 업데이트가 콘텐츠 스캔 완료까지 대기한다. 1차 출처(벤더 자체 문서) ([출처](outputs/tech-radar/2026-12-19_weekly.md))
