# AI 컨설턴트 에이전트 3종 (+검토 에이전트)

| 에이전트 | 역할 | 기본 모델 |
|---|---|---|
| `proposal-writer` | 컨설팅 제안서·SOW·보고서 | Opus 5.5 |
| `tech-radar` | 신기술 동향 + FDE 필요 기술·학습 로드맵 | Sonnet 5.5 |
| `paper-writer` | 학회 투고처 선정 → 초안 → 투고 점검 → rebuttal | Opus 5.5 |
| `critic-reviewer` | 위 산출물을 평가위원·심사위원 관점으로 검토 | Sonnet 5.5 |
| `knowledge-graph` | 산출물을 지식그래프(Obsidian 노트)로 정리, 필요할 때 자료 꺼내기 | Sonnet 5.5 |
| `blog-writer` | 네이버 블로그 글 작성 + Playwright 임시저장 (발행 안 함) | Sonnet 5.5 |

모델은 각 `.claude/agents/*.md`의 `model:` 줄만 바꾸면 된다.

## 1. 구현 방식: 무엇이 가장 좋은가

| 방식 | 장점 | 단점 | 판단 |
|---|---|---|---|
| **A. Claude Code 서브에이전트 + 스킬** (이 저장소) | 코드가 거의 없음(마크다운 파일). 파일 읽기·쓰기·웹검색 도구 내장. 구독 정액으로 사용 가능 | 대화형 위주. 무인 자동화는 `claude -p` 스크립트로 해결 | **권장: 지금 바로 시작** |
| B. Claude Agent SDK (Python/TS) | A와 같은 하네스를 코드로 제어, 사내 시스템 연동 쉬움 | 개발·유지보수 필요, API 종량 과금 | A가 한계에 닿으면 이전 |
| C. Claude Managed Agents | Anthropic이 실행 환경 호스팅, 스케줄 배포 내장 | 베타, 토큰 + 세션 $0.08/시간, 세션 기록이 클라우드에 남음 | 팀 공유·서버 자동화가 필요할 때 |
| D. 로컬 오픈모델(Ollama 등) | 데이터가 밖으로 나가지 않음 | GPU 구입비, 제안서·논문 품질 격차, 웹 리서치 직접 구현 | 기밀 데이터 전처리 등 보조용 |

**결론:** A로 시작해서 실제 사용량을 측정(`logs/usage.jsonl`)한 다음, 측정값을 보고 구독 플랜이나 API 중 하나를 고른다. 고객 기밀 문서를 외부로 보낼 수 없는 과제에만 D를 보조로 붙인다.

## 2. 설치 (내 PC)

```bash
npm install -g @anthropic-ai/claude-code
```

```bash
cd ai-consultant-agents && claude
```

처음 실행할 때 claude.ai 구독 계정으로 로그인한다(Pro/Max/Ultra). API 종량 과금으로 쓰려면 Console 계정으로 로그인하거나 `ANTHROPIC_API_KEY`를 설정한다.

## 3. 사용법

대화형 (Claude Code 안에서):
```
proposal-writer 에이전트로 knowledge/rfp_A사.pdf 기반 제안서 초안 만들어줘
tech-radar로 이번 주 브리핑
paper-writer로 지난 RAG 프로젝트를 산업 트랙 논문으로 기획해줘
critic-reviewer로 outputs/proposals/2026-12-19_A사_문서AI.md 검토
```

무인 실행 + 비용 기록:
```bash
scripts/run_agent.sh tech-radar "이번 주 AI 에이전트 분야 주간 브리핑" 4
```

```bash
python3 scripts/cost_report.py
```

테크 레이더 조사 범위는 `knowledge/radar_focus.md`에서 정한다. "직접 지정" 절은 내가 고치고, "자동" 절은 에이전트가 최근 제안서에서 뽑은 기술과 다음 주 추적 항목으로 매번 갱신한다.

매주 월요일 오전 8시 자동 실행 (macOS/Linux cron):
```bash
(crontab -l 2>/dev/null; echo "0 8 * * 1 $PWD/scripts/weekly_radar.sh") | crontab -
```
Windows는 작업 스케줄러에서 WSL 또는 Git Bash로 `scripts/weekly_radar.sh`를 등록한다.

### 지식그래프 (Obsidian)
1. [Obsidian](https://obsidian.md)을 설치한다(무료).
2. "보관함 열기"에서 이 저장소 폴더를 고른다. 그래프 뷰에는 `graph/` 노트만 종류별 색으로 보인다(`.obsidian/graph.json`).
3. 새 결과물이 생기면 Claude Code에서 `knowledge-graph로 그래프 갱신해줘`라고 요청한다.
4. 자료가 필요할 때는 `knowledge-graph로 제조업 RAG 제안할 때 쓸 근거 꺼내줘`처럼 요청한다.

Obsidian 없이 보려면 `graph/graph.html`을 브라우저로 연다. 검사와 재생성은 아래 명령으로 한다.
```bash
python3 scripts/graph_tool.py check
```

```bash
python3 scripts/graph_tool.py html
```

### 네이버 블로그 자동화
처음 한 번 Playwright를 설치하고 로그인한다. 로그인은 자동화 전용 브라우저 프로필(`~/.ai-consultant-agents/naver-profile`)에 직접 한다. 내 크롬의 쿠키나 키체인은 읽지 않는다.
```bash
npm install && npx playwright install chromium
```

```bash
npm run blog:login
```

글 작성은 Claude Code 안에서 요청한다. 예: `blog-writer로 이번 주 테크 레이더를 블로그 글로 써주고 임시저장까지 해줘`. 스크립트를 직접 실행해도 된다.
```bash
node scripts/naver_blog_draft.mjs draft outputs/blog/<글>.md --dry-run
```

```bash
node scripts/naver_blog_draft.mjs draft outputs/blog/<글>.md
```
임시저장이 끝나면 브라우저가 열린 채로 남는다. 내용을 확인한 뒤 태그를 넣고 직접 발행한다. 블로그 ID는 `.claude/skills/naver-blog-post/references/profile.md`에 적는다.

### velog 하루 1회 자동 발행
흐름은 이렇다. `trend-scout`가 주제 후보를 찾아 점수를 매기고 `outputs/velog/queue.md`에 쌓는다. `velog-writer`가 1순위로 글을 쓴다. `velog_gate.py`가 형식을 검사하고, 통과한 글만 `velog_publish.mjs`가 올린다. `daily_velog.sh`가 이 과정을 하루 한 번 묶어서 돌린다.

**1) 로그인은 한 번, 직접 한다.** 비밀번호를 파일이나 채팅에 넣지 않는다. 전용 브라우저 프로필(`~/.ai-consultant-agents/velog-profile`)에 로그인 상태가 남는다.
```bash
npm install && npx playwright install chromium
```

```bash
npm run velog:login
```

**2) 수동으로 한 편 올려 보기**
```bash
node scripts/velog_publish.mjs post outputs/velog/posts/<글>.md --dry-run
```

```bash
node scripts/velog_publish.mjs post outputs/velog/posts/<글>.md --draft
```

**밀린 글 한 번에 임시저장** — 아직 올리지 않은 글(`logs/velog_published.txt`에 없는 글)을 모두 임시저장한다. 글 속 그림(`images/<slug>/*.png`)은 velog에 먼저 올리고 주소를 바꿔 넣는다. 그림 업로드가 실패하면 그 자리에 "그림 자리" 안내를 남기니, velog 편집 화면에서 해당 PNG를 끌어다 넣으면 된다.
```bash
node scripts/velog_publish.mjs drafts --dry-run
```

```bash
node scripts/velog_publish.mjs drafts
```

**그림과 영어 요약** — 글마다 그림 2~4개를 HTML로 그려 `node scripts/render_figure.mjs`로 PNG를 만든다(테마: `scripts/figure_kit/theme.css`). TL;DR 아래에 `> **EN summary**` 영어 요약을 둬서 해외 독자와 영어 AI 검색에도 걸리게 한다. 둘 다 `velog_gate.py`가 검사한다.

**비용 장부** — velog 에이전트 비용은 `logs/usage.jsonl`(이 PC)과 `outputs/velog/usage.jsonl`(git으로 공유)에 함께 남는다. 다른 PC나 클라우드에서 쓴 비용도 `git pull` 후 예산 계산에 들어간다.

**3) 월 예산 정하기** — `config/velog_budget.json`의 `monthly_usd`만 바꾸면 된다(기본 $15).
매일 아침 `velog_budget.py`가 이번 달 쓴 돈을 보고 정한다. 하루 할당(남은 예산 ÷ 남은 일수)이 Opus 글 단가(실측 $1.08) 이상이면 Opus로, Sonnet 단가 이상이면 Sonnet판(`velog-writer-lite`)으로 쓴다. 그보다 적으면 며칠 간격을 두고 쓴다. 예산이 바닥나면 그달은 멈춘다. 단가는 실측 로그가 쌓이면 최근 5회 평균으로 바뀐다.
```bash
python3 scripts/velog_budget.py report
```

| 월 예산 | 한 달 시뮬레이션 결과 (주간 상한 5편) |
|---|---|
| $8 | Sonnet 12편, 약 $7.6 |
| $15 (기본) | Sonnet 20편, 약 $13 |
| $25 | Opus 10편 + Sonnet 13편, 약 $20 |
| $36 | Opus 23편, 약 $27 (주간 상한이 먼저 걸림) |

Sonnet 단가 $0.55는 Opus 실측의 절반으로 잡은 추정값이다. 첫 실행 후 실측으로 바뀐다.

**4) 매일 오전 9시 자동 실행 (crontab -e)**
```bash
0 9 * * * cd ~/ai-consultant-agents && VELOG_MODE=draft ./scripts/daily_velog.sh >> logs/velog_cron.log 2>&1
```
처음 1~2주는 `VELOG_MODE=draft`로 두고 임시저장된 글을 직접 확인한다. 품질이 괜찮으면 `VELOG_MODE=publish`로 바꾼다. 게이트를 통과하지 못한 글은 publish 모드에서도 임시저장으로 내려간다. 같은 날 두 번 올리지 않는다. `VELOG_PUSH=1`을 주면 기록 커밋을 원격에도 push한다.

### Windows에서 velog 운영하기
cron 대신 작업 스케줄러를 쓰고, 스크립트는 Git for Windows의 Git Bash로 돌린다. 필요한 것: Git for Windows, Node.js, Python 3, Claude Code(설치 후 `claude`로 한 번 로그인).

PowerShell에서 아래 순서로 실행한다. 저장소는 `~` 폴더가 아니라 사용자 폴더 바로 아래에 받는다.
```powershell
cd $HOME; git clone https://github.com/destiner90/ai-consultant-agents.git; cd ai-consultant-agents
```

```powershell
npm install; npx playwright install chromium
```

```powershell
npm run velog:login
```

```powershell
powershell -ExecutionPolicy Bypass -File scripts\register_windows_task.ps1
```

```powershell
Start-ScheduledTask -TaskName velog-daily
```
마지막 줄은 지금 한 번 시험 실행이다. 결과는 `logs\velog_daily.log`에서 본다. 임시저장이 잘 되면 `-Mode publish`를 붙여 다시 등록한다. PC가 9시에 꺼져 있었으면 켜진 뒤 한 번 실행된다.

## 4. 폴더 구조
```
CLAUDE.md                  공통 규칙 (출처 표기, 기밀 보호, 날조 금지)
.claude/agents/            에이전트 8개
.claude/skills/            제안서 목차·테크레이더 형식·논문 투고 가이드
templates/                 제안서·논문 템플릿
knowledge/                 내 자료 (회사 소개, 과거 제안서, 논문 PDF) - git 제외
outputs/                   결과물
scripts/                   실행·비용 측정·비용 추정
logs/usage.jsonl           실행별 실측 토큰·비용
```

## 5. 비용
[docs/COST_ANALYSIS.md](docs/COST_ANALYSIS.md)에 정리했다. 요약하면 이렇다.
- 권장 구성으로 월 제안서 4건, 주간 리포트 4회, 논문 0.5편, 검토 8회를 하면 **API 환산 월 약 $9.4 (약 1.3만 원)**. 4개 에이전트 모두 1회씩 실측했고, 논문 1편 전체만 실측 세션 × 5로 추정했다.
- 정액 구독은 Pro $20, Max $100, Ultra $200. 다만 구독에는 사용량 한도가 있어서 실측 로그로 판단해야 한다.

## 6. 테스트
```bash
python3 -m pytest -q tests
```

```bash
npm test
```
