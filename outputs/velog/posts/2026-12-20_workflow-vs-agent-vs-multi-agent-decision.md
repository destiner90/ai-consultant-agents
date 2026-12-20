---
title: "워크플로 vs 에이전트 vs 멀티 에이전트, 한 장의 결정 흐름도 (2026)"
description: "워크플로로 충분한지, 단일 에이전트가 필요한지, 멀티 에이전트로 넘어가야 하는지 Anthropic 공식 글 두 편을 기준으로 결정 흐름도와 비교표로 정리했습니다."
tags: [AI에이전트, 멀티에이전트, 워크플로, LLM, Claude]
series: "AI 에이전트 실무"
slug: workflow-vs-agent-vs-multi-agent-decision
keywords: [워크플로 vs 에이전트, single agent vs multi agent, orchestrator worker pattern, 멀티 에이전트 언제 쓰나, building effective agents]
sources:
  - https://www.anthropic.com/engineering/building-effective-agents
  - https://www.anthropic.com/engineering/multi-agent-research-system
  - https://platform.claude.com/docs/en/agents-and-tools/tool-use/overview
---

> **TL;DR** — 다음 단계를 코드가 정할 수 있으면 워크플로, 모델이 정해야 하면 단일 에이전트, 한 컨텍스트에 안 들어가거나 병렬화 이득이 큰 일이면 멀티 에이전트다. 기본값은 가장 단순한 쪽이고, 평가에서 실패 원인이 확인될 때만 한 단계씩 올라간다.

> **EN summary** — This post answers a question teams ask when they want to "build an agent": do you need a workflow, a single agent, or a multi-agent system? Following two Anthropic engineering articles, the rule is to start with the simplest option and move up only when evaluation shows why it fails. Anthropic reported that agents use about 4x and multi-agent systems about 15x the tokens of a chat, so the extra complexity has to buy something measurable.

![복잡도는 위로 올라갈 때만 산다: 순서를 미리 적을 수 있으면 워크플로, 아니면 단일 에이전트, 컨텍스트 과부하나 병렬 작업이 원인이면 멀티 에이전트 / Decision flow: workflow if steps are known, else single agent, multi-agent only when context overload or parallel work is the cause](images/workflow-vs-agent-vs-multi-agent-decision/fig1.png)

## 이 글에서 다루는 것
- 워크플로(workflow)와 에이전트(agent)를 가르는 기준 한 가지
- 단일 에이전트에서 멀티 에이전트(multi-agent system)로 넘어가는 신호
- 세 방식의 비용·적합 업무 비교표

대상 독자는 "에이전트 만들어 주세요"라는 요청을 받고 구조부터 정해야 하는 개발자와 컨설턴트다. 이 글은 직접 측정한 벤치마크가 아니라 공식 글을 근거로 한 판단 기준 정리다. 수치는 모두 출처 글의 것이다.

## 워크플로와 에이전트는 무엇이 다른가요?

차이는 다음 단계를 누가 정하느냐다. 워크플로는 LLM과 도구가 미리 정해진 코드 경로로 오케스트레이션되는 시스템이고, 에이전트는 LLM이 스스로 프로세스와 도구 사용을 동적으로 지휘하는 시스템이다. Anthropic은 2024년 12월 19일자 글 "Building effective agents"에서 이렇게 구분했다.

에이전트는 보통 환경 피드백을 받으며 도구를 쓰는 LLM의 루프다. 그래서 도구 설계와 문서가 성능을 크게 좌우한다. 도구 호출은 모델이 요청의 내용과 도구 설명을 보고 호출 여부를 정하고, 실제 실행은 내 애플리케이션(client tools) 또는 Anthropic 인프라(server tools)가 맡는 구조다. 근거는 [Tool use 공식 문서](https://platform.claude.com/docs/en/agents-and-tools/tool-use/overview)다.

## 워크플로로 충분한 문제는 어떤 것인가요?

정의가 분명하고 단계를 미리 적을 수 있는 작업은 워크플로가 맞다. 같은 글은 "가능한 가장 단순한 해법을 찾고, 필요할 때만 복잡도를 올리라"고 권한다. 에이전트는 지연과 비용이 더 들고 오류가 누적될 위험이 있다고 설명한다.

워크플로 패턴은 다섯 가지로 정리된다.

![워크플로 패턴 5가지와 에이전트 카드 정리 / Five workflow patterns and the autonomous agent as cards](images/workflow-vs-agent-vs-multi-agent-decision/fig3.png)

| 패턴 | 하는 일 | 적합한 경우 (원문 예시) |
|---|---|---|
| Prompt chaining | 작업을 순차 단계로 쪼개고 중간에 검사 | 깔끔하게 분해되는 작업. 문구 작성 후 번역 |
| Routing | 입력을 분류해 전문 경로로 보냄 | 범주가 뚜렷한 입력. 쉬운 질문은 작은 모델, 어려운 질문은 큰 모델 |
| Parallelization | 하위 작업을 동시에 돌리거나(sectioning) 같은 일을 여러 번 돌려 투표(voting) | 속도, 또는 여러 관점으로 신뢰도를 올릴 때 |
| Orchestrator-workers | 중앙 LLM이 작업을 즉석에서 쪼개 위임 | 하위 작업을 미리 예측할 수 없는 일. 여러 파일에 걸친 코드 수정 |
| Evaluator-optimizer | 한 LLM이 생성, 다른 LLM이 비평하며 반복 | 평가 기준이 분명하고 반복이 실제로 품질을 올릴 때 |

고객 요구가 "문서를 분류해서 담당 부서로 보내고 요약해 주세요"라면 Routing과 Prompt chaining 조합으로 풀리는 경우가 많다. 이 경우 에이전트는 과하다. 이 예시는 원문 패턴을 내 업무 유형에 맞춰 옮긴 해석이며, 원문에 있는 사례는 아니다.

## 단일 에이전트로 시작해야 하는 이유는 무엇인가요?

경로를 예측할 수 없는 열린 문제는 에이전트가 맞고, 그 첫 구조는 단일 에이전트(한 모델 + 도구 + 루프)로 충분하다. 단계 수를 미리 못 적는다는 것이 에이전트를 쓰는 이유이고, 멀티 에이전트는 그 위에 더 얹는 선택이다. 같은 글은 프레임워크도 조심하라고 한다. 시작은 빠르지만 프롬프트와 응답을 가릴 수 있고, 더 단순한 구성이면 충분한데 복잡도를 더하고 싶게 만든다는 것이다. 그래서 먼저 LLM API를 직접 쓰고, 프레임워크를 쓴다면 내부 코드를 이해하라고 권한다.

## 멀티 에이전트로 넘어가는 신호는 무엇인가요?

넘어갈 신호는 "병렬화 이득이 큰 일"과 "한 컨텍스트 윈도우를 넘는 정보"다. Anthropic이 2025년 6월 13일 공개한 멀티 에이전트 리서치 시스템 글은 이 두 경우에 멀티 에이전트가 잘 맞는다고 쓴다. 반대로 에이전트들이 같은 컨텍스트를 공유해야 하거나 서로 의존성이 많은 영역은 현재 잘 맞지 않는다고 했다. 코딩은 병렬화할 수 있는 일이 리서치보다 적다는 것이 그 글의 예시다.

멀티 에이전트의 대표 구조는 orchestrator-worker다. 리드 에이전트가 전체를 조율하고, 하위 에이전트가 위임받은 일을 병렬로 수행하며, 리드가 결과를 모아 최종 답을 만든다.

그 글이 보고한 수치는 다음과 같다. 모두 Anthropic의 내부 리서치 평가와 자사 시스템 기준이다.

- 토큰 사용량: 에이전트는 채팅의 약 4배, 멀티 에이전트는 약 15배
- 성능: 리드 Claude Opus 4 + 하위 Claude Sonnet 4 구성이 단일 에이전트 Claude Opus 4보다 내부 리서치 평가에서 90.2% 높았음

이 수치를 다른 업무에 그대로 적용하면 안 된다. 다른 도메인이나 모델에서는 달라질 수 있다. 90.2%는 리서치형 작업의 결과이고, 병렬화가 적은 업무까지 일반화할 수 없다.

## 세 방식을 한 표로 비교하면 어떻게 되나요?

![세 방식 비교표: 결정 주체, 적합한 일, 토큰 사용, 부적합한 일 / Comparison table of workflow, single agent and multi-agent](images/workflow-vs-agent-vs-multi-agent-decision/fig2.png)

핵심 비교 기준은 네 가지다. 다음 단계를 정하는 주체, 잘 맞는 일, 토큰 비용, 잘 안 맞는 일이다. 워크플로는 예측 가능하고 싸다는 점이 장점이지만, 토큰 배수에 대한 공식 보고는 위 두 글에 없어서 표에 "보고 없음"으로 적었다.

## 고객 요구를 이 흐름도에 넣는 순서는요?

아래 순서로 묻는다. 이 체크리스트는 위 두 글의 기준을 합친 저자의 정리다.

1. 단계 순서를 미리 적을 수 있는가? 그렇다면 워크플로로 끝낸다.
2. 아니라면 단일 에이전트와 도구 몇 개로 시작하고, 작은 평가 세트를 만든다.
3. 평가에서 실패한 사례를 본다. 원인이 컨텍스트 과부하나 병렬로 나눌 수 있는 작업이면 멀티 에이전트를 검토한다.
4. 멀티 에이전트로 올릴 때 토큰이 몇 배 늘 수 있음을 비용 승인 항목에 넣는다. 위 4배·15배는 참고치일 뿐이니 자기 업무에서 다시 잰다.

이 저장소의 지식그래프에는 에이전트 프레임워크 노트가 있는데, 이번 주 테크 레이더 기준으로 마이너 릴리스와 breaking change가 여럿이라 운영 중인 파일럿은 버전 pin을 점검하라고 적혀 있다. 다만 그 출처는 2차 집계라 신뢰도가 낮다고 같은 노트에 표시돼 있다(`graph/기술/에이전트 프레임워크.md`). 구조를 정한 뒤 프레임워크를 고를 때 이 점도 확인하면 좋다.

## 주의할 점

- "멀티 에이전트가 더 똑똑하다"는 결론으로 읽으면 안 된다. 근거 글은 병렬화가 큰 리서치 업무의 결과다.
- 에이전트를 쓰기로 했다면 도구 설계에 시간을 써야 한다. 원문 부록은 도구에도 프롬프트만큼 공을 들이라고 한다.
- 평가 없이 구조를 올리면 무엇이 좋아졌는지 알 수 없다.

## 정리
- 다음 단계를 코드가 정하면 워크플로, 모델이 정하면 에이전트다.
- 기본값은 단순한 쪽이고, 한 단계 올릴 때마다 평가 실패 원인이라는 근거가 있어야 한다.
- 멀티 에이전트는 병렬화 이득이 큰 일에 맞고, 토큰이 채팅의 약 15배까지 보고된 만큼 비용을 함께 판단한다.

## 자주 묻는 질문

### 워크플로와 에이전트 중 무엇부터 시작하나요?
경로를 미리 적을 수 있으면 워크플로부터 시작한다. 적을 수 없는 열린 문제일 때만 에이전트를 쓴다. Anthropic은 가장 단순한 해법에서 시작하라고 권한다.

### 멀티 에이전트는 코딩 작업에도 맞나요?
Anthropic의 리서치 시스템 글은 코딩 작업이 리서치보다 병렬화할 수 있는 일이 적다고 설명하고, 컨텍스트 공유와 의존성이 많은 영역은 현재 잘 맞지 않는다고 했다. 코딩에 쓸 때는 작업이 실제로 독립적인지 먼저 확인한다.

### Is a multi-agent system always better than a single agent?
No. Anthropic reported that its multi-agent research setup beat a single agent by 90.2% on its internal research eval, but it also reported about 15x the tokens of a chat. The gain depends on the task being parallelizable, so measure on your own evaluation set before paying that cost.

### 프레임워크를 꼭 써야 하나요?
필수가 아니다. 원문은 먼저 LLM API를 직접 쓰고, 프레임워크를 쓰면 내부 동작을 이해하라고 권한다.

## 참고 자료
- Anthropic, [Building effective agents](https://www.anthropic.com/engineering/building-effective-agents) (2024-12-19)
- Anthropic, [How we built our multi-agent research system](https://www.anthropic.com/engineering/multi-agent-research-system) (2025-06-13)
- Anthropic, [Tool use with Claude](https://platform.claude.com/docs/en/agents-and-tools/tool-use/overview) (2026-12-20 열람)

---
AI 컨설턴트로 기업의 에이전트·RAG 도입 판단을 돕는 글을 씁니다. 이 글의 수치는 모두 위 공식 글에서 가져왔고, 직접 측정한 값은 없습니다.
