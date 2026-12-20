---
type: 기술
aliases: [P-384 인증서, TLS 1.3 필수화]
status: Adopt
updated: 2026-12-20
sources:
  - outputs/tech-radar/2026-12-19_weekly.md
  - outputs/blog/2026-12-20_사내문서AI검색PoC_10주.md
---
# TLS P-384 전환

12/18 Claude API 인증서가 P-384로 바뀌었다. TLS 1.2 클라이언트는 TLS 1.3 또는 P-384를 켜야 하고, 이후 TLS 1.3이 필수가 될 예정이다. 사내 프록시 환경 고객에게 바로 영향이 간다. 레이더 분류는 "조치 필요"다.

## 관계
- 사용처: [[에이전트 스택 업그레이드 점검 제안]]
- 연결: [[온프레미스 LLM 배포]] (사내 프록시, 외부 API 사용 구성)

## 메모
- 2026-12-19 테크 레이더: 인증서 pinning 중이면 점검. 1차 출처 ([출처](outputs/tech-radar/2026-12-19_weekly.md))
- 2026-12-20 블로그: TLS 1.2를 쓰는 사내 프록시는 점검 대상이라고 안내 ([출처](outputs/blog/2026-12-20_사내문서AI검색PoC_10주.md))
