# Claude Code + MCP 호출의 OpenTelemetry 신호 확인 (2026-12-25)

- 환경: 클라우드 Linux 컨테이너, Claude Code 2.1.358, sonnet, MCP server-filesystem 2.5.0(stdio), 직접 만든 echo MCP 서버(echo_mcp.py)
- 수집기: Grafana/Collector 대신 로컬 OTLP/HTTP 수신기(otlp_sink.py, 127.0.0.1:4318, http/json)로 받은 내용을 셌다. 컨테이너에 Docker 데몬이 없어 grafana/otel-lgtm은 실행하지 못했다.
- 원본 로그에는 계정 식별자가 들어 있어 저장소에 넣지 않았다(아래는 요약).

## 설정
CLAUDE_CODE_ENABLE_TELEMETRY=1, CLAUDE_CODE_ENHANCED_TELEMETRY_BETA=1(트레이스), OTEL_TRACES_EXPORTER/OTEL_METRICS_EXPORTER/OTEL_LOGS_EXPORTER=otlp, OTEL_EXPORTER_OTLP_PROTOCOL=http/json, OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4318, OTEL_LOG_TOOL_DETAILS=1(tool_input 기록)

## 관찰 1: 수신 경로
/v1/traces, /v1/metrics, /v1/logs 세 경로로 모두 들어왔다.

## 관찰 2: span 트리 (MCP 파일 읽기 1회)
```
claude_code.interaction (invoke_agent)            2238ms
├─ claude_code.llm_request (chat)                   794ms
├─ claude_code.tool  ToolSearch (execute_tool)        2ms
│  ├─ claude_code.tool.blocked_on_user               0.7ms
│  └─ claude_code.tool.execution                     1.2ms
├─ claude_code.llm_request                          857ms
├─ claude_code.tool  mcp__fs__read_text_file         13ms
│  ├─ claude_code.tool.blocked_on_user               1.2ms
│  └─ claude_code.tool.execution                    11.2ms
└─ claude_code.llm_request                          514ms
```
- tool span 속성: tool_name=mcp__fs__read_text_file, tool_name_safe=mcp_other, gen_ai.operation.name=execute_tool, gen_ai.tool.name=read_text_file, gen_ai.tool.call.id=toolu_…, duration_ms
- llm_request span 속성: gen_ai.request.model, input_tokens, output_tokens, duration_ms, gen_ai.tool.definitions(도구 이름 목록)
- 문서는 tool.blocked_on_user/tool.execution이 상세 베타 플래그에서만 나온다고 하나, 이 버전에선 ENHANCED 플래그만으로 나왔다.

## 관찰 3: 이벤트(로그) 이름
user_prompt, api_request(cost_usd, cache_read_tokens, cache_creation_tokens, ttft_ms), tool_decision, tool_result(tool_input, 크기), mcp_server_connection(server_name, transport_type=stdio, duration_ms=183, status=connected), assistant_response, hook_* 등
메트릭: claude_code.session.count, claude_code.token.usage, claude_code.cost.usage, claude_code.active_time.total

## 관찰 4: traceparent 전파
- 부모 프로세스의 TRACEPARENT 환경변수(00-1111…-2222…-01)를 주면 모든 span의 traceId가 1111…이 되고 interaction span의 parent가 2222…가 됐다 → 배치 스크립트의 trace 아래에 Claude Code 실행을 붙일 수 있다.
- MCP 서버가 받은 tools/call 요청의 params._meta에는 `claudecode/toolUseId`와 `progressToken`만 있었고 traceparent는 없었다 → 서버 쪽 span을 같은 trace에 자동으로 잇지는 못한다. toolUseId(= span의 gen_ai.tool.call.id)로 상관 연결해야 한다.
