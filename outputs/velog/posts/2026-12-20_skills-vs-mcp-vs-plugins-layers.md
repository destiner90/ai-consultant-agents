---
title: "Skills vs MCP vs Plugins 차이: 연결·절차·패키징 3계층 정리 (2026)"
description: "Skills는 절차, MCP는 외부 연결, Plugins는 묶음 배포입니다. 공식 문서 기준으로 세 계층의 역할, 컨텍스트 비용, 무엇을 만들지 고르는 흐름도를 정리했습니다."
tags: [Claude, MCP, AgentSkills, Plugins, AI에이전트]
series: "AI 에이전트 실무"
slug: skills-vs-mcp-vs-plugins-layers
keywords: [Skills vs MCP, Agent Skills MCP 차이, Claude Plugins 뜻, 스킬 MCP 플러그인 차이, when to use MCP vs Agent Skills, Claude Code plugin]
sources:
  - https://code.claude.com/docs/en/plugins
  - https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview
  - https://code.claude.com/docs/en/mcp
  - https://claude.com/changelog/plugins-api-is-generally-available
  - https://platform.claude.com/docs/en/release-notes/overview
---

> **TL;DR** — MCP는 에이전트를 외부 시스템에 잇는 **연결** 계층, Skills는 일하는 방법을 적은 **절차** 계층, Plugins는 이 둘(과 agents, hooks)을 한 단위로 묶어 배포하는 **패키징** 계층입니다. 경쟁 관계가 아니라 층이 다릅니다. 외부 호출이 필요하면 MCP, 반복되는 작업 방식이면 Skill, 여러 사람에게 배포하면 Plugin으로 묶으세요.

> **EN summary** — MCP, Agent Skills and Plugins are not competing options; they sit at different layers. MCP connects an agent to outside tools and data, a Skill packages a repeatable procedure as a SKILL.md file that loads on demand, and a Plugin bundles skills, agents, hooks and MCP servers into one installable unit. This post gives one-line definitions, a context-cost comparison taken from the official docs, and a three-question flowchart for deciding what to build. It also covers what the Plugins API general availability on 2026-12-14 changed.

![세 계층 구조도: Plugins가 Skills와 MCP를 묶는다 / Three-layer diagram: Plugins package Skills and MCP](images/skills-vs-mcp-vs-plugins-layers/fig1.png)

## 이 글에서 다루는 것

- Skills, MCP, Plugins 각각의 한 줄 정의와 겹치는 지점
- 컨텍스트에 상시 올라가는 양과 필요할 때 올라가는 양의 차이
- 무엇을 만들지 고르는 세 가지 질문, 그리고 2026년 12월 14일 Plugins API 정식 출시의 의미
- 대상 독자: 에이전트에 도구와 지식을 붙이는 개발자, 무엇을 만들지 정해야 하는 팀 리드

## MCP는 무엇이고 무엇을 하나요?

MCP(Model Context Protocol)는 AI 에이전트를 외부 도구·데이터·API에 연결하는 개방형 표준이다. Claude Code 문서는 MCP 서버가 "도구, 데이터베이스, API에 대한 접근"을 준다고 설명하고, 연결 후에는 사용자가 붙여 넣은 내용이 아니라 해당 시스템을 에이전트가 직접 읽고 조작한다고 한다([Claude Code MCP 문서](https://code.claude.com/docs/en/mcp)).

- 예시로 문서가 드는 것: 이슈 트래커, 모니터링 대시보드, 데이터베이스, 디자인·채팅 도구, 이메일
- 전송 방식: 원격 HTTP(권장), 로컬 stdio, WebSocket, SSE(deprecated)
- 한 줄 기준: 다른 프로그램에 **무언가를 시키거나 조회**해야 하면 MCP의 영역이다.

## Agent Skills는 무엇인가요?

Agent Skills는 지시문, 메타데이터, 선택적 스크립트·자료를 폴더 하나로 묶어 에이전트가 필요할 때 불러 쓰는 절차 지식이다. 핵심 파일은 `SKILL.md`이고 `name`과 `description`이 필수다. 문서는 Skill이 대화 하나를 위한 프롬프트와 달리 "온디맨드로 로드"된다고 설명한다([Agent Skills 개요](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview)).

로드 방식은 3단계(점진적 공개, progressive disclosure)다.

| 단계 | 로드 시점 | 토큰 비용(공식 문서) |
|---|---|---|
| 1. 메타데이터 | 항상(시작 시) | Skill당 약 100토큰 |
| 2. SKILL.md 본문 | Skill이 트리거될 때 | 5k 토큰 미만 |
| 3. 번들 자료·스크립트 | 필요할 때 | 접근 전까지 0 (스크립트는 실행 결과만 컨텍스트에 들어감) |

그래서 Skill은 많이 설치해도 컨텍스트 부담이 작다. 한 줄 기준: **일하는 방법**(순서, 규칙, 체크리스트)을 반복해서 알려 줘야 하면 Skill이다.

## Plugins는 무엇인가요?

Plugin은 skills, agents, hooks, MCP 서버 같은 구성요소를 하나의 디렉터리로 묶어 한 단위로 설치·로드하는 배포 형식이다. Claude Code 문서는 매니페스트를 `.claude-plugin/plugin.json`에 두고, 마켓플레이스(`marketplace.json`로 목록을 담은 카탈로그)에서 이름으로 설치한다고 설명한다([Plugins 개요](https://code.claude.com/docs/en/plugins)).

중요한 점은 Plugin 없이도 skills, subagents, hooks, MCP 서버가 각각 단독으로 동작한다는 것이다. 문서의 기준은 이렇다. 여러 개를 한 단위로 묶어 **공유하거나 여러 프로젝트에 설치하거나 버전을 붙여 배포**하고 싶을 때 Plugin을 쓴다.

## 세 가지는 왜 헷갈리고, 같이 쓰면 어떻게 되나요?

헷갈리는 이유는 셋이 서로를 포함하거나 호출하기 때문이다. Plugin 안에 Skill과 MCP 서버가 들어가고, Skill의 지시문이 MCP 도구를 부르라고 안내할 수도 있다. 층으로 보면 정리된다. MCP는 "손", Skill은 "업무 매뉴얼", Plugin은 "배포용 상자"다.

![세 질문 흐름도: 외부 호출이면 MCP, 반복 절차면 Skill, 배포면 Plugin / Flowchart: MCP for outside calls, Skill for repeatable procedure, Plugin for distribution](images/skills-vs-mcp-vs-plugins-layers/fig2.png)

이 저장소(AI 컨설턴트 에이전트 워크스페이스)가 작은 예다. 글쓰기 규칙은 `.claude/skills/velog-post/SKILL.md`에 절차로 들어 있고, 하는 일을 나눈 에이전트는 `.claude/agents/`에 있다. 외부 서비스 호출 없이 절차만 필요한 작업이라 MCP는 쓰지 않았고, 아직 여러 저장소에 배포할 일이 없어서 Plugin으로 묶지도 않았다. 세 질문 중 해당하는 것만 쓴 경우다.

## 무엇을 만들지 어떻게 고르나요?

외부 시스템을 호출해야 하면 MCP 서버, 같은 방식으로 반복해서 일하게 하려면 Skill, 여러 사람이나 프로젝트에 함께 배포하려면 Plugin이다. 질문 세 개는 배타적이지 않아서 한 프로젝트가 셋 다 필요할 수 있다.

| 상황 | 선택 | 이유 |
|---|---|---|
| 사내 DB를 조회하는 도구가 필요하다 | MCP | 외부 시스템 접근이다 |
| "보고서는 이 순서와 이 서식으로" 같은 규칙이 있다 | Skill | 절차 지식이고 필요할 때만 로드된다 |
| 팀 전체가 같은 skills·MCP 설정을 한 번에 받아야 한다 | Plugin | 묶음 배포와 버전 관리다 |
| 개인이 자주 쓰는 절차 하나 | Skill 단독 | `~/.claude/skills/`에 두면 모든 프로젝트에서 쓴다 |

## 컨텍스트 비용은 어떻게 다른가요?

세 계층 모두 "이름과 설명은 상시, 본문은 필요할 때" 방향으로 설계되어 있지만, 상시 비용이 어디에 얼마나 붙는지가 다르다.

![MCP·Skills·Plugins 비교표: 역할, 상시 컨텍스트, 본문 로드, 배포 단위 / Comparison table of role, always-on context, body loading and distribution unit](images/skills-vs-mcp-vs-plugins-layers/fig3.png)

- **Skills**: 이름과 설명만 시스템 프롬프트에 올라가며 Skill당 약 100토큰이다(위 표).
- **Plugins**: 켜 둔 Plugin이 포함한 skill·agent·command 중 에이전트가 스스로 호출할 수 있는 것의 이름과 설명이 **매 턴** 컨텍스트에 있다. 아무것도 실행되지 않는 세션에서도 그렇다. 문서는 설치 전에 마켓플레이스 탭의 "Context cost" 추정치를 볼 수 있다고 안내한다([Plugins 개요](https://code.claude.com/docs/en/plugins)).
- **MCP**: tool search가 기본으로 켜져 있어서, 서버가 연결되면 도구 이름이 올라가고 에이전트가 필요한 도구를 검색해 호출한다([MCP 문서](https://code.claude.com/docs/en/mcp)). 정확한 토큰 수는 이 글에서 직접 재지 않았다.

Plugin의 MCP 서버는 세션마다 프로세스로 함께 뜨고, Plugin이 하는 일은 사용자 권한으로 실행된다. 편의로 묶은 Plugin이 상시 비용과 권한 범위를 함께 키운다는 뜻이다.

## Plugins API 정식 출시(2026-12-14)로 무엇이 달라졌나요?

Plugins API는 2026년 12월 14일 베타를 끝냈고, Claude Enterprise 조직이 자기 도구에서 Plugin 목록을 조회하고 새 버전을 게시하고 누가 쓸지 제어할 수 있게 됐다([changelog](https://claude.com/changelog/plugins-api-is-generally-available)). 변경점은 릴리스 노트에 구체적이다([릴리스 노트](https://platform.claude.com/docs/en/release-notes/overview)).

1. 베타 헤더 `ce-plugins-2026-09-01`이 필요 없어졌다. 헤더 없이 보낼 때는 유효한 `anthropic-version` 헤더가 필수다.
2. 응답의 `content_scan.reason` 값이 하이픈에서 언더스코어로 바뀐다(`credential-exposure` → `credential_exposure`). 이 값을 문자열로 비교하는 코드가 있다면 업그레이드 전에 확인해야 한다. 베타 헤더를 보내는 SDK·`ant` CLI 릴리스는 계속 하이픈을 받는다.
3. 12월 18일에는 조직 소유 Plugin의 git 동기화 업데이트가 콘텐츠 스캔이 끝날 때까지 대기할 수 있게 됐다. 그동안 구성원은 기존 버전을 쓴다. "최신 버전이 곧 서빙되는 버전"이라고 가정한 코드는 고쳐야 한다.

changelog 기준으로 이 API는 적격한 Claude Enterprise 조직용이다. 배포를 파이프라인에 올리고 문제가 생기면 구성원을 이전 버전으로 되돌리는 흐름이 쓰임새로 제시된다.

## 흔한 함정과 주의할 점

- **Skills는 서피스 간에 동기화되지 않는다.** claude.ai에 올린 Skill은 API에서 보이지 않고, API에 올린 Skill도 claude.ai에서 보이지 않는다. Claude Code의 Skill은 파일시스템 기반이라 둘과 별개다([Agent Skills 개요](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview)). 고객에게 "한 번 만들면 어디서나"라고 설명하면 안 된다.
- **API에서 Skill은 네트워크 없이 샌드박스에서 돈다.** Claude Code에서는 사용자 컴퓨터와 같은 네트워크 권한이다. 같은 Skill도 실행 환경별로 제약이 다르다.
- **신뢰할 수 없는 Skill·Plugin은 소프트웨어 설치와 같다.** 문서는 직접 만들었거나 Anthropic이 제공한 Skill만 쓰라고 하고, 외부 것은 번들된 모든 파일을 감사하라고 한다. Plugin도 사용자 권한으로 코드를 실행한다.
- **조직 배포라면 Plugin을 쓰기 전에 스캔과 버전 고정 정책부터 정한다.** 위 12월 18일 변경처럼 "최신"과 "서빙 중"이 달라질 수 있다.

## 아직 정해지지 않은 것은 무엇인가요?

이 글은 Anthropic 공식 문서 기준이며, 2026년 12월 20일에 열어 확인한 내용이다. 다른 에이전트 제품이나 MCP 쪽 스펙에서 Skills를 어떻게 다룰지는 확인하지 못했으므로 다루지 않았다. Plugin 형식이 claude.ai와 Cowork에서도 설치되지만 로드되는 구성요소 집합이 다르다고 문서에 적혀 있어, 그 부분은 해당 문서의 지원표를 직접 확인해야 한다.

## 정리

1. MCP는 연결, Skills는 절차, Plugins는 묶음 배포다. 층이 달라서 대체가 아니라 조합한다.
2. 컨텍스트 비용은 "이름·설명 상시 + 본문 온디맨드"가 공통이고, Plugin은 포함한 요소의 상시 비용을 모두 가져온다.
3. 12월 14일 Plugins API 정식 출시로 조직 배포를 코드로 다룰 수 있게 됐다. `anthropic-version` 헤더와 `content_scan.reason` 값을 먼저 점검한다.

## 자주 묻는 질문 (FAQ)

### Skills와 MCP 중 무엇을 먼저 만들어야 하나요?

외부 시스템 접근이 필요 없다면 Skill이 먼저다. 폴더에 `SKILL.md` 하나만 있으면 되고 서버를 띄울 필요가 없다. 외부 도구를 불러야 하는 순간에 MCP 서버를 더하고, 둘을 같이 배포해야 할 때 Plugin으로 묶는 순서가 부담이 적다.

### Plugin 없이 Skill만 배포할 수 있나요?

있다. Skill은 `~/.claude/skills/`(개인)나 `.claude/skills/`(프로젝트)에 두면 Claude Code가 자동으로 찾고, Claude API에서는 Skills API로 올려 워크스페이스 전체에서 쓴다. Plugin은 여러 구성요소를 묶거나 버전 배포가 필요할 때 선택한다.

### Is MCP the same as Agent Skills?

No. MCP is a protocol for connecting an agent to external tools and data, while an Agent Skill is a folder of instructions (a SKILL.md plus optional scripts) that teaches the agent a procedure. A Skill can tell the agent to use an MCP tool, and a Plugin can ship both together.

### Plugins API는 누구나 쓸 수 있나요?

changelog에 따르면 적격한 Claude Enterprise 조직이 대상이다. 관리자가 조직 설정의 API 메뉴에서 Enterprise Admin API 키를 만들고 `read:plugins`, `write:plugins` 범위로 조회·게시·접근 제어를 한다.

## 참고 자료

- [Claude Code: Plugins overview](https://code.claude.com/docs/en/plugins)
- [Agent Skills overview (Claude Platform docs)](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview)
- [Claude Code: Connect to tools via MCP](https://code.claude.com/docs/en/mcp)
- [Plugins API is generally available (changelog, 2026-12-14)](https://claude.com/changelog/plugins-api-is-generally-available)
- [Claude Platform release notes](https://platform.claude.com/docs/en/release-notes/overview)

---

AI 컨설턴트로 기업 현장에 에이전트를 붙이는 일을 합니다. 이 글의 수치와 동작은 2026년 12월 20일에 공식 문서를 직접 열어 확인한 내용이고, 따로 측정한 값은 없습니다.
