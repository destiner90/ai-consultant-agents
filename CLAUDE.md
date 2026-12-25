# AI 컨설턴트 에이전트 워크스페이스

이 폴더는 AI 컨설턴트/FDE(Forward Deployed Engineer) 업무를 돕는 에이전트 모음이다.
Claude Code에서 이 폴더를 열면 아래 서브에이전트와 스킬이 자동으로 로드된다.

## 사용자
- 직무: AI 컨설턴트, 고객사 현장에 투입되는 FDE 역할 병행
- 산출물 언어: 기본 한국어. 학회 논문은 투고처 언어(대개 영어)를 따른다.

## 에이전트 (`.claude/agents/`)
| 이름 | 하는 일 | 결과 저장 위치 |
|---|---|---|
| `proposal-writer` | 컨설팅 제안서·SOW·보고서 초안 | `outputs/proposals/` |
| `tech-radar` | 신기술 동향 + FDE 필요 기술 정리 | `outputs/tech-radar/` |
| `paper-writer` | 학회 논문 기획·초안·투고 준비 | `outputs/papers/` |
| `critic-reviewer` | 위 산출물을 고객/심사위원 관점에서 비판 검토 | 원본 옆 `*.review.md` |
| `knowledge-graph` | 산출물에서 개념을 뽑아 지식그래프 노트로 정리, 그래프에서 자료 꺼내기 | `graph/` |
| `blog-writer` | 인사이트를 네이버 블로그 글로 작성, 요청 시 임시저장(발행 안 함) | `outputs/blog/` |
| `trend-scout` | velog 주제 후보 10개 수집·채점, 상위 5개를 대기열에 추가 | `outputs/velog/candidates/`, `queue.md` |
| `velog-writer` | 대기열 1순위로 GEO(AI 검색 노출) 형식 velog 글 작성, 게이트 통과까지 | `outputs/velog/posts/` |
| `velog-writer-lite` | velog-writer의 Sonnet 저비용판. 월 예산이 빠듯할 때 자동 선택 | `outputs/velog/posts/` |
| `shorts-writer` | velog 글 하나를 해외(영어권) 시청자용 YouTube Shorts 대본 JSON으로 변환 | `outputs/shorts/scripts/` |
| `roblox-director` | 사용자 PC의 Roblox Studio(공식 MCP)에 촬영용 장면 스크립트를 넣고 Play 시작. `scripts/roblox_shoot.py`가 부른다 | Studio 안 (영상: `outputs/shorts/videos/roblox-*`) |

## 공통 규칙
- 사실·수치·인용에는 출처(URL 또는 `knowledge/` 파일 경로)를 단다. 출처 없는 수치는 `[확인 필요]`로 표시한다.
- 고객사 기밀(`knowledge/company/`, `knowledge/past-proposals/`)은 웹 검색 질의에 넣지 않는다.
- 산출물 파일명: `YYYY-MM-DD_<주제>.md`
- 자료를 찾을 때는 `graph/_index.md`(지식그래프 목차)부터 보고, 노트의 `sources` 원문으로 근거를 확인한다.
- 네이버 블로그는 임시저장까지만 한다. 발행은 사람이 한다.
- velog는 사용자가 정한 예외다: `scripts/daily_velog.sh`가 하루 1회, `velog_budget.py`가 월 예산 안에서 쓸지·어떤 모델로 쓸지 정하고, `velog_gate.py`를 통과한 글만 발행한다. 에이전트가 직접 업로드하지 않는다.
- YouTube 쇼츠는 `scripts/daily_shorts.sh`가 만든다(예산·간격: `config/shorts.json`, `shorts_plan.py`). 업로드는 항상 비공개이고 공개 전환은 사람이 YouTube Studio에서 한다. 에이전트는 대본만 쓰고 영상 제작·업로드 명령을 실행하지 않는다.
- Roblox 쇼츠는 사용자가 만든 촬영용 장소 안에서만 찍는다. 남의 게임에 봇·자동 조작을 쓰지 않고, 에이전트는 Studio에서 게임 공개(Publish)를 하지 않는다.
- 존재하지 않는 논문·통계·고객 사례를 만들어내지 않는다. 모르면 모른다고 쓴다.
