---
title: "Vibe coding vs Spec-driven development: 단계 흐름과 선택 기준 (2026)"
description: "Vibe coding과 Spec-driven development(SDD)의 단계 흐름을 Kiro·GitHub Spec Kit 공식 문서 기준으로 비교하고, 언제 어느 쪽을 쓸지 판단 기준을 정리했습니다."
tags: [SpecDrivenDevelopment, VibeCoding, Kiro, SpecKit, AI코딩]
series: "AI 코딩 워크플로"
slug: spec-driven-vs-vibe-coding-flow
keywords: [spec-driven development, vibe coding vs spec driven, 스펙 주도 개발, Kiro spec, GitHub Spec Kit]
sources:
  - https://kiro.dev/docs/specs/
  - https://kiro.dev/docs/specs/concepts
  - https://kiro.dev/docs/specs/quick-spec/
  - https://github.github.com/spec-kit/
  - https://github.github.com/spec-kit/reference/agentic-sdd.html
  - https://learn.microsoft.com/en-us/training/modules/spec-driven-development-github-spec-kit-enterprise-developers/3-examine-github-spec-kit
---

> **TL;DR** — Vibe coding은 프롬프트를 던지고 결과를 보며 고쳐 가는 방식이고, Spec-driven development(SDD)는 명세를 먼저 쓰고 계획·작업 목록·구현 순서로 내려가는 방식이다. 목표가 흐릿한 탐색에는 vibe coding이, 여러 사람이 이어받거나 검수 기준이 필요한 기능에는 SDD가 맞다. 둘은 대체 관계가 아니라 단계에 따라 갈아타는 관계로 보는 편이 현실적이다.

> **EN summary** — This post compares vibe coding with spec-driven development (SDD) as of December 2026. Vibe coding iterates through prompt, code, and re-prompt, while SDD writes a spec first and moves through plan, tasks, and implementation with human review at each step. Based on the official Kiro and GitHub Spec Kit documentation, it lays out each tool's steps and a simple rule for choosing: explore with vibes, then lock down with a spec once other people depend on the result.

![같은 기능을 두 방식으로 만드는 흐름 비교 / Flow comparison of vibe coding and spec-driven development for the same feature](images/spec-driven-vs-vibe-coding-flow/fig1.png)

## 이 글에서 다루는 것
- 두 방식의 정의와 흐름 차이
- Kiro와 GitHub Spec Kit이 공식 문서에서 말하는 단계
- 프로젝트에 어느 쪽을 쓸지 정하는 기준

대상 독자는 AI 코딩 도구를 팀에 들이는 개발자와 리드다. 이 글은 도구를 직접 설치해 측정한 기록이 아니다. 공식 문서에서 확인한 내용만 정리했고, 확인하지 못한 부분은 본문에서 따로 밝혔다.

## Vibe coding과 Spec-driven development는 무엇인가요?
Vibe coding은 자연어 프롬프트로 AI에게 코드를 만들게 하고, 실행 결과를 보며 다시 프롬프트를 던져 고쳐 가는 개발 방식이다. Spec-driven development(SDD, 명세 주도 개발)는 코드보다 명세를 먼저 쓰고, 그 명세를 기준으로 AI가 계획과 구현을 하게 하는 방식이다.

GitHub Spec Kit의 공식 문서는 SDD를 "명세를 AI 지원 소프트웨어 개발의 중심에 두는 방법론"으로 소개한다. 위 그림처럼 vibe coding의 기준은 대화 속에 있고, SDD의 기준은 파일로 남는다. 이 차이가 이후 모든 장단점의 출발점이다.

## SDD의 단계는 도구마다 어떻게 나뉘나요?
공식 문서가 확인되는 두 도구 모두 "명세 → 설계·계획 → 작업 → 구현" 순서를 따르며, 단계마다 사람이 검토하도록 설계되어 있다. 다만 파일 이름과 명령어는 도구마다 다르다.

| 구분 | Kiro | GitHub Spec Kit |
|---|---|---|
| 명세 | `requirements.md` | `/speckit.specify` |
| 설계·계획 | `design.md` | `/speckit.plan` |
| 작업 | `tasks.md` | 작업 단계가 있으나 세부 산출물은 확인하지 못함 |
| 구현 | tasks 실행 | `/speckit.implement` |
| 원칙·품질 게이트 | 해당 설명 확인 못 함 | `/speckit.constitution`, 선택 단계 `clarify`·`checklist`·`analyze` |

표의 Spec Kit 행은 공식 레퍼런스 설명을 기준으로 했다. 레퍼런스는 명령을 순서대로 쓰도록 하되, `plan` 전에 반드시 필요한 것은 `/speckit.specify`뿐이고 나머지 `clarify`, `checklist`, `analyze`는 모호함이 큰 작업에 더하는 선택적 품질 게이트라고 설명한다. 2025년 9월 Microsoft 개발자 블로그는 같은 흐름을 `/specify`, `/plan`, `/tasks`라는 이전 이름으로 소개했다. 에이전트에 따라 접두사도 달라서(`/speckit-*`, `$speckit-*` 등) 설치한 도구의 문서를 먼저 봐야 한다.

## Kiro의 spec은 어떻게 생겼나요?
Kiro는 기능마다 `.kiro/specs/` 아래 폴더를 만들고 `requirements.md`, `design.md`, `tasks.md` 세 파일을 자동으로 생성한다. 요구사항은 사용자 스토리와 인수 조건으로 쓰며 EARS 표기를 사용한다.

![Kiro가 만드는 명세 파일 3종 / The three spec files Kiro creates](images/spec-driven-vs-vibe-coding-flow/fig2.png)

공식 문서에서 확인한 특징은 네 가지다.
1. 두 가지 시작점이 있다. Requirements-first는 동작에서, design-first는 아키텍처에서 출발해 나머지를 도출한다.
2. `design.md`에는 구조, 시퀀스 다이어그램, 구현 고려사항이 들어간다.
3. `tasks.md`는 구현 단계를 추적하는 목록이고, 독립적인 작업을 묶어 동시에 돌리는 의존성 그래프를 만든다.
4. 요구사항 파일을 직접 고친 뒤 `tasks.md`에서 Sync Files를 고르면 바뀐 요구사항에 맞는 작업이 새로 생긴다.

Quick Spec은 세 파일을 한 번에 만들고 단계 사이 승인 절차가 없다. 버그 수정용 변형은 `bugfix.md`를 쓴다. 빠르게 가고 싶을 때의 선택지가 SDD 도구 안에도 있다는 뜻이다.

## 각각 어디서 막히나요?
Vibe coding은 대화가 길어질수록 처음 의도가 흐려지고, SDD는 문서와 코드가 어긋나기 쉽다. 두 실패는 방향이 반대라서 보완 수단도 다르다.

- **Vibe coding의 약점**: 요구사항이 프롬프트 이력에만 있어서 다른 사람이 이어받기 어렵다. 검수 기준도 대화에 흩어진다.
- **SDD의 약점**: 명세를 쓰는 시간이 든다. 명세를 고치지 않고 코드만 고치면 문서가 거짓이 된다. Kiro의 Sync Files나 Spec Kit의 `analyze` 같은 정합성 확인 기능이 따로 있는 이유다.

이 두 가지는 공식 문서가 직접 비교한 결론이 아니라, 문서에 나온 기능 설계에서 읽어 낸 저자의 해석이다.

## 언제 어느 쪽을 쓰나요?
기준은 하나다. 결과물에 다른 사람이 의존하는가. 혼자 방향을 찾는 단계면 vibe coding, 다른 사람이 이어받거나 검수 기준이 필요해지면 SDD로 넘어간다.

![상황별 선택 기준 표 / Table of when to use which approach](images/spec-driven-vs-vibe-coding-flow/fig3.png)

실무 순서를 번호로 정리하면 이렇다.
1. 목표가 불분명하면 vibe coding으로 프로토타입을 만든다.
2. 방향이 굳으면 프로토타입에서 알게 된 것을 명세(요구사항·인수 조건)로 옮긴다.
3. 명세를 기준으로 계획과 작업 목록을 만들고 단계마다 검토한다.
4. 작은 수정은 다시 가벼운 방식으로 처리한다.

고객 프로젝트에서는 인수 조건을 문서로 남기는 점이 SDD의 가장 큰 이점이라고 본다. 다만 이 판단은 도구 문서를 읽고 세운 가설이며, 팀 규모별 효과를 측정한 데이터는 이 글에 없다.

## 정리
- Vibe coding은 대화가 기준이고, SDD는 파일이 기준이다.
- Kiro는 `requirements.md` → `design.md` → `tasks.md`, Spec Kit은 `constitution`·`specify`·`plan`·`implement` 명령으로 흐름을 만든다.
- 탐색은 vibe로, 굳히기는 SDD로 단계에 따라 갈아탄다.

## 자주 묻는 질문(FAQ)

### Spec-driven development는 waterfall과 같은가요?
다르다고 보는 쪽이 일반적이지만 이 글에서 근거 자료를 확인한 것은 아니다. Kiro는 요구사항을 고친 뒤 작업을 다시 맞추는 Sync Files를 제공하고 Quick Spec 경로도 있어서, 한 번 쓰고 끝내는 구조는 아니다.

### Spec Kit의 모든 명령을 매번 써야 하나요?
아니다. 공식 레퍼런스에 따르면 `/speckit.plan` 전에 반드시 필요한 것은 `/speckit.specify`뿐이고, `clarify`·`checklist`·`analyze`는 모호함이 큰 작업에 더하는 선택 단계다.

### Is vibe coding bad practice?
No. It fits exploration and throwaway prototypes where the goal itself is unclear. The risk appears when other people must take over the result or acceptance criteria are needed, because the intent lives only in a chat history.

### Kiro 없이도 SDD를 할 수 있나요?
명세 파일을 먼저 쓰고 그걸 AI에게 기준으로 주는 방식이면 SDD다. Kiro와 Spec Kit은 그 흐름을 도구로 묶어 놓은 것이다. 도구 없이 하는 경우의 효과는 이 글에서 확인하지 않았다.

## 참고 자료
- [Kiro Specs 문서](https://kiro.dev/docs/specs/)
- [Kiro Specs concepts](https://kiro.dev/docs/specs/concepts)
- [Kiro Quick Spec](https://kiro.dev/docs/specs/quick-spec/)
- [GitHub Spec Kit 문서](https://github.github.com/spec-kit/)
- [Spec Kit Agentic SDD 레퍼런스](https://github.github.com/spec-kit/reference/agentic-sdd.html)
- [Microsoft Learn: Examine the GitHub Spec Kit](https://learn.microsoft.com/en-us/training/modules/spec-driven-development-github-spec-kit-enterprise-developers/3-examine-github-spec-kit)

AI 컨설턴트로 기업 현장에 AI 도입을 돕는 일을 합니다. 이 글은 2026년 12월 20일 기준 공식 문서를 정리한 글입니다.
