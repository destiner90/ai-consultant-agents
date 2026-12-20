---
type: 기술
aliases: [사내망 LLM, 국내 리전 배포, 데이터 반출 통제]
status: Assess
updated: 2026-12-20
sources:
  - knowledge/samples/sample_rfp_manufacturing.md
  - outputs/proposals/2026-12-19_A사_품질문서AI검색PoC.review.md
  - knowledge/radar_focus.md
---
# 온프레미스 LLM 배포

LLM·임베딩·벡터DB를 사내망 또는 국내 리전 전용 환경에 두고 문서 반출을 막는 구성이다. 제조·금융·공공 고객에게 반복되는 요구다.

## 관계
- 상위 개념: [[RAG]]
- 사용처: [[제조 품질문서 AI검색 PoC]]
- 함께 쓰는 기술: [[SSO 연동]], [[권한 필터링]]
- 관련 규제: [[개인정보보호법]]
- 배울 것: [[벤더 벤치마크 자체 검증]]

## 메모
- 2026-12-19 RFP: 사내망(온프레미스 또는 국내 리전 클라우드)에서 동작하고 문서 반출 금지 ([출처](knowledge/samples/sample_rfp_manufacturing.md))
- 2026-12-19 검토: GPU 사양, 동시 사용자 수 같은 용량 산정과 오픈웨이트 모델 라이선스 검토가 빠져 있다 ([출처](outputs/proposals/2026-12-19_A사_품질문서AI검색PoC.review.md))
- 관심 분야로 지정됨(온프레미스·국내 리전 배포, 데이터 반출 통제) ([출처](knowledge/radar_focus.md))
