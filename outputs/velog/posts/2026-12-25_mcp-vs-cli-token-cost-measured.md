---
title: "MCP 서버 4개 붙이면 토큰이 얼마나 늘까? CLI와 직접 측정 (2026)"
description: "Claude Code에 MCP 서버를 0·1·2·4개 붙이고 tool search를 켜고 끈 채 입력 토큰을 쟀습니다. 같은 작업을 CLI와 MCP로 했을 때의 턴 수와 비용도 비교했습니다."
tags: [MCP, ClaudeCode, 토큰비용, AI에이전트, 프롬프트캐싱]
series: "AI 에이전트 실무"
slug: mcp-vs-cli-token-cost-measured
title_en: "How many tokens do 4 MCP servers add? Measured against a CLI tool (2026)"
thumb_title: "MCP 서버 4개 붙이면 토큰이 얼마나 늘까?"
thumb_sub: "tool search 켜고 끄고, CLI와 직접 측정"
thumb_points: [켜짐 +2.2K 토큰, 꺼짐 +17K 토큰, CLI 비용 약 1/3]
keywords: [MCP 토큰 비용, MCP vs CLI, Claude Code tool search, ENABLE_TOOL_SEARCH, MCP 컨텍스트 낭비, MCP server token overhead, MCP vs CLI token cost]
sources:
  - https://code.claude.com/docs/en/agent-sdk/tool-search
  - https://code.claude.com/docs/en/mcp
  - https://platform.claude.com/docs/en/build-with-claude/prompt-caching
  - https://github.com/modelcontextprotocol/servers
  - https://anthropic.com/engineering/advanced-tool-use
---

> **TL;DR** — Claude Code 2.1.358에서 공식 예제 MCP 서버 4개를 붙였더니, 기본값(tool search 켜짐)에서는 요청 1건당 입력 토큰이 **+2,213** 늘었고, tool search를 끄면 **+17,072** 늘었습니다. 도구 정의를 미리 다 싣지 않고 필요할 때 불러오는 tool search 덕분에 "MCP는 컨텍스트를 잡아먹는다"는 말은 기본 설정에선 많이 약해졌습니다. 다만 같은 파일 줄 세기 작업은 CLI(`wc`)가 2턴·$0.0070, MCP가 3턴·$0.0213으로 CLI가 쌌습니다. MCP 쪽은 도구 스키마를 불러오는 턴이 하나 더 들었습니다.

> **EN summary** — I attached zero, one, two and four reference MCP servers to Claude Code 2.1.358 and recorded the input tokens of a trivial prompt, with tool search on (the default) and off. With tool search on, four servers added about 2,200 input tokens per request; with it off, they added about 17,000. For the same small task, counting lines in a file, the CLI route (Bash wc) took two turns and cost less than a third of the MCP route, which spent an extra turn loading the tool schema. Samples are small, so treat the numbers as a direction, not a benchmark.

![MCP 서버 개수별 입력 토큰 증가 막대 그래프 / Bar chart of extra input tokens by number of MCP servers](images/mcp-vs-cli-token-cost-measured/fig1.png)

## 이 글에서 다루는 것

- MCP 서버를 붙일 때 요청마다 고정으로 늘어나는 입력 토큰이 얼마인지
- Claude Code의 tool search(도구 지연 로드)를 켰을 때와 껐을 때의 차이
- 같은 작업을 CLI 명령과 MCP 도구로 했을 때의 턴 수·토큰·비용
- 대상 독자: 에이전트에 MCP 서버를 여러 개 붙이려는 개발자, 에이전트 운영 비용을 잡아야 하는 팀

## 왜 MCP가 토큰을 많이 쓴다는 말이 나오나요?

모델은 도구를 쓰려면 도구의 이름, 설명, 입력 스키마를 프롬프트로 받아야 한다. MCP 서버 하나가 도구를 10개 넘게 내놓기도 하니, 서버를 여러 개 붙이면 질문과 상관없이 매 요청에 도구 설명이 실린다. 영어권에는 "MCP 대신 CLI를 쓰면 토큰이 몇십 배 준다"는 비교 글이 여럿 있는데, 수치가 글마다 크게 다르다. 캐싱을 켰는지, 도구를 미리 실었는지 같은 조건이 다르기 때문이다.

Claude Code는 이 문제에 대해 **tool search**를 쓴다. 문서에 따르면 tool search가 켜지면 MCP 도구 정의를 처음부터 컨텍스트에 싣지 않고, 모델이 필요할 때 검색해서 불러온다. `ENABLE_TOOL_SEARCH=false`로 끄면 모든 도구 정의가 매 턴 컨텍스트에 실린다([Claude Code: Tool search](https://code.claude.com/docs/en/agent-sdk/tool-search)). Anthropic 엔지니어링 블로그도 많은 도구를 다룰 때 도구를 필요할 때 찾는 방식을 소개한다([Advanced tool use](https://anthropic.com/engineering/advanced-tool-use)).

그래서 질문을 "켜진 상태와 꺼진 상태에서 각각 얼마나 늘어나나"로 바꿔서 재 봤다.

## 어떻게 측정했나요?

- **환경**: 클라우드 Linux 컨테이너, Claude Code 2.1.358, 헤드리스 모드 `claude -p --model sonnet --output-format json`
- **MCP 서버**: [modelcontextprotocol/servers](https://github.com/modelcontextprotocol/servers)의 공식 예제 4개를 npm으로 설치했다. filesystem 2.5.0, memory 2.2.4, everything 2.5.0, sequential-thinking 2.2.2.
- **격리**: `--strict-mcp-config --mcp-config <파일>`로 지정한 서버만 붙였다.
- **지표**: JSON 결과의 `usage`에서 `input_tokens + cache_creation_input_tokens + cache_read_input_tokens`를 요청의 입력 토큰으로 봤다.
- **반복**: 조건마다 2번 연달아 돌렸다. 1회차는 캐시를 쓰고, 2회차는 캐시를 읽는다.
- **총 22회**, 측정비는 약 $1.6였다.

핵심 명령은 이렇다. 서버 설정 JSON만 바꿔 가며 같은 질문을 던졌다.

```bash
claude -p "Reply with exactly: OK" --model sonnet --output-format json \
  --strict-mcp-config --mcp-config servers.json --allowedTools Read
```

tool search를 끈 조건은 명령 앞에 `ENABLE_TOOL_SEARCH=false`를 붙였다.

## 서버를 붙이면 요청마다 몇 토큰이 늘어나나요?

도구를 하나도 안 쓰는 질문("OK라고만 답해")으로 고정 비용만 봤다.

| MCP 서버 | tool search 켜짐 | 증가분 | tool search 끔 | 증가분 |
|---|---|---|---|---|
| 0개 | 30,816 | - | 47,520 | - |
| 1개 (filesystem) | 31,083 | +267 | 53,960 | +6,440 |
| 2개 (+memory) | 31,196 | +380 | 56,951 | +9,431 |
| 4개 (+everything, thinking) | 33,029 | +2,213 | 64,592 | +17,072 |

읽을 점은 세 가지다.

1. **기본값에서는 서버 증가분이 작다.** 켜짐 상태에서 서버 4개를 붙여도 기준선 대비 약 7% 늘었다. 도구 정의 대신 도구 이름 정도만 실리는 것으로 보인다.
2. **끄면 서버당 수천 토큰씩 붙는다.** filesystem 하나에 6,440토큰, 4개면 17,072토큰이다. 서버마다 도구 수와 설명 길이가 달라서 증가분이 고르지 않다.
3. **서버가 0개여도 기준선이 다르다.** 끔 상태 기준선이 47,520으로 켜짐(30,816)보다 1만 6천 토큰 넘게 크다. tool search가 MCP 도구만이 아니라 Claude Code의 일부 내장 도구 정의도 지연 로드하기 때문으로 보인다. 문서는 tool search가 등록된 모든 도구에 적용된다고 설명한다.

## 캐시가 있으면 비용 차이는 사라지나요?

토큰 수와 비용은 다르다. 프롬프트 캐싱을 쓰면 같은 앞부분을 다시 보낼 때 캐시 읽기 요금만 낸다([프롬프트 캐싱 문서](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)). 서버 4개·tool search 끔 조건의 비용은 이랬다.

- 1회차(캐시 쓰기): **$0.2590** — 켜짐 조건 1회차 $0.0639의 약 4배
- 2회차(캐시 읽기): **$0.0070** — 켜짐 조건 2회차 $0.0033의 약 2배

캐시가 따뜻하면 차이가 크게 줄지만 없어지지는 않는다. 그리고 세션을 새로 열거나, MCP 서버 구성을 바꾸거나, 캐시 유효 시간이 지나면 다시 1회차 요금이 나온다. 하루 한 번 도는 배치 작업처럼 캐시가 매번 식는 사용 방식이라면 1회차 숫자가 실제 비용에 가깝다.

## 같은 일을 CLI와 MCP로 하면 무엇이 다른가요?

500줄짜리 텍스트 파일의 줄 수를 세게 했다. CLI 조건은 `Bash(wc *)`만 허용했고, MCP 조건은 filesystem 서버 도구만 허용했다. 세 조건 모두 정답(500)을 냈다.

![CLI와 MCP로 같은 작업을 했을 때의 턴·토큰·비용 비교표 / Table comparing turns, tokens and cost for CLI vs MCP](images/mcp-vs-cli-token-cost-measured/fig2.png)

| 방식 (2회차, 캐시 따뜻함) | 턴 | 입력 토큰 합 | 출력 | 비용 |
|---|---|---|---|---|
| CLI (`wc`) | 2 | 60,292 | 57 | $0.0070 |
| MCP filesystem | 3 | 90,659 | 173 | $0.0213 |
| MCP filesystem + 서버 3개 | 3 | 96,494 | 166 | $0.0238 |

MCP가 비싼 이유는 도구 설명보다 **턴이 하나 더 들어서**다. tool search가 켜져 있으면 모델은 먼저 ToolSearch로 `read_text_file`의 스키마를 불러오고, 다음 턴에 호출한다. 턴이 하나 늘면 그때까지의 컨텍스트 전체를 한 번 더 보내야 한다. 별도로 켠 OpenTelemetry 트레이스에서도 ToolSearch 다음에 MCP 도구 span이 찍히는 순서를 확인했다. 출력 토큰도 MCP 쪽이 3배 정도 많았는데, 파일 내용을 받아서 직접 세느라 더 길게 답한 것으로 보인다.

반대로 CLI는 모델이 이미 아는 명령(`wc -l`)을 한 번에 불렀다. 모델이 잘 아는 CLI가 있고 결과가 짧다면 CLI가 유리하다.

## 그럼 MCP를 쓰지 말아야 하나요?

그렇지 않다. 이번 측정은 "모델이 이미 아는 명령으로 끝나는 작은 일"이다. 다음 경우엔 MCP가 맞다.

- **인증이 필요한 외부 시스템**: 사내 API, SaaS 등은 토큰을 셸에 노출하지 않고 서버가 들고 있는 편이 안전하다.
- **CLI가 없거나 출력이 큰 시스템**: 결과를 구조화해 필요한 필드만 돌려주면 오히려 토큰이 준다.
- **권한을 도구 단위로 끊어야 할 때**: `mcp__서버__도구` 단위로 허용 목록을 만들 수 있다([Claude Code MCP 문서](https://code.claude.com/docs/en/mcp)).

정리하면, 비용을 가르는 것은 "MCP냐 CLI냐"보다 **(1) 도구 정의를 미리 싣는가, (2) 턴이 몇 번 도는가, (3) 캐시가 살아 있는가**다.

## 흔한 함정과 주의할 점

- **tool search를 끄는 설정이 숨어 있는 경우**: 게이트웨이나 프록시 뒤에서는 기본값이 다를 수 있고, 문서도 언어판마다 설명이 엇갈린다. 내 환경 값을 직접 확인하자.
- **everything 같은 데모 서버를 상시로 붙여 두기**: 도구가 많은 서버는 tool search를 켜도 증가분이 컸다(서버 2→4개에서 +1,833).
- **1회차 숫자만 비교하기**: 콜드 실행은 앞선 실행이 남긴 캐시를 공유해 순서에 따라 값이 흔들렸다. 이번 표도 2회차 기준이다.
- **표본 수**: 조건당 2회, 모델 1개, 작업 1개다. 방향을 보는 용도이지 벤치마크가 아니다.

## 정리

- Claude Code 기본값(tool search 켜짐)에서 MCP 서버 4개의 고정 비용은 요청당 약 2,200토큰이었다.
- tool search를 끄면 같은 4개가 약 17,000토큰을 더했다. 서버를 많이 붙인다면 이 설정부터 확인하자.
- 작은 작업은 CLI가 턴이 적어 쌌다. MCP는 스키마를 불러오는 턴이 하나 더 든다.
- 그래도 인증·권한·구조화된 결과가 필요하면 MCP가 맞다. 비용은 턴 수와 캐시가 좌우한다.

## 자주 묻는 질문 (FAQ)

### MCP 서버를 많이 붙이면 응답 품질도 떨어지나요?

이번 측정에서는 세 조건 모두 정답을 냈지만, 작업이 쉬워서 판단하기 어렵다. 도구가 많으면 모델이 비슷한 이름의 도구를 헷갈릴 수 있다. 쓰지 않는 서버는 프로젝트 설정에서 빼 두는 편이 비용과 품질 양쪽에 낫다.

### tool search가 켜져 있는지 어떻게 확인하나요?

헤드리스로 MCP 도구를 쓰는 질문을 한 번 던지고 JSON 결과의 턴 수를 보거나, OpenTelemetry 트레이스에서 ToolSearch 도구 span이 찍히는지 보면 된다. 환경변수 `ENABLE_TOOL_SEARCH`가 `false`로 설정돼 있지 않은지도 확인하자.

### Does tool search remove the token cost of MCP servers?

Mostly, but not entirely. In this measurement four servers still added about 2,200 input tokens per request with tool search on, versus about 17,000 with it off. Each MCP call also needed one extra turn to load the tool schema, so a small task cost about three times more than the same task done with a CLI command.

### 측정을 직접 해 보려면 비용이 얼마나 드나요?

이번 22회 실행에 약 $1.6가 들었다. 대부분 캐시를 새로 쓰는 1회차 비용이다. 같은 조건을 연달아 돌리면 2회차는 1센트 이하로 끝난다.

## 참고 자료

- [Claude Code: Tool search](https://code.claude.com/docs/en/agent-sdk/tool-search)
- [Claude Code: Connect to tools via MCP](https://code.claude.com/docs/en/mcp)
- [Prompt caching (Claude Platform docs)](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)
- [modelcontextprotocol/servers (공식 예제 서버)](https://github.com/modelcontextprotocol/servers)
- [Anthropic Engineering: Advanced tool use](https://anthropic.com/engineering/advanced-tool-use)

---

AI 컨설턴트로 기업 현장에 에이전트를 붙이는 일을 합니다. 이 글의 수치는 2026년 12월 25일 클라우드 Linux 컨테이너에서 측정 스크립트로 잰 값이고, 버전·서버 구성이 바뀌면 달라질 수 있습니다.
