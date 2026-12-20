---
type: 프로젝트
aliases: [제조 RAG PoC, 품질문서 검색 PoC]
updated: 2026-12-20
sources:
  - knowledge/samples/sample_rfp_manufacturing.md
  - outputs/proposals/2026-12-19_A사_품질문서AI검색PoC.md
  - outputs/proposals/2026-12-19_A사_품질문서AI검색PoC.review.md
  - outputs/blog/2026-12-20_사내문서AI검색PoC_10주.md
---
# 제조 품질문서 AI검색 PoC

가상 제조사 RFP에 대한 10주 PoC 제안이다. 사내망 안에서 동작하는 권한 인식형 RAG로 품질·설비 문서를 검색·요약한다. 실제 수행 프로젝트가 아니라 샘플이다.

## 관계
- 산업: [[제조-품질관리]], [[MES·PLM 연동]]
- 사용 기술: [[RAG]], [[하이브리드 검색]], [[권한 필터링]], [[근거 인용 답변]], [[문서 파싱]], [[구조 기반 청킹]], [[리랭킹]], [[SSO 연동]], [[온프레미스 LLM 배포]]
- 관련 규제: [[AI 기본법]], [[개인정보보호법]]
- 논문화: [[제조 품질문서 RAG 논문 계획]]
- 배울 것: [[PoC 게이트 설계]], [[평가셋 구축]]

## 메모
- 2026-12-19 제안서 v0.1: 가격·인력·수행 역량이 빈칸이라 제출 불가. 사용자가 직접 채워야 한다 ([출처](outputs/proposals/2026-12-19_A사_품질문서AI검색PoC.md))
- 2026-12-19 검토: 치명적 문제 4개(가격·인력·역량 공백, 시범 사용이 보안 테스트보다 앞섬, 통과 기준 없음, 근거 없는 인과 주장) ([출처](outputs/proposals/2026-12-19_A사_품질문서AI검색PoC.review.md))
- 2026-12-20 블로그: 이 계획을 가상 사례 기반 설계안으로 일반화해 소개 ([출처](outputs/blog/2026-12-20_사내문서AI검색PoC_10주.md))
- RFP 요구 4가지: 사내망 동작, 근거 인용, 권한 통제(SSO), 확산 판단과 연동 계획 ([출처](knowledge/samples/sample_rfp_manufacturing.md))
