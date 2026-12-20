---
title: "RAG vs GraphRAG vs 에이전틱 RAG: 질문 유형으로 고르는 가이드 (2026)"
description: "하이브리드 검색, GraphRAG, 에이전틱 RAG를 질문 유형별로 비교하고 라우터로 묶는 순서를 논문 3편과 PoC 설계 기준으로 정리했습니다."
tags: [RAG, GraphRAG, AgenticRAG, 하이브리드검색, LLM]
series: "AI 에이전트 실무"
slug: rag-evolution-hybrid-graph-agentic-router
keywords: [agentic RAG vs RAG, GraphRAG vs RAG, 에이전틱 RAG 뜻, RAG 종류 비교, hybrid search reranker 기업 RAG]
sources:
  - https://arxiv.org/abs/2005.11401
  - https://arxiv.org/abs/2404.16130
  - https://arxiv.org/abs/2604.09666
  - https://arxiv.org/abs/2606.25656
---

> **TL;DR** — 기업 문서 RAG는 하이브리드 검색(BM25+벡터)과 리랭커를 먼저 만들고, 그 방식으로 답하지 못하는 질문 유형이 확인될 때만 GraphRAG나 에이전틱 RAG를 붙이는 것이 안전합니다. 세 방식을 질문 유형별로 나누는 라우터를 두면 한 시스템 안에서 함께 쓸 수 있습니다. 2026년 논문들은 "GraphRAG가 필요 없어졌다"도, "항상 필요하다"도 아닌 "질문 유형에 따라 다르다"로 모입니다.

> **EN summary** — This post explains how to choose between basic RAG, hybrid search with a reranker, GraphRAG, and agentic RAG for enterprise documents. Start with hybrid search and a reranker, then add a graph index or an agentic retrieval loop only for the question types that still fail. Recent papers (arXiv 2604.09666 and 2606.25656) report that agentic search narrows the gap to GraphRAG, while GraphRAG still helps on multi-hop reasoning. A small question-type router lets one system use all three.

![RAG 4단계를 필요할 때만 한 칸씩 올리는 흐름 / Four RAG stages, climbed one step at a time](images/rag-evolution-hybrid-graph-agentic-router/fig1.png)

## 이 글에서 다루는 것
- 기본 RAG의 한계와 하이브리드 검색+리랭커를 먼저 하는 이유
- GraphRAG와 에이전틱 RAG(Agentic RAG)가 각각 무엇을 더하는지
- 질문 유형별 라우터 설계와 적용 순서

대상 독자는 사내 문서 RAG를 만들고 있거나, 고도화 여부를 판단해야 하는 개발자와 PM입니다. 이 글의 수치는 모두 논문 초록과 공개 목록에서 확인한 것이고, 제가 새로 측정한 값은 없습니다.

## 기본 RAG는 어디서 한계가 나타나나요?

기본 RAG는 질문과 비슷한 문서 조각을 벡터로 찾아 LLM에 넣는 방식입니다. 한 번 검색하고 한 번 생성하므로, 필요한 근거가 여러 군데 흩어져 있거나 질문이 문서 전체를 아우를 때 약합니다.

검색 증강 생성(RAG, Retrieval-Augmented Generation)은 2020년 Lewis 등이 제안했습니다. 이 논문의 구성은 생성기로 BART, 검색기로 DPR을 쓰고 위키백과 벡터 색인을 붙인 형태이며, 색인을 바꾸면 생성기를 다시 학습하지 않고도 지식을 갱신할 수 있다고 보고했습니다 ([arXiv 2005.11401](https://arxiv.org/abs/2005.11401)). 즉 출발점은 "단일 질문 + 단일 검색"입니다.

한계는 두 부류로 나뉩니다.
1. 검색 품질 문제: 품번, 사내 약어, 한/영 혼용 질의에서 의미 검색만으로는 누락이 생깁니다.
2. 구조 문제: "이 데이터셋의 주요 주제는?" 같은 전체 질문은 검색이 아니라 요약 과제에 가깝습니다. Microsoft 연구진은 기본 RAG가 코퍼스 전체에 대한 질문에 실패한다고 지적했습니다 ([arXiv 2404.16130](https://arxiv.org/abs/2404.16130)).

첫째는 검색을 고치면 되고, 둘째는 구조를 바꿔야 합니다. 이 구분이 이 글의 기준입니다.

## 하이브리드 검색과 리랭커를 왜 먼저 하나요?

하이브리드 검색(Hybrid Search)은 키워드(BM25) 검색과 벡터 검색을 합치는 방식이고, 리랭커(Reranker)는 후보를 다시 정렬해 상위 근거의 질을 높이는 단계입니다. 구현이 단순하고 실패 원인을 추적하기 쉬워서 첫 단계로 적합합니다.

제가 정리한 제조 품질문서 PoC 제안서(2026-12-19, 설계 단계이고 실측 결과는 아직 없습니다)에서도 이 순서를 택했습니다. 다국어 임베딩 색인과 BM25 색인을 함께 두고, 청크마다 접근 권한(ACL) 태그를 달고, 검색 단계에서 권한 필터를 적용한 뒤 리랭킹하고 답변을 생성합니다. 권한 없는 문서는 LLM 입력에 아예 들어가지 않게 하려는 구조입니다. 한/영 혼용과 사내 약어로 인한 검색 누락 위험의 대응책이 하이브리드 검색이었습니다.

같은 제안서를 검토한 기록에는 "임베딩·리랭커·벡터DB 후보가 하나도 없다"는 지적이 남아 있습니다. 단계 이름만 정하고 모델을 고르지 않으면 이 단계의 효과를 아직 말할 수 없다는 뜻입니다. 그래서 이 글도 하이브리드의 성능 수치는 싣지 않습니다.

## GraphRAG는 언제 효과가 있나요?

GraphRAG는 문서에서 엔티티 지식그래프를 만들고 관련 엔티티 묶음(커뮤니티)의 요약을 미리 생성해 두었다가, 질문 때 그 요약들로 부분 답을 만들어 합치는 방식입니다. 관계를 따라가야 하거나 코퍼스 전체를 훑어야 하는 질문에 맞습니다.

Microsoft 논문은 약 100만 토큰 규모 데이터셋의 전체 이해(global sensemaking) 질문에서 기본 RAG보다 답변의 포괄성(comprehensiveness)과 다양성(diversity)이 크게 좋아졌다고 보고했습니다 ([arXiv 2404.16130](https://arxiv.org/abs/2404.16130)). 대가는 색인 단계의 비용입니다. 그래프와 요약을 LLM으로 미리 만들어야 하기 때문입니다.

## 에이전틱 RAG는 무엇을 더하나요?

에이전틱 RAG는 검색을 한 번에 끝내지 않고 에이전트가 검색어를 바꾸며 반복 검색하고 멈출 때를 스스로 정하는 방식입니다. 색인을 다시 만들지 않고 질문 시점의 추론으로 부족한 구조를 메우려는 접근입니다.

2026년 4월 논문 "Do We Still Need GraphRAG?"는 이 질문을 직접 다뤘습니다. 기본 dense RAG와 대표적인 GraphRAG 5종을 같은 LLM과 검색 예산으로 비교하는 RAGSearch 벤치마크에서, 에이전틱 검색이 dense RAG를 크게 끌어올려 GraphRAG와의 격차를 좁혔고 강화학습 기반 설정에서 특히 그랬다고 보고합니다. 반면 복잡한 다단계 추론에서는 GraphRAG가 여전히 유리했고, 오프라인 비용을 나눠서 계산하면 더 안정적으로 동작했습니다 ([arXiv 2604.09666](https://arxiv.org/abs/2604.09666)).

2026년 6월 논문 "Is GraphRAG Needed?"(AWS·Cisco 저자, GEM 2026 워크숍)는 기본 RAG, GraphRAG, 모듈형 RAG, 에이전틱 RAG를 9가지 시나리오로 비교했습니다. 검색을 늘려도 생성 품질이 비례해서 오르지 않는 "검색-생성 격차"가 있어, 검색 지표만 보면 고급 방식의 이점이 과대평가될 수 있다고 합니다. GraphRAG와 에이전틱 RAG의 컨텍스트 과부하를 줄이는 방법으로 토큰 사용을 19~53% 줄였다고도 보고합니다 ([arXiv 2606.25656](https://arxiv.org/abs/2606.25656)).

주의: 위 두 논문은 본문이 아니라 초록과 목록 정보 수준으로만 확인했습니다. 실험 조건과 세부 수치는 원문에서 확인한 뒤 인용하세요.

## 세 방식은 어떻게 비교되나요?

![하이브리드, GraphRAG, 에이전틱 RAG의 강한 질문·비용·디버깅 비교 / Comparison of hybrid, GraphRAG and agentic RAG](images/rag-evolution-hybrid-graph-agentic-router/fig3.png)

| 구분 | 하이브리드 + 리랭커 | GraphRAG | 에이전틱 RAG |
|---|---|---|---|
| 강한 질문 | 정확 일치, 단일 근거 | 다단계 추론, 전체 질문 | 여러 번 검색해야 하는 질문 |
| 추가 비용이 생기는 때 | 질문 때 리랭커 호출 | 색인 때 그래프·요약 생성 | 질문 때 LLM 호출 증가 |
| 디버깅 | 비교적 쉬움 | 그래프 품질에 의존 | 경로가 매번 달라 어려움 |

강한 질문 열은 위 논문들의 결과를 요약한 것이고, 디버깅 열은 제 판단입니다. 어느 방식이 항상 이긴다는 결과는 아닙니다.

## 질문 유형별 라우터는 어떻게 설계하나요?

라우터(router)는 질문을 먼저 유형으로 분류하고, 유형에 맞는 검색 경로로 보내는 앞단입니다. 권한 필터는 라우터 뒤 모든 경로에 똑같이 적용되어야 합니다. 경로마다 권한 처리가 다르면 가장 약한 경로가 보안의 구멍이 됩니다.

![질문 유형을 분류해 세 경로로 보내는 라우팅 흐름도 / Routing flow that classifies a question and sends it to one of three paths](images/rag-evolution-hybrid-graph-agentic-router/fig2.png)

설계 제안은 다음 순서입니다. 아래는 제가 정리한 설계안이고 실측으로 검증한 것이 아닙니다.

1. 하이브리드 + 리랭커로 전체 질문을 받는다.
2. 평가 질문을 유형별로 나눠 실패한 유형을 센다.
3. 관계·다단계 질문이 많이 실패하면 해당 문서군에만 그래프 색인을 만든다.
4. 단일 검색으로 부족한 모호한 질문은 에이전틱 경로로 보내고, 반복 횟수 상한을 둔다.
5. 라우터 분류 자체를 평가셋에 넣어 오분류율을 본다.

## 삽질 기록 / 주의할 점
- 단계 이름만 정하고 모델을 고르지 않은 설계서는 검토에서 바로 지적받습니다. 임베딩, 리랭커, 벡터DB 후보를 적어 두세요.
- 에이전틱 경로는 호출 수가 늘어 지연과 비용이 질문마다 달라집니다. 반복 상한과 토큰 예산을 먼저 정하세요.
- "문서 몇 개 이상이면 GraphRAG" 같은 기준은 블로그 의견일 뿐 논문 근거가 아닙니다. 이 글에서도 쓰지 않았습니다.
- 벤더 글은 자사 제품에 유리한 결론을 낼 수 있어서 논문 원문과 대조해야 합니다.

## 정리
- 첫 단계는 하이브리드 검색과 리랭커, 권한 필터는 모든 경로 앞에 둔다.
- GraphRAG는 다단계·전체 질문에, 에이전틱 RAG는 반복 검색이 필요한 질문에 쓴다.
- 라우터로 묶되, 실패한 질문 유형이 확인된 뒤에 한 칸씩 올린다.

## 자주 묻는 질문(FAQ)

### 에이전틱 RAG가 GraphRAG를 대체하나요?
아니요. 2026년 4월 논문은 에이전틱 검색이 격차를 좁히지만 다단계 추론에서는 GraphRAG가 유리하다고 보고했습니다. 대체가 아니라 질문 유형에 따른 선택입니다.

### GraphRAG는 기본 RAG보다 비용이 얼마나 더 드나요?
이 글에서는 수치를 제시하지 못합니다. 색인 때 그래프와 요약을 LLM으로 생성하는 비용이 추가된다는 점만 논문에서 확인했습니다. 문서군 하나로 작게 시험해 보는 것이 좋습니다.

### 리랭커는 꼭 필요한가요?
이 글의 근거 논문들은 리랭커 효과를 직접 측정하지 않았습니다. 제 PoC 설계에서는 후보 정렬 단계로 넣었고, 효과는 평가셋으로 확인할 계획입니다.

### Is agentic RAG better than GraphRAG?
Not in general. A 2026 benchmark paper (arXiv 2604.09666) reports that agentic search narrows the gap to GraphRAG, but GraphRAG stays ahead on complex multi-hop reasoning. Pick by question type, and start from hybrid search plus a reranker.

## 참고 자료
- Lewis et al., Retrieval-Augmented Generation for Knowledge-Intensive NLP Tasks (2020): https://arxiv.org/abs/2005.11401
- Edge et al., From Local to Global: A Graph RAG Approach to Query-Focused Summarization: https://arxiv.org/abs/2404.16130
- Fan et al., Do We Still Need GraphRAG? (2026-04): https://arxiv.org/abs/2604.09666
- Chen et al., Is GraphRAG Needed? (2026-06): https://arxiv.org/abs/2606.25656

---
*기업 문서 RAG와 온프레미스 LLM 도입을 지원하는 AI 컨설턴트/FDE의 정리입니다. 2026년 12월 20일 기준.*
