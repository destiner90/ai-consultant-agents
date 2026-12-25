# MCP 서버 개수와 Claude Code 입력 토큰 측정 (2026-12-25)

- 환경: 클라우드 Linux 컨테이너, Claude Code 2.1.358, `claude -p --model sonnet`(claude-sonnet-5-6), `--strict-mcp-config`
- MCP 서버(npm, @modelcontextprotocol): server-filesystem 2.5.0, server-memory 2.2.4, server-everything 2.5.0, server-sequential-thinking 2.2.2
- 재현: `npm i` 위 4개 → `python3 run.py <node_modules 경로>` (raw.jsonl 생성, 22회, 총 약 $1.6)
- 각 조건 2회씩 연속 실행. 1회차 = 캐시 쓰기(cw) 발생, 2회차 = 캐시 읽기(cr)만. 표본이 2라 분산은 측정 못 함.
- "컨텍스트" = input + cache_creation + cache_read (요청 1건의 입력 토큰 합)

## 1. 도구를 안 쓰는 질문("OK"라고만 답해)에서의 고정 비용

| MCP 서버 | tool search 기본(켜짐) 컨텍스트 | 증가분 | tool search 끔(`ENABLE_TOOL_SEARCH=false`) | 증가분 |
|---|---|---|---|---|
| 0 | 30,816 | - | 47,520 | - |
| 1 (fs) | 31,083 | +267 | 53,960 | +6,440 |
| 2 (+memory) | 31,196 | +380 | 56,951 | +9,431 |
| 4 (+everything, thinking) | 33,029 | +2,213 | 64,592 | +17,072 |

비용(1회차 캐시 쓰기 / 2회차 캐시 읽기): 4개·기본 $0.0639 / $0.0033, 4개·끔 $0.2590 / $0.0070, 0개·기본 $0.0691 / $0.0031
(0개 기본 1회차는 직전 캐시가 없어 cw가 더 컸다. 1회차끼리의 비교는 캐시 상태에 따라 흔들린다.)

## 2. 같은 일(500줄 파일 줄 수 세기), 2회차(캐시 따뜻함) 기준

| 방식 | 턴 수 | 컨텍스트 합(모든 턴) | 출력 | 비용 |
|---|---|---|---|---|
| CLI (`Bash(wc *)`만 허용) | 2 | 60,292 | 57 | $0.0070 |
| MCP filesystem만 | 3 | 90,659 | 173 | $0.0213 |
| MCP filesystem (+서버 3개 더) | 3 | 96,494 | 166 | $0.0238 |

MCP 쪽이 1턴 더 많은 이유: 지연 로드된 MCP 도구 스키마를 ToolSearch로 먼저 불러온 뒤 호출했다(트레이스에서 ToolSearch → mcp__fs__read_text_file 순서 확인, ../2026-12-25_mcp-otel/).
1회차(콜드): CLI $0.124, MCP fs $0.136, MCP fs+3 $0.080 — 앞선 실행이 남긴 캐시 접두부를 공유해 순서 효과가 커서 비교에 쓰지 않는다.

## 해석 한계
- 서버 4개, 모델 1개, 작업 1개, 반복 2회. 일반화 금지.
- 서버별 도구 수·설명 길이에 따라 증가분이 다르다(everything 서버가 큰 편).
- Claude Code 버전에 따라 tool search 기본값이 달라질 수 있다.
