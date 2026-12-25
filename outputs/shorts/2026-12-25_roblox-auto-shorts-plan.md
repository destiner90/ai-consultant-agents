# Roblox 자동 쇼츠 채널 기획 (2026-12-25)

목표: 사람이 직접 플레이하지 않고 Roblox 쇼츠를 자동으로 만들어 올린다. 조사 범위: 공식 문서·DevForum·업체 블로그(수치는 추정).

## 1. 자동화 방법 4가지 비교

| 방법 | 내용 | 자동화 | 비용 | 위험 | 판단 |
|---|---|---|---|---|---|
| A. 내 Roblox 게임 안에서 AI가 장면을 만들고 자동 녹화 | Claude Code가 Roblox Studio 공식 MCP 서버로 맵·물체·NPC·카메라를 만들고 플레이테스트를 실행, OBS가 녹화 | 높음 (PC에서) | 낮음 | 중간 (MCP 플레이테스트 기능이 베타) | ⭐ 주력 |
| B. 데이터 기반 쇼츠 (게임 화면 없이) | 인기 게임 순위, 새 아이템, 퀴즈를 그림·AI 음성으로 | 매우 높음 (지금 파이프라인 재사용) | 매우 낮음 | 높음 (템플릿형 반복 콘텐츠, 남의 게임 아이콘 저작권, 비공식 API) | 보조·시험용 |
| C. 공개 게임을 봇이 자동 플레이·녹화 | 남의 게임에 자동 조작 프로그램 | 높음 | 낮음 | 매우 높음 (Roblox가 봇·자동화를 금지, 계정 정지) | ❌ |
| D. AI 영상 생성 ("Roblox 스타일" 영상) | 영상 생성 모델 | 높음 | 높음 | 상표·스타일 문제, 합성 표시 필요 | ❌ |

## 2. 추천: A 방법 — "내 게임 안의 자동 촬영 스튜디오"

### 왜 이 방법인가
- 화면이 전부 내가 만든 게임이라 저작권 문제가 가장 적다.
- 남의 게임에 봇을 쓰지 않으므로 Roblox 규칙 위반이 없다. 내 게임 안의 NPC·스크립트는 정상적인 게임 개발이다.
- 실제 Roblox 화면이라 시청자가 "진짜 Roblox"로 본다.
- 만든 게임을 공개하면 쇼츠 시청자가 게임으로 유입되어 게임 수익(Robux → DevEx)도 노릴 수 있다.

### 잘 맞는 쇼츠 형식 (전부 스크립트로 자동 생성 가능)
1. **물리 실험** — "블록 1,000개 vs 폭탄", "가장 높은 탑은 몇 초 버틸까" 같은 시원한 영상. 숫자만 바꿔도 결과가 매번 다르다.
2. **장애물 코스(Obby) 챌린지** — 코스를 자동 생성하고 NPC 여러 명이 경주. "100명 중 몇 명이 통과할까?"
3. **NPC 짧은 드라마** — AI 대본 + 캐릭터 목소리(TTS) + NPC 연기. 인기가 높은 형식이지만 연출 스크립트가 가장 복잡하다.
4. **"만약에" 시뮬레이션** — "중력이 10배라면?", "물이 차오르면 누가 살아남나?"

### 작동 순서
1. **주제·변형 고르기**: 에이전트가 형식과 변수(물체 수, 중력, 코스 길이)를 정한다. 최근 영상과 겹치지 않게 한다.
2. **장면 만들기**: Claude Code가 Studio MCP로 Luau 스크립트를 넣는다(맵, 물체, NPC, 카메라 경로). 처음에는 AI가 만들고, 잘 된 장면은 템플릿으로 저장해 이후에는 AI 없이 변수만 바꾼다.
3. **촬영**: MCP로 플레이테스트를 시작하고, OBS(obs-websocket)로 녹화를 시작·정지한다.
4. **편집**: ffmpeg로 세로 9:16으로 자르고, 하이라이트 구간을 남기고, 큰 자막·카운트다운·결과 화면을 넣는다(지금 쓰는 프레임 렌더러 응용).
5. **소리**: Kokoro 내레이션 또는 효과음만. 음악은 YouTube 오디오 보관함 것만 쓴다.
6. **검사**: 길이 60초 이하, 세로, 소리 있음, 최근 영상과 형식 중복 여부.
7. **업로드**: 지금 만든 `youtube_upload.py`로 비공개 업로드 → 사람이 보고 공개.

### 필요한 것
| 구분 | 필요한 것 | 비용 |
|---|---|---|
| PC | Windows PC (게임이 돌아갈 정도의 그래픽), 촬영 중에는 PC를 쓰지 않는 시간(예: 밤) | - |
| 프로그램 | Roblox Studio (무료), OBS Studio (무료, WebSocket 켜기), Claude Code (설치됨), ffmpeg·Kokoro (설치 예정) | 무료 |
| 계정 | Roblox 계정 (Studio 로그인), YouTube 브랜드 채널 (2단계 인증), Google Cloud OAuth (업로드용) | 무료 |
| AI 비용 | 새 장면을 만들 때 Claude 사용 [추정: 장면당 $0.5~2, 측정 전]. 템플릿 재사용 시 대본·제목만 약 $0.1 | 월 $5~15 예상 |
| 스킬 (제가 만들 것) | Luau 장면 템플릿, Studio MCP 연동, OBS 자동 녹화, 하이라이트 편집, 게이트 | - |

### 이 클라우드 세션에서 못 하는 것
- Roblox 사이트가 이 환경 네트워크에서 막혀 있고, 게임 화면을 띄울 수 없다. 장면 생성·녹화는 사용자 PC에서 돌아가야 한다.
- 방법: (1) 여기서 코드를 만들고 PC에서 실행, 또는 (2) Claude 앱의 원격 연결로 이 세션을 PC 폴더에 연결.

## 3. 보조: B 방법 (바로 시작 가능)
- 예: "이번 주 가장 많이 플레이된 Roblox 게임 TOP 5", "아이콘만 보고 게임 맞히기".
- 장점: 지금 쇼츠 파이프라인을 거의 그대로 쓴다. 편당 약 $0.16.
- 주의:
  - Roblox의 게임·카탈로그 웹 API는 공식 문서에 제한이 적혀 있지 않고, 데이터 사용 원칙상 공식 경로만 써야 한다. 가볍게만 쓴다.
  - 게임 아이콘·썸네일은 각 게임 제작자의 저작물이다.
  - 형식이 고정된 템플릿이라 YouTube의 반복 콘텐츠 정책에 걸리기 쉽다. 주력으로 쓰지 않는다.

## 4. 수익과 정책 현실
- 게임 쇼츠의 1,000회당 수익은 업체 추정 $0.02~0.17로 낮다. 대신 조회수가 많이 나오는 장르다.
- 시청자에 어린이가 많다. 아동 대상 영상은 반드시 "아동용"으로 표시해야 하고, 그러면 맞춤 광고가 꺼져 단가가 더 낮아진다. 물리 실험처럼 전 연령 대상이면 일반으로 표시한다. 영상마다 정직하게 정한다.
- Roblox 화면이 들어간 영상의 수익화: 제3자 요약에 따르면 Roblox는 직접 녹화한 플레이 영상을 YouTube에 올리고 수익화하는 것을 허용한다. 공식 원문(Roblox Terms of Use, Licensed Music in Videos)은 시작 전에 직접 확인한다.
- 채널 이름·로고에 "Roblox" 상표를 넣지 않는다.

## 5. 단계별 일정 (제안)
1. **1주차 (시험 제작)**: Studio MCP 연결 → 물리 실험 장면 1개 자동 생성 → OBS 자동 녹화 → 세로 편집 → 비공개 업로드까지 1편
2. **2주차**: 형식 3~4종 템플릿, 변형 생성기, 영상 게이트
3. **3주차부터**: 매일 밤 자동 촬영, 아침에 비공개 업로드, 사람이 보고 공개

## 6. 출처
- Roblox Studio MCP 서버: https://create.roblox.com/docs/studio/mcp
- MCP 플레이테스트 자동화 (DevForum): https://devforum.roblox.com/t/assistant-updates-studio-built-in-mcp-server-and-playtest-automation/4474643
- Open Cloud Luau 실행 API: https://create.roblox.com/docs/en-us/cloud/reference/features/luau-execution.md
- Roblox 데이터 사용 원칙: https://devforum.roblox.com/t/roblox-data-stewardship-principles-cookie-based-api-update/4579220
- Roblox 행동 규칙: https://en.help.roblox.com/hc/en-us/articles/203313410-Roblox-Rules-of-Conduct
- Roblox 이용약관: https://en.help.roblox.com/hc/en-us/articles/115004647846-Roblox-Terms-of-Use
- Roblox 영상 음악·수익화 (제3자 요약): https://clip.dor.gg/en/blog/roblox-video-copyright-music
- OBS WebSocket 파이썬 제어: https://pypi.org/project/obsws-cli/
- 아동용 콘텐츠 광고: https://support.google.com/youtube/answer/9713557?hl=en
- 쇼츠 장르별 수익 추정: https://air.io/en/air-data-findings/what-is-youtube-shorts-rpm-in-your-niche-in-2026
