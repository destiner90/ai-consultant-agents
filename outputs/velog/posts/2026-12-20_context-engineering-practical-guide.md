---
title: "컨텍스트 엔지니어링이란? 프롬프트와 다른 점, 4가지 관리 기법 (2026)"
description: "컨텍스트 엔지니어링의 정의, 프롬프트 엔지니어링과의 차이, context rot, 압축·메모·분리·나중에 로드 기법과 점검 순서를 도식으로 정리했습니다."
tags: [컨텍스트엔지니어링, ContextEngineering, AI에이전트, LLM, Claude]
series: "AI 에이전트 실무"
slug: context-engineering-practical-guide
keywords: [컨텍스트 엔지니어링, context engineering, context engineering vs prompt engineering, context rot, 에이전트 컨텍스트 관리]
sources:
  - https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents
  - https://platform.claude.com/docs/en/build-with-claude/context-windows
  - https://platform.claude.com/docs/en/build-with-claude/context-editing
  - https://platform.claude.com/docs/en/agents-and-tools/tool-use/manage-tool-context
---

> **TL;DR** — 컨텍스트 엔지니어링은 모델이 한 번 추론할 때 보는 토큰 전체(시스템 프롬프트, 도구, 외부 데이터, 메시지 이력)를 설계하고 관리하는 일이다. 프롬프트 엔지니어링이 "지시문을 어떻게 쓸까"라면, 컨텍스트 엔지니어링은 "이번 추론에 무엇을 넘길까"를 매 턴 묻는다. 토큰이 늘수록 정확도가 떨어지므로(context rot), 목표는 많이 넣는 것이 아니라 신호가 높은 최소한을 남기는 것이다.

> **EN summary** — Context engineering is the practice of designing and managing everything a model sees at inference time: the system prompt, tool definitions, external data, and message history. Unlike prompt engineering, which focuses on writing instructions, it decides what to pass to the model on every turn of an agent loop. Because accuracy and recall degrade as the token count grows (context rot), the goal is the smallest set of high-signal tokens. This post compares the two disciplines and walks through four techniques: compaction, note-taking, sub-agents, and just-in-time loading.

![컨텍스트 엔지니어링은 시스템 프롬프트, 도구, 외부 데이터, 메시지 이력 전체를 설계하고 한정된 attention budget 안에 맞추는 일이다 / Context engineering designs the whole token set (prompt, tools, data, history) within a limited attention budget](images/context-engineering-practical-guide/fig1.png)

## 이 글에서 다루는 것
- 컨텍스트 엔지니어링의 정의와 프롬프트 엔지니어링과의 차이
- 컨텍스트가 길어질 때 성능이 떨어지는 이유와 대응 기법 4가지
- 에이전트를 만들 때 순서대로 점검할 체크리스트

대상 독자는 프롬프트를 다듬다 한계를 느낀 개발자, 여러 턴 동작하는 에이전트를 설계하는 사람이다. 이 글의 사실 부분은 Anthropic Engineering 블로그(2025-09-29)와 Claude 공식 문서(2026-12-20 열람)를 기준으로 했다.

## 컨텍스트 엔지니어링(Context Engineering)이란 무엇인가요?
컨텍스트 엔지니어링은 LLM이 추론할 때 입력으로 들어가는 토큰 집합(컨텍스트)을 설계하고 관리하는 전략이다. Anthropic은 원하는 행동을 얻으려면 어떤 구성의 컨텍스트가 가장 효과적인지를 묻는 문제로 설명하며, 시스템 프롬프트, 도구, MCP, 외부 데이터, 메시지 이력을 모두 포함한다고 밝혔다.

Claude 공식 문서는 컨텍스트 창(context window)을 모델이 응답을 만들 때 참조할 수 있는 모든 텍스트, 즉 모델의 "작업 기억"으로 정의한다. 요청에 들어가는 시스템 프롬프트, `messages`의 모든 메시지(도구 결과, 이미지, 문서 포함), 도구 정의, 그리고 모델이 생성한 출력까지 전부 창을 차지한다.

## 프롬프트 엔지니어링과는 무엇이 다른가요?
프롬프트 엔지니어링은 지시문을 어떻게 쓰고 구성할지에 초점을 두고, 컨텍스트 엔지니어링은 프롬프트 밖의 정보까지 포함해 매번 무엇을 넘길지 반복해서 고른다. Anthropic은 단발성 분류·생성에서는 프롬프트가 핵심이었지만, 여러 턴에 걸쳐 동작하는 에이전트에서는 전체 컨텍스트 상태를 관리하는 일이 중요해졌다고 설명한다.

![프롬프트 엔지니어링은 지시문을 쓰는 일, 컨텍스트 엔지니어링은 매 턴 모델에 넘길 토큰을 고르는 일이다 / Prompt engineering writes instructions; context engineering curates the tokens passed on every turn](images/context-engineering-practical-guide/fig2.png)

| 구분 | 프롬프트 엔지니어링 | 컨텍스트 엔지니어링 |
|---|---|---|
| 핵심 질문 | 지시문을 어떻게 쓸까 | 이번 추론에 무엇을 넘길까 |
| 범위 | 시스템 프롬프트, 지시문 | 프롬프트, 도구, 외부 데이터, 이력 |
| 시점 | 주로 작성 시점 | 에이전트 루프의 매 턴 |
| 잘 맞는 작업 | 단발 분류·생성 | 여러 턴 에이전트 |

두 개는 대체 관계가 아니다. 프롬프트는 컨텍스트의 한 구성 요소이고, 컨텍스트 엔지니어링은 그 바깥까지 범위를 넓힌 것이다.

## 컨텍스트가 길어지면 왜 성능이 떨어지나요?
토큰 수가 늘수록 모델이 그 안의 정보를 정확히 떠올리는 능력이 떨어지는데, 이를 컨텍스트 부패(context rot)라고 한다. Claude 공식 문서도 "더 많은 컨텍스트가 자동으로 더 좋은 것은 아니다"라고 쓰며, 무엇을 넣을지 고르는 일이 창의 크기만큼 중요하다고 설명한다.

Anthropic 글에 따르면 원인으로 두 가지가 언급된다. 트랜스포머에서는 모든 토큰이 서로를 참조해 n²개의 관계가 생기고, 학습 데이터에는 긴 시퀀스가 상대적으로 적다. 저하는 모델마다 정도가 다르고, 급격한 절벽보다는 점진적인 하락에 가깝다고 한다. 그래서 컨텍스트를 한정된 자원, 즉 "attention budget"으로 보라는 것이 핵심 권고다.

창이 크다고 안심할 수도 없다. 문서 기준으로 컨텍스트 창은 모델에 따라 최대 100만 토큰까지 지원되지만, 크기와 별개로 무엇을 넣느냐가 품질을 좌우한다.

## 컨텍스트 관리 기법에는 무엇이 있나요?
장기 작업에서 쓰는 기법은 크게 압축, 외부 메모, 서브 에이전트 분리, 나중에 로드하기의 네 가지다. Anthropic 글과 Claude 문서가 소개하는 방식을 묶어 정리했다.

![컨텍스트 관리 기법 4가지: 압축, 외부 메모, 분리, 나중에 로드 / Four context techniques: compaction, note-taking, sub-agents, just-in-time loading](images/context-engineering-practical-guide/fig3.png)

1. **압축(compaction)**: 한계에 가까워지면 대화를 요약해 새 창으로 이어 간다. 핵심 결정과 미해결 버그는 남기고 중복된 도구 결과는 버린다. 가장 가벼운 형태는 오래된 도구 결과를 지우는 것이다.
2. **구조화된 메모(structured note-taking)**: 에이전트가 컨텍스트 밖에 할 일 목록이나 `NOTES.md` 같은 파일을 적어 두고 필요할 때 다시 읽는다.
3. **서브 에이전트(sub-agent)**: 전문 서브 에이전트가 깨끗한 컨텍스트에서 탐색한 뒤 약 1,000~2,000 토큰으로 요약해 메인 에이전트에 넘긴다. 수만 토큰을 쓴 탐색이 메인 컨텍스트에는 요약만 남는다.
4. **나중에 로드(just-in-time retrieval)**: 데이터를 미리 다 넣지 않고 파일 경로나 쿼리 같은 식별자만 두었다가 런타임에 도구로 불러온다. 다만 런타임 탐색은 느리고, 도구와 지침이 부실하면 컨텍스트를 낭비할 수 있다고 한다.

Anthropic은 선택 기준도 제시한다. 대화가 길게 이어지면 압축, 마일스톤이 분명한 반복 개발에는 메모, 병렬 탐색이 유리한 복잡한 조사에는 서브 에이전트가 맞다.

### API 수준에서는 무엇을 쓸 수 있나요?
Claude API는 서버 측 compaction을 장기 대화의 기본 전략으로 안내하며, 4.6 이후 모델에서 베타로 제공한다고 문서에 적혀 있다. 세밀한 제어가 필요하면 context editing의 도구 결과 지우기(`clear_tool_uses_20250919`)를 쓴다. 문서의 기본값은 입력 토큰 100,000에서 작동하고 최근 도구 사용 3개를 남기는 것이며, 이 기능은 베타 헤더 `anthropic-beta: context-management-2025-06-27`가 필요하다.

```python
context_management={
    "edits": [
        {
            "type": "clear_tool_uses_20250919",
            "trigger": {"type": "input_tokens", "value": 30000},
            "keep": {"type": "tool_uses", "value": 3},
            "clear_at_least": {"type": "input_tokens", "value": 5000},
            "exclude_tools": ["web_search"],
        }
    ]
}
```

위 코드는 공식 문서의 예제를 그대로 옮긴 것이며 이 글에서 직접 실행하지는 않았다. 문서 링크: [Context editing](https://platform.claude.com/docs/en/build-with-claude/context-editing). 도구 정의가 문제라면 tool search로 정의를 나중에 로드하고, 정의가 고정이면 프롬프트 캐싱으로 비용을 줄이는 선택지가 있다([Manage tool context](https://platform.claude.com/docs/en/agents-and-tools/tool-use/manage-tool-context)).

## 토큰이 어디서 새는지 어떻게 점검하나요?
토큰이 늘어나는 지점별로 기법을 고르면 된다. 아래는 위 문서들의 분류를 바탕으로 만든 점검 순서이며, 실측 결과가 아니라 출처 기반의 체크리스트다.

| 순서 | 점검 질문 | 늘어나는 곳 | 먼저 볼 대응 |
|---|---|---|---|
| 1 | 도구가 10개 이상이고 매 턴 다 필요하지 않은가 | 도구 정의 | tool search로 나중에 로드 |
| 2 | 도구 설명이 서로 겹치는가 | 도구 정의 | 도구를 합치거나 설명 정리 |
| 3 | 오래된 도구 결과가 이력에 쌓이는가 | 메시지 이력 | context editing, 압축 |
| 4 | 한 번의 탐색이 수만 토큰을 쓰는가 | 외부 데이터 | 서브 에이전트로 분리 |
| 5 | 세션이 끝나면 진행 상황이 사라지는가 | 이력 | 외부 메모 파일 |
| 6 | 같은 도구 정의를 반복 전송하는가 | 비용 | 프롬프트 캐싱 |

## 삽질하기 쉬운 부분은 무엇인가요?
- **창이 크니 다 넣자**: 문서가 직접 경고하듯 더 많은 컨텍스트가 더 좋은 것은 아니다. 길수록 재현율이 떨어질 수 있다.
- **시스템 프롬프트에 규칙을 계속 추가**: Anthropic은 지나치게 하드코딩된 규칙과 지나치게 모호한 지시 사이의 적절한 추상 수준을 찾고, 모든 예외 대신 대표 예시를 고르라고 권한다.
- **도구를 많이, 비슷하게 만들기**: 사람이 어떤 도구를 써야 할지 말하기 어렵다면 에이전트도 판단하기 어렵다.
- **압축 후 정보 손실**: 요약하면 일부가 빠진다. Anthropic은 먼저 재현율을 높이고 그다음 정밀도를 다듬으라고 안내한다.
- **용어 혼용**: 컨텍스트 엔지니어링의 정의는 아직 글마다 조금씩 다르다. 이 글은 Anthropic의 정의를 기준으로 썼다.

## 정리
- 컨텍스트 엔지니어링은 프롬프트를 포함해 도구, 외부 데이터, 이력까지 모델이 보는 토큰 전체를 설계하는 일이다.
- 토큰이 늘면 정확도가 떨어지므로(context rot) 신호가 높은 최소 토큰을 남기는 것이 목표다.
- 압축, 외부 메모, 서브 에이전트, 나중에 로드 중에서 토큰이 늘어나는 지점에 맞춰 고른다.

## 자주 묻는 질문(FAQ)

### 컨텍스트 엔지니어링이 프롬프트 엔지니어링을 대체하나요?
대체하지 않고 포함한다. 시스템 프롬프트는 컨텍스트의 한 구성 요소이므로 좋은 지시문은 여전히 필요하다. 다만 여러 턴 동작하는 에이전트에서는 도구와 이력까지 관리해야 품질이 유지된다.

### 컨텍스트 창이 100만 토큰이면 관리가 필요 없지 않나요?
필요하다. Claude 문서는 토큰이 늘수록 정확도와 재현율이 떨어지는 context rot를 명시하고, 창 크기와 별개로 무엇을 넣을지 고르는 일이 중요하다고 쓴다. 긴 요청은 가격과 크기도 따로 확인해야 한다.

### 압축과 서브 에이전트 중 무엇을 먼저 쓰나요?
대화가 길게 이어지는 작업이면 압축부터, 병렬 탐색이 필요한 복잡한 조사면 서브 에이전트가 맞다는 것이 Anthropic의 기준이다. 둘은 함께 쓸 수도 있다.

### What is context rot in LLM agents?
Context rot is the degradation of a model's accuracy and recall as the number of tokens in its context window grows. According to Claude's documentation, this is why curating what is in context matters as much as how much room is available. Anthropic describes it as a gradual decline rather than a sharp cliff, and it varies by model.

## 참고 자료
- [Effective context engineering for AI agents — Anthropic Engineering (2025-09-29)](https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents)
- [Context windows — Claude Docs](https://platform.claude.com/docs/en/build-with-claude/context-windows)
- [Context editing — Claude Docs](https://platform.claude.com/docs/en/build-with-claude/context-editing)
- [Manage tool context — Claude Docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/manage-tool-context)

---
*이 글은 AI 컨설턴트/FDE 업무 맥락에서 에이전트 설계 자료를 정리하는 저자가 공식 문서를 기준으로 썼습니다. 수치와 기본값은 2026-12-20 열람 기준이며, 모델과 베타 기능은 바뀔 수 있으니 공식 문서를 다시 확인하세요.*
