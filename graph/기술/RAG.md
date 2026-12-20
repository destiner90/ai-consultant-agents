---
type: 기술
aliases: [검색 증강 생성, Retrieval-Augmented Generation]
status: Trial
updated: 2026-12-20
sources:
  - outputs/proposals/2026-12-19_A사_품질문서AI검색PoC.md
  - outputs/tech-radar/2026-12-19_weekly.md
  - knowledge/radar_focus.md
---
# RAG

사내 문서를 검색해 그 내용을 근거로 LLM이 답변을 만드는 방식이다. 기업 문서 RAG는 관심 분야 2순위이고, 제조 PoC 제안의 중심 기술이다.

## 관계
- 사용처: [[제조 품질문서 AI검색 PoC]]
- 함께 쓰는 기술: [[하이브리드 검색]], [[권한 필터링]], [[근거 인용 답변]], [[문서 파싱]], [[구조 기반 청킹]], [[리랭킹]]
- 배포 환경: [[온프레미스 LLM 배포]]
- 산업: [[제조-품질관리]]
- 관련 규제: [[AI 기본법]], [[개인정보보호법]]
- 논문화: [[제조 품질문서 RAG 논문 계획]]
- 배울 것: [[평가셋 구축]]

## 메모
- 2026-12-19 제안서: 수집·정제 → 색인 → 질의 처리(권한 필터) → 화면 → 운영·감사 5단 구성 ([출처](outputs/proposals/2026-12-19_A사_품질문서AI검색PoC.md))
- 2026-12-19 테크 레이더: 12월 RAG·벡터DB 신규 릴리스는 확인 못 함. 유지 학습 대상 ([출처](outputs/tech-radar/2026-12-19_weekly.md))
- 관심 분야로 지정됨(한국어, HWP·스캔 PDF 파싱 포함) ([출처](knowledge/radar_focus.md))
