---
title: "에이전트 메모리 4종류 정리: 단기·의미·에피소드·절차 기억 설계 (2026)"
description: "AI 에이전트 메모리를 단기/장기와 의미·에피소드·절차 기억으로 나누고, 무엇을 어디에 저장할지 도식과 표로 정리했습니다."
tags: [AI에이전트, 에이전트메모리, LLM, LangGraph, Mem0]
series: "AI 에이전트 실무"
slug: agent-memory-types-diagram
keywords: [에이전트 메모리 구조, AI agent memory types, episodic semantic procedural memory agent, long-term memory LLM agent]
sources:
  - https://docs.langchain.com/oss/python/concepts/memory
  - https://arxiv.org/abs/2309.02427
  - https://arxiv.org/abs/2504.19413
  - https://pypi.org/project/mem0ai/
---

> **TL;DR** — 에이전트 메모리는 두 축으로 나누면 쉽다. 범위로는 한 대화 안의 단기 메모리와 세션을 넘는 장기 메모리, 내용으로는 사실(의미), 경험(에피소드), 지침(절차)이다. 먼저 단기 메모리를 안정시키고, 필요가 확인된 종류만 장기 메모리로 하나씩 붙이는 편이 안전하다.

> **EN summary** — This post explains AI agent memory using two axes: scope (short-term within a thread vs. long-term across sessions) and content (semantic facts, episodic experiences, procedural instructions). It maps each type to a typical implementation, such as a user profile, few-shot examples, or a system prompt. It also covers what to store, what to drop, and how to handle deletion requests. The main takeaway: stabilize short-term memory first, then add one long-term type at a time.

![에이전트 메모리는 단기/장기 범위 위에 의미·에피소드·절차 세 종류가 놓인다 / Agent memory: three content types sit on top of short-term and long-term scope](images/agent-memory-types-diagram/fig1.png)

## 이 글에서 다루는 것
- 에이전트 메모리(agent memory)의 두 가지 분류 축과 네 가지 용어
- 유형별 저장 위치·구현 방식·주의점 비교
- 무엇을 저장하고 지울지, 어떤 순서로 도입할지

대상 독자는 상담 챗봇이나 업무 에이전트에 세션 간 기억을 넣으려는 개발자다. 특정 메모리 라이브러리의 성능 비교는 이 글의 범위가 아니다. 직접 측정하지 않았기 때문이다.

## 에이전트에서 "메모리"는 무엇인가요?

에이전트 메모리는 에이전트가 이전 상호작용에서 얻은 정보를 이후 판단에 다시 쓰게 해 주는 저장과 불러오기 구조다. 모델 자체는 호출마다 상태가 없으므로, 기억처럼 보이는 동작은 대부분 "무엇을 저장했다가 다음 프롬프트에 넣을지"의 설계 문제다.

학술 쪽에서는 CoALA(Cognitive Architectures for Language Agents) 논문이 언어 에이전트를 정보 저장, 행동 공간, 의사결정 절차 세 축으로 정리하고, 저장을 작업 기억(working memory)과 장기 기억(long-term memory)으로 나눈다([arXiv 2309.02427](https://arxiv.org/abs/2309.02427)). 이 글의 단기/장기 구분은 같은 발상이다.

## 메모리 유형 4가지는 어떻게 다른가요?

범위로는 단기와 장기, 내용으로는 의미·에피소드·절차 세 종류가 있다. 단기 메모리는 한 스레드의 대화 이력이고, 장기 메모리는 세션을 넘어 유지되는 저장소다. 의미·에피소드·절차는 장기 메모리에 담는 내용의 종류다.

LangChain 문서는 이 구분을 다음처럼 정리한다([LangChain Memory concepts](https://docs.langchain.com/oss/python/concepts/memory)).

- **단기 메모리(short-term)**: 스레드 범위의 메모리. 한 세션 안의 메시지 이력을 유지하며, LangGraph에서는 에이전트 상태의 일부로 관리한다.
- **장기 메모리(long-term)**: 사용자나 애플리케이션 단위의 데이터를 세션을 넘어 저장하고, 여러 대화 스레드가 공유한다.
- **의미 기억(semantic memory)**: 사실과 지식을 담는다. 에이전트에서는 사용자에 대한 사실이 해당한다.
- **에피소드 기억(episodic memory)**: 경험을 담는다. 에이전트에서는 과거에 에이전트가 한 행동이다. 실제로는 과거 사례를 few-shot 예시로 프롬프트에 넣는 방식으로 자주 구현된다.
- **절차 기억(procedural memory)**: 지침을 담는다. 에이전트에서는 모델 가중치, 에이전트 코드, 프롬프트의 조합이며, 실무에서는 프롬프트를 고치는 일이 가중치나 코드를 바꾸는 일보다 흔하다.

여기서 의미 기억(semantic memory)은 심리학 용어로, 의미 기반 검색(semantic search)과는 다른 말이다. 문서도 이 점을 따로 짚는다. 용어가 겹쳐서 팀 회의에서 자주 섞이는 부분이다.

![의미·에피소드·절차 기억을 담는 것, 예시, 구현, 주의점으로 비교한 표 / Table comparing semantic, episodic and procedural memory](images/agent-memory-types-diagram/fig2.png)

| 구분 | 담는 것 | 에이전트 예 | 수명 |
|---|---|---|---|
| 단기 | 현재 대화 이력 | 이번 스레드의 메시지 | 스레드 동안 |
| 의미 | 사실·지식 | 사용자 프로필 | 세션을 넘어 |
| 에피소드 | 경험·과거 행동 | 성공한 작업 사례 | 세션을 넘어 |
| 절차 | 지침·규칙 | 시스템 프롬프트 | 세션을 넘어 |

표의 앞 세 열은 위 LangChain 문서의 분류를 정리한 것이다. 그림의 "주의점" 행은 글쓴이의 정리이며 문서의 주장이 아니다.

## 컨텍스트 윈도우와 장기 저장소는 어떻게 나누나요?

기본 원칙은 컨텍스트 윈도우에는 지금 판단에 필요한 것만 넣고, 나머지는 외부 저장소에 두었다가 필요할 때 불러오는 것이다. 윈도우는 매 호출마다 다시 채워지는 작업 공간이고, 장기 메모리는 그 공간에 넣을 후보를 쌓아 두는 창고다.

이 말은 장기 메모리가 곧 "검색 단계"를 포함한다는 뜻이다. 저장한 사실이 많아질수록 무엇을 꺼낼지 고르는 문제가 생긴다. LangChain 문서도 장기 메모리에 정답 설계가 없다고 설명하며, 프로필 하나로 관리하는 방식과 문서 컬렉션으로 쌓는 방식 사이에 장단점이 있다고 한다. 컬렉션은 모델에 전체 맥락을 주기 어려워질 수 있다.

## 무엇을 저장하고 무엇을 버려야 하나요?

저장 기준은 "다음 세션에서 답이 달라지는 정보인가"다. 그렇지 않으면 저장하지 않는 쪽이 낫다. 저장은 비용이고, 틀린 기억은 이후 모든 답에 영향을 주는 오류로 남는다. 아래는 글쓴이의 설계 의견이다.

1. **저장**: 반복해서 쓰이는 사용자 선호, 확정된 업무 규칙, 검증을 거친 성공 사례
2. **임시 보관**: 이번 작업에만 필요한 중간 결과는 단기 메모리에만 둔다
3. **버림**: 추측으로 만든 요약, 사용자가 정정한 이전 내용, 목적이 끝난 개인 정보

개인정보는 특히 주의가 필요하다. 사용자 사실을 의미 기억에 쌓으면 그 저장소는 개인정보 처리 대상이 된다. 삭제 요청이 오면 어느 저장소의 어느 항목을 지울지 찾을 수 있어야 하므로, 항목마다 사용자 식별자와 출처 대화를 함께 저장하도록 처음부터 설계하는 편이 낫다. 국내 법령상 의무의 세부 내용은 이 글에서 다루지 않는다. 적용 여부는 법무 담당자와 확인해야 한다.

## 메모리 라이브러리의 성능 수치는 어떻게 읽나요?

수치는 비교 대상과 평가 방식을 함께 읽어야 한다. Mem0 논문(Mem0: Building Production-Ready AI Agents with Scalable Long-Term Memory, 2025년 4월 제출)은 LOCOMO 벤치마크에서 OpenAI 메모리 대비 LLM-as-a-Judge 지표로 26% 상대 개선을 보고한다. 같은 논문은 전체 컨텍스트 방식과 비교해 p95 지연이 91% 낮고 토큰 비용이 90% 넘게 줄었다고 한다([arXiv 2504.19413](https://arxiv.org/abs/2504.19413), [PyPI mem0ai](https://pypi.org/project/mem0ai/)).

주의할 점이 두 가지다. 첫째, 26%와 91%는 비교 대상이 다르다. 앞의 것은 OpenAI 메모리, 뒤의 것은 전체 컨텍스트 방식이다. 둘째, 이 논문은 해당 라이브러리를 만든 쪽이 쓴 것이다. 그래서 이 글은 수치를 "논문이 보고한 값"으로만 소개하고, 우리 데이터에서도 같은 결과가 나온다고 말하지 않는다. 도입 전에는 자기 업무 질문 세트로 직접 비교해야 한다.

## 어떤 순서로 도입하나요?

도입은 단기 → 의미 → 절차 → 에피소드 순으로 하는 것을 권한다. 이 순서는 글쓴이의 의견이며 공식 권고가 아니다. 기준은 "틀렸을 때 고치기 쉬운 것부터"다.

![단기, 의미, 절차, 에피소드 순서의 메모리 도입 흐름도 / Flow diagram of memory adoption order](images/agent-memory-types-diagram/fig3.png)

1. **단기**: 스레드 이력이 길어졌을 때의 처리(요약, 잘라내기)부터 정한다.
2. **의미**: 사용자 사실을 몇 개 항목으로 제한해 저장한다. 확인하기 쉽고 삭제도 쉽다.
3. **절차**: 프롬프트나 규칙을 고치는 절차(검토, 이력 관리)를 만든다.
4. **에피소드**: 검증된 사례만 예시로 쓴다. 잘못 고른 예시는 에이전트의 행동 전체를 한쪽으로 기울일 수 있다.

단계마다 "무엇을 저장하나, 누가 지울 수 있나, 틀렸을 때 어떻게 고치나" 세 가지를 먼저 정한다.

## 정리
- 메모리는 범위(단기/장기)와 내용(의미/에피소드/절차) 두 축으로 나누면 설계 대화가 쉬워진다.
- 저장 기준은 "다음 세션의 답이 달라지는가"이며, 삭제와 정정 경로를 저장과 함께 설계한다.
- 라이브러리 수치는 비교 대상과 작성 주체를 확인하고, 자기 데이터로 다시 재야 한다.

## 자주 묻는 질문(FAQ)

### 단기 메모리와 컨텍스트 윈도우는 같은 건가요?
같지 않다. 단기 메모리는 한 스레드의 대화 이력을 상태로 관리하는 구조이고, 컨텍스트 윈도우는 모델이 한 번에 읽는 입력 범위다. 이력이 길어지면 그중 일부만 윈도우에 넣게 되므로 둘 사이에 선택 단계가 생긴다.

### 의미 기억과 시맨틱 검색은 같은가요?
다르다. 의미 기억은 사실을 저장하는 메모리의 종류이고, 시맨틱 검색은 의미가 비슷한 것을 찾는 검색 방법이다. 의미 기억을 시맨틱 검색으로 꺼낼 수는 있지만 서로 다른 개념이다.

### 처음부터 에피소드 기억까지 다 만들어야 하나요?
그럴 필요 없다. 필요가 확인된 종류부터 붙이는 편이 안전하다. 대부분의 상담형 에이전트는 단기 메모리와 소수의 사용자 사실만으로 시작할 수 있다.

### What is the difference between episodic and semantic memory in AI agents?
Semantic memory stores facts, such as a user's preferred language, while episodic memory stores experiences, such as past agent actions. In practice, episodic memory is often implemented by putting past successful cases into the prompt as few-shot examples (per the LangChain docs).

## 참고 자료
- [LangChain Docs: Memory concepts](https://docs.langchain.com/oss/python/concepts/memory)
- [Sumers et al., Cognitive Architectures for Language Agents (CoALA), arXiv 2309.02427](https://arxiv.org/abs/2309.02427)
- [Chhikara et al., Mem0, arXiv 2504.19413](https://arxiv.org/abs/2504.19413)
- [mem0ai on PyPI](https://pypi.org/project/mem0ai/)

---
*AI 컨설턴트로 고객사 현장에 투입되어 에이전트와 RAG 도입을 돕고 있습니다. 이 글은 공개 문서와 논문을 기준으로 정리했고, 도입 순서는 저의 설계 의견입니다.*
