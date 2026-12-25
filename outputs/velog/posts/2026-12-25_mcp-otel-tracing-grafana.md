---
title: "Claude Code MCP 호출 OpenTelemetry 추적: span 구조와 traceparent 실측"
description: "Claude Code의 OTel 트레이스를 켜고 MCP 도구 호출 하나가 남기는 span, 이벤트, 메트릭을 실제로 받아 봤습니다. traceparent가 어디까지 이어지는지와 Grafana로 보내는 설정도 정리했습니다."
tags: [OpenTelemetry, MCP, ClaudeCode, 관측성, Grafana]
series: "AI 에이전트 실무"
slug: mcp-otel-tracing-grafana
title_en: "Tracing Claude Code MCP calls with OpenTelemetry: span tree and traceparent, measured"
thumb_title: "MCP 호출을 OpenTelemetry로 추적하기"
thumb_sub: "span 구조와 traceparent 전파 실측"
thumb_points: [span 트리, TRACEPARENT 상속, toolUseId 상관 연결]
keywords: [MCP OpenTelemetry, Claude Code OpenTelemetry, Claude Code 트레이스, MCP 트레이싱, traceparent MCP, LLM 관측성, Claude Code OTEL_TRACES_EXPORTER, Grafana LGTM]
sources:
  - https://code.claude.com/docs/en/monitoring-usage
  - https://code.claude.com/docs/en/agent-sdk/observability
  - https://raw.githubusercontent.com/open-telemetry/semantic-conventions-genai/main/docs/gen-ai/gen-ai-agent-spans.md
  - https://grafana.com/docs/opentelemetry/docker-lgtm/
  - https://code.claude.com/docs/en/mcp
---

> **TL;DR** — Claude Code는 환경변수 두 개(`CLAUDE_CODE_ENABLE_TELEMETRY=1`, `CLAUDE_CODE_ENHANCED_TELEMETRY_BETA=1`)만 켜면 OTLP로 트레이스·로그·메트릭을 내보냅니다. MCP 도구 호출 하나는 `claude_code.interaction` 아래 `claude_code.tool` span으로 찍히고 도구 이름, 호출 ID, 실행 시간이 붙습니다. 부모 프로세스의 `TRACEPARENT` 환경변수는 이어받아 배치 작업 trace에 붙일 수 있었지만, MCP 서버로 가는 `tools/call` 요청에는 traceparent가 실리지 않았습니다. 서버 쪽 로그는 `toolUseId`로 이어 붙여야 합니다.

> **EN summary** — I turned on Claude Code's OpenTelemetry export (version 2.1.358) and captured what one MCP tool call actually emits. Traces, logs and metrics all arrived over OTLP/HTTP. The MCP call showed up as a claude_code.tool span under claude_code.interaction, with the tool name, the tool call id and its duration, next to llm_request spans that carry token counts. A TRACEPARENT environment variable from the parent process was honored, so a batch job can own the trace. The tools/call request the MCP server received carried only a toolUseId in _meta and no traceparent, so server-side logs must be correlated by that id.

![MCP 파일 읽기 1회의 span 트리 / Span tree for one MCP file read](images/mcp-otel-tracing-grafana/fig1.png)

## 이 글에서 다루는 것

- Claude Code에서 OpenTelemetry 트레이스를 켜는 최소 설정
- MCP 도구 호출 하나가 남기는 span 트리, 이벤트, 메트릭의 실제 이름과 속성
- `traceparent`가 부모 프로세스 → Claude Code → MCP 서버 중 어디까지 이어지는지
- 받은 데이터를 Grafana(Tempo·Loki·Prometheus)로 보내는 로컬 구성
- 대상 독자: 감사·비용 추적 요건이 있는 곳에 에이전트를 붙이는 개발자, 플랫폼·관측성 팀

## 왜 에이전트 호출을 트레이스로 봐야 하나요?

에이전트는 한 번의 요청 안에서 모델 호출과 도구 호출을 여러 번 오간다. 로그만 보면 "느렸다", "비쌌다"는 알 수 있어도 어느 단계 때문인지는 알기 어렵다. 트레이스로 보면 모델 호출, 권한 대기, 도구 실행이 시간 순서와 부모·자식 관계로 펼쳐진다. 감사가 필요한 곳에서는 "어떤 도구를 어떤 입력으로 언제 불렀나"를 남기는 기록으로도 쓸 수 있다.

OpenTelemetry는 생성형 AI용 시맨틱 컨벤션을 따로 정하고 있다. 에이전트 실행은 `invoke_agent`, 도구 실행은 `execute_tool` 같은 `gen_ai.operation.name` 값으로 구분한다. 이 컨벤션은 아직 Development 상태라 이름이 바뀔 수 있다([OTel GenAI agent spans](https://raw.githubusercontent.com/open-telemetry/semantic-conventions-genai/main/docs/gen-ai/gen-ai-agent-spans.md)).

## Claude Code에서 트레이스를 어떻게 켜나요?

공식 문서 기준으로 메트릭과 로그 이벤트는 `CLAUDE_CODE_ENABLE_TELEMETRY=1`이면 나오고, 트레이스는 베타라서 `CLAUDE_CODE_ENHANCED_TELEMETRY_BETA=1`을 더 켜야 한다. 내보낼 곳은 `OTEL_*_EXPORTER`와 OTLP 엔드포인트로 정한다([Claude Code 모니터링 문서](https://code.claude.com/docs/en/monitoring-usage)).

```bash
export CLAUDE_CODE_ENABLE_TELEMETRY=1
export CLAUDE_CODE_ENHANCED_TELEMETRY_BETA=1
export OTEL_TRACES_EXPORTER=otlp OTEL_METRICS_EXPORTER=otlp OTEL_LOGS_EXPORTER=otlp
export OTEL_EXPORTER_OTLP_PROTOCOL=http/json
export OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4318
export OTEL_LOG_TOOL_DETAILS=1   # 도구 입력까지 기록(민감정보 주의)
```

주의할 점이 두 가지 있다. 문서에 따르면 저장소의 `.claude/settings.json`에 넣은 OTel 내보내기 설정은 무시되므로 사용자 설정이나 관리 설정, 환경변수로 줘야 한다. 그리고 처음 확인할 때는 exporter를 `console`로 두면 터미널에 바로 찍혀서 편하다.

## 측정은 어떻게 했나요?

- **환경**: 클라우드 Linux 컨테이너, Claude Code 2.1.358, `claude -p --model sonnet`
- **MCP 서버**: 공식 예제 filesystem 서버(2.5.0, stdio), 그리고 받은 JSON-RPC 요청을 그대로 파일에 적는 30줄짜리 echo MCP 서버
- **수집기**: 127.0.0.1:4318에서 OTLP/HTTP 요청을 받아 파일로 저장하는 작은 Python 수신기. 컨테이너에 Docker 데몬이 없어서 Grafana 이미지는 띄우지 못했다. 그래서 아래 Grafana 구성은 공식 문서 기준이다.
- **작업**: "파일을 filesystem 도구로 읽고 줄 수를 답해" 한 번

수신기에는 `/v1/traces`, `/v1/logs`, `/v1/metrics` 세 경로로 모두 데이터가 들어왔다.

## MCP 도구 호출 하나가 어떤 span을 남기나요?

맨 위 그림이 실제로 받은 트리다. 요약하면 이렇다.

- `claude_code.interaction`(2,238 ms, `invoke_agent`)이 한 번의 사용자 요청 전체다.
- 그 아래 `claude_code.llm_request`(chat)가 세 번 찍혔다. 각각 794·857·514 ms였다.
- `claude_code.tool`이 두 번 찍혔다. 첫 번째는 ToolSearch(2 ms)로, 지연 로드된 MCP 도구 스키마를 불러오는 단계다. 두 번째가 실제 MCP 호출 `mcp__fs__read_text_file`(13 ms)이다.
- 각 tool span 아래에 `tool.blocked_on_user`(권한 확인 대기)와 `tool.execution`(실행)이 따로 있다.

시간 대부분은 모델 호출이었고 MCP 도구 실행은 13 ms였다. 에이전트가 느리다면 도구보다 턴 수를 먼저 의심해야 한다는 뜻이다.

span 속성 중 쓸모 있는 것은 이렇다.

| span | 주요 속성 |
|---|---|
| `claude_code.tool` | `tool_name`(mcp__fs__read_text_file), `gen_ai.tool.name`(read_text_file), `gen_ai.tool.call.id`, `gen_ai.operation.name=execute_tool`, `duration_ms` |
| `claude_code.llm_request` | `gen_ai.request.model`, `input_tokens`, `output_tokens`, `duration_ms`, `gen_ai.tool.definitions` |
| `claude_code.interaction` | `gen_ai.operation.name=invoke_agent`, `gen_ai.conversation.id` |

MCP 도구는 `tool_name_safe` 속성이 `mcp_other`로 뭉개져 찍혔다. 대시보드에서 서버·도구별로 나누려면 `tool_name`이나 `gen_ai.tool.name`으로 묶어야 한다. 문서의 일부 언어판은 `tool.blocked_on_user`와 `tool.execution` span이 더 상세한 베타 설정에서만 나온다고 설명하는데, 이 버전에서는 ENHANCED 플래그만으로 나왔다. 베타라서 버전마다 달라질 수 있다.

## 로그 이벤트와 메트릭에는 무엇이 남나요?

로그 이벤트로는 `user_prompt`, `api_request`, `tool_decision`, `tool_result`, `mcp_server_connection`, `assistant_response` 등이 들어왔다.

- `api_request`: `cost_usd`, `input_tokens`, `cache_read_tokens`, `cache_creation_tokens`, `ttft_ms`(첫 토큰까지 시간)
- `mcp_server_connection`: `server_name`, `transport_type=stdio`, `status=connected`, `duration_ms`(이번엔 183 ms)
- `tool_result`: `success`, `duration_ms`, 그리고 `OTEL_LOG_TOOL_DETAILS=1`이면 `tool_input` 원문

메트릭은 `claude_code.session.count`, `claude_code.token.usage`, `claude_code.cost.usage`, `claude_code.active_time.total`이 나왔다. 비용 대시보드는 메트릭으로, 개별 호출 분석은 트레이스와 `api_request` 이벤트로 나눠 보면 된다.

한 가지 꼭 알아 둘 점이 있다. **이벤트 속성에 사용자 이메일, 계정 ID, 조직 ID가 기본으로 붙는다.** 외부 SaaS 백엔드로 보낼 때는 Collector에서 속성을 지우거나 해시하는 처리를 넣자.

## traceparent는 어디까지 이어지나요?

![trace 컨텍스트가 배치 스크립트에서 Claude Code까지는 이어지고 MCP 서버로는 넘어가지 않는 흐름도 / Flow showing the trace context reaching Claude Code but not the MCP server](images/mcp-otel-tracing-grafana/fig2.png)

**부모 → Claude Code: 이어진다.** `TRACEPARENT=00-1111…1111-2222222222222222-01`을 주고 실행했더니 모든 span의 traceId가 `1111…`이 됐고, `claude_code.interaction`의 부모가 `2222…`로 잡혔다. 매일 도는 배치 스크립트가 trace를 하나 열고 그 아래에 Claude Code 실행을 붙일 수 있다는 뜻이다.

**Claude Code → MCP 서버: 이어지지 않았다.** echo 서버가 받은 `tools/call` 요청은 이랬다.

```json
{"method":"tools/call","params":{"name":"echo","arguments":{"text":"hi"},
 "_meta":{"claudecode/toolUseId":"toolu_01AC…","progressToken":2}}}
```

`_meta`에 `traceparent`가 없다. MCP 서버가 자기 span을 만들어도 같은 trace에 자동으로 붙지 않는다. 대신 `claudecode/toolUseId` 값이 Claude Code 쪽 tool span의 `gen_ai.tool.call.id`와 같다. 서버 로그나 span 속성에 이 값을 남기면 백엔드에서 조인할 수 있다. stdio 서버라면 환경변수로 trace를 넘기는 방법도 생각할 수 있지만, 서버 프로세스는 세션 시작 때 한 번 뜨므로 호출 단위 trace와는 맞지 않는다.

## Grafana로 보려면 어떻게 구성하나요?

로컬 확인용으로는 Grafana가 배포하는 `grafana/otel-lgtm` 이미지 하나면 된다. OTel Collector가 4317(gRPC)·4318(HTTP)에서 받아 트레이스는 Tempo, 로그는 Loki, 메트릭은 Prometheus로 넘기고, Grafana는 3000번 포트에 뜬다([Grafana docker-otel-lgtm 문서](https://grafana.com/docs/opentelemetry/docker-lgtm/)). 공식 문서는 개발·데모·테스트용이라고 밝힌다.

```bash
docker run --name lgtm -p 3000:3000 -p 4317:4317 -p 4318:4318 --rm -ti grafana/otel-lgtm
```

위 환경변수의 엔드포인트를 `http://localhost:4318`로 두면 이 이미지로 그대로 들어간다. 이 부분은 이번 컨테이너에서 실행하지 못했으니, 직접 띄울 때는 Tempo 검색에서 `service.name=claude-code`로 먼저 찾아보자.

## 흔한 함정과 주의할 점

- **`.claude/settings.json`에 OTel 설정을 넣고 기다리기**: 저장소 설정의 내보내기 값은 무시된다.
- **`OTEL_LOG_TOOL_DETAILS=1`을 운영에 그대로 켜기**: 도구 입력 원문(파일 경로, 명령, 쿼리)이 남는다.
- **식별자 그대로 내보내기**: 이메일·계정 ID가 이벤트 속성에 들어 있다.
- **MCP 서버 span이 자동으로 붙을 거라 기대하기**: 이번 버전에선 traceparent가 서버로 가지 않았다. `toolUseId`로 잇자.
- **베타 span 이름에 대시보드를 고정하기**: 트레이스는 베타이고 GenAI 컨벤션도 Development 상태다.

## 정리

- 환경변수 몇 개로 Claude Code가 OTLP 트레이스·로그·메트릭을 내보낸다.
- MCP 호출은 `claude_code.tool` span으로 찍히고 도구 이름·호출 ID·실행 시간이 붙는다. 시간 대부분은 모델 호출이었다.
- 부모의 `TRACEPARENT`는 이어받지만 MCP 서버로는 넘기지 않았다. 서버 쪽은 `toolUseId`로 상관 연결한다.
- 로컬에서는 `grafana/otel-lgtm` 하나로 Tempo·Loki·Prometheus를 한 번에 띄울 수 있다.

## 자주 묻는 질문 (FAQ)

### 트레이스를 켜면 Claude Code가 느려지나요?

이번 측정은 한 번씩만 돌려서 성능 영향은 재지 않았다. OTel SDK는 보통 신호를 모아 일정 간격으로 보내므로, 영향이 궁금하다면 켠 상태와 끈 상태의 실행 시간을 여러 번 재서 비교하자.

### MCP 서버 쪽에서도 같은 trace에 span을 붙이려면 어떻게 하나요?

이번 버전에서는 요청에 traceparent가 없어서 자동으로는 안 된다. 서버에서 `params._meta["claudecode/toolUseId"]`를 span 속성이나 로그 필드로 남기고, 백엔드에서 Claude Code tool span의 `gen_ai.tool.call.id`와 조인하는 방법이 현실적이다.

### Does Claude Code propagate the trace context to MCP servers?

Not in version 2.1.358 as measured here. Claude Code honored a TRACEPARENT environment variable from its parent process, but the tools/call request the MCP server received had only claudecode/toolUseId and progressToken in _meta. Use that toolUseId, which matches gen_ai.tool.call.id on the tool span, to correlate server-side logs.

### 비용 추적에는 무엇을 쓰는 게 좋나요?

전체 추세는 `claude_code.cost.usage` 메트릭, 호출 단위 분석은 `api_request` 이벤트의 `cost_usd`와 캐시 토큰 필드가 편하다. 헤드리스 실행이라면 JSON 결과의 `total_cost_usd`를 따로 남겨 교차 확인하자.

## 참고 자료

- [Claude Code: Monitoring usage (OpenTelemetry)](https://code.claude.com/docs/en/monitoring-usage)
- [Claude Agent SDK: Observability](https://code.claude.com/docs/en/agent-sdk/observability)
- [OpenTelemetry GenAI agent spans (semantic conventions)](https://raw.githubusercontent.com/open-telemetry/semantic-conventions-genai/main/docs/gen-ai/gen-ai-agent-spans.md)
- [Grafana: Docker OpenTelemetry LGTM](https://grafana.com/docs/opentelemetry/docker-lgtm/)
- [Claude Code: Connect to tools via MCP](https://code.claude.com/docs/en/mcp)

---

AI 컨설턴트로 기업 현장에 에이전트를 붙이는 일을 합니다. 이 글의 span·이벤트 이름과 수치는 2026년 12월 25일 클라우드 Linux 컨테이너에서 Claude Code 2.1.358로 받은 값이고, Grafana 화면은 직접 띄우지 못해 공식 문서 기준으로 적었습니다.
