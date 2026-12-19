---
name: academic-paper
description: 학회/저널 논문 투고 절차 - 투고처 선정 기준, 논문 유형별 구조, 인용 검증, 투고 전 체크리스트, 리뷰 대응(rebuttal) 형식. 논문을 기획·작성·투고·수정할 때 사용한다.
---

# 학회 논문 투고 가이드

## 1. 투고처 선정 기준
| 기준 | 확인 방법 |
|---|---|
| 주제 적합성 | CFP의 topics, 최근 2년 accepted papers |
| 논문 유형 | 연구 트랙 / 산업(Industry) 트랙 / 워크숍 / 데모 — 컨설팅 사례는 **Industry 트랙·워크숍**이 현실적 |
| 마감·형식 | 공식 CFP 페이지(마감, 페이지 수, 템플릿, 익명 심사 여부) |
| 평판 | 국외: 분야별 주요 학회(예: NLP는 ACL/EMNLP/NAACL Industry Track, 시스템은 MLSys 등). 국내: 한국정보과학회(KCC/KSC), 한국인공지능학회, 한국정보처리학회 등 |

후보는 실제 CFP 링크로 확인된 것만 제시한다.

## 2. 구조 (경험적/산업 논문)
1. Abstract (150~250단어): 문제, 방법, 핵심 결과(수치), 의의
2. Introduction: 동기 → 갭 → 기여 목록(불릿 2~3개) → 논문 구성
3. Related Work: 주제별 묶음, 우리와의 차이를 문장마다 명시
4. Problem Setting / Method
5. Experimental Setup: 데이터(비식별화 설명), 베이스라인, 지표, 구현 상세
6. Results & Analysis: 주 결과표, ablation, 오류 분석
7. Deployment Lessons (산업 트랙의 핵심): 현장 제약, 운영 이슈, 비용
8. Limitations, Ethics Statement
9. Conclusion

## 3. 인용 검증 규칙
- 모든 참고문헌은 DOI/arXiv/ACL Anthology/공식 프로시딩 링크로 존재 확인 후 BibTeX에 넣는다.
- 확인 못 한 인용은 넣지 않고 "후보(미확인)" 목록에만 둔다.

## 4. 투고 전 체크리스트
- [ ] 페이지 제한·템플릿·폰트 준수
- [ ] 익명화(저자, 소속, 고객사명, 자기 인용 표현)
- [ ] 모든 수치는 실험 로그와 일치(`\TODO` 남아 있지 않음)
- [ ] 재현성: 하이퍼파라미터, 데이터 통계, 코드 공개 여부
- [ ] Limitations·Ethics 절 존재
- [ ] 고객사 공개 승인(NDA) 확인
- [ ] 생성형 AI 사용 고지 정책 확인(학회별 규정)

## 5. Rebuttal 형식
리뷰어별로 `[R1-Q1] 지적 요약 → 답변 → 원고 수정 위치` 형식, 정중하고 근거 중심, 새 실험은 결과가 있을 때만 언급.
