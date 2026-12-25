# Roblox 자동 쇼츠: 1주차 시험 제작 안내 (Windows)

장면: **블록 탑 vs 폭발** (물리 실험). 매번 모양(탑·피라미드·벽), 블록 수, 폭발 수·세기, 카메라 각도, 색이 바뀐다.
한 편 길이: 약 12~15초. 사람은 촬영 중 PC를 건드리지 않는 것만 하면 된다.

## 작동 순서
1. `roblox_shoot.py`가 오늘의 변형(파라미터)을 정하고 장면 스크립트 2개를 만든다.
2. OBS 녹화를 켠다.
3. `roblox-director` 에이전트가 Roblox Studio(공식 MCP)에 스크립트를 넣고 Play를 누른다.
4. 장면이 스스로 진행된다: 검은 화면 → 탑 등장·회전 카메라 → 폭발 → "N / M survived" 결과 → 검은 화면.
5. 녹화를 끄고, 검은 화면을 기준으로 앞뒤를 잘라 세로 1080×1920으로 만든다. 제목은 AI 음성으로 읽어 게임 소리와 섞는다.
6. `outputs/shorts/videos/roblox-<날짜-시각>.mp4`와 `.json`(제목·설명·태그)이 생긴다.

## 처음 한 번 준비: 자동 설치 (추천, 약 10분)
```bat
cd /d %USERPROFILE%\ai-consultant-agents
git pull --no-rebase --no-edit
powershell -ExecutionPolicy Bypass -File scripts\roblox_setup.ps1
```
스크립트가 OBS·Studio 설치, OBS WebSocket·비밀번호, 촬영용 장소, OBS 장면·창 캡처를 자동으로 한다.
중간에 두 번 멈추면 직접 한다: ① Studio에서 Roblox 로그인 ② Assistant → MCP Servers → Claude Code 연결.
OBS에서 게임 화면을 손으로 자를 필요는 없다: 촬영 후 검은 시작 화면으로 게임 화면 위치를 자동으로 찾는다.

## 처음 한 번 준비: 직접 할 때 (약 30분)

### 1) 코드 받기·도구 설치 (cmd)
```bat
cd /d %USERPROFILE%\ai-consultant-agents
git pull --no-rebase --no-edit
python scripts\shorts_setup.py
```

### 2) Roblox Studio
1. https://create.roblox.com 에서 Studio 설치 → Roblox 계정으로 로그인
2. 새로 만들기 → **Baseplate** 템플릿 → 파일 > 저장(내 PC에 `.rbxl`로 저장해도 됨). 이 장소를 촬영 전용으로 쓴다. 게임 공개(Publish)는 하지 않아도 된다.
3. 화면 위쪽 **Assistant** 열기 → 설정(톱니) → **MCP Servers** → **Claude Code** 연결 (공식 안내: https://create.roblox.com/docs/studio/mcp)
4. cmd에서 연결 확인: `claude mcp list` → roblox가 들어간 줄이 보이면 된다

### 3) OBS Studio
1. https://obsproject.com 에서 설치 (무료)
2. 도구 > **WebSocket 서버 설정** → "WebSocket 서버 사용" 체크 → 비밀번호 표시 → 복사
3. 비밀번호를 환경변수로 저장 (cmd, 한 번만. 채팅에 붙여 넣지 않는다):
   ```bat
   setx OBS_WS_PASSWORD "복사한비밀번호"
   ```
   그다음 cmd 창을 새로 연다.
4. 소스 추가 → **창 캡처** → 창: `RobloxStudioBeta.exe` 선택
5. 미리보기에서 소스를 **Alt+드래그**로 잘라 **게임 화면(가운데 3D 화면)만** 남긴다. 툴바·탐색기 창이 보이면 안 된다.
6. 설정 > 출력 > 녹화 형식 **mp4** (또는 mkv), 설정 > 오디오에서 데스크톱 오디오 켜기(폭발 소리)

### 4) 준비 확인
```bat
python scripts\roblox_shoot.py check
```
`준비 완료`가 나오면 된다.

## 촬영하기
Studio에 촬영용 장소를 열어 두고, OBS를 켜 둔 상태에서:
```bat
python scripts\roblox_shoot.py shoot
```
- 약 1분 걸린다. 그동안 마우스·키보드를 건드리지 않는다.
- 끝나면 `RESULT=video roblox-…` 와 영상 경로가 나온다. 영상을 열어 확인한다.
- Studio의 플레이테스트는 장면이 끝나도 켜져 있을 수 있다. 다음 촬영 때 에이전트가 먼저 끈다.

## 업로드 (확인 후)
```bat
python scripts\youtube_upload.py upload roblox-20261226-2130
```
(이름은 촬영 결과에 나온 것) → 항상 **비공개**로 올라간다 → YouTube Studio에서 보고 공개한다.

## 정해 둘 것 (`config/shorts.json`의 `roblox`)
- `made_for_kids`: 기본 `false`(전 연령 물리 실험으로 봄). 어린이를 대상으로 만든다고 판단하면 `true`로 바꾼다. 아동용으로 표시하면 맞춤 광고가 꺼진다.
- `viewport_crop`: OBS에서 자르지 못했다면 녹화 안의 게임 화면 위치 `[x, y, 폭, 높이]`를 적는다.
- `agent_cap_usd`: 촬영 1회 에이전트 비용 상한(기본 $1). 실제 비용은 `outputs/shorts/usage.jsonl`에 남는다.

## 잘 안 될 때
| 증상 | 확인할 것 |
|---|---|
| `Roblox Studio MCP 서버가 없습니다` | Studio Assistant 설정에서 Claude Code 연결, Studio가 켜져 있는지 |
| `OBS 연결 실패` | OBS 실행 여부, WebSocket 켜짐, 포트 4455, `OBS_WS_PASSWORD`를 넣은 뒤 cmd를 새로 열었는지 |
| `검은 시작 화면을 찾지 못했습니다` | OBS 미리보기에 게임 화면이 보이는지, 다른 창이 가리지 않는지 |
| 화면에 캐릭터가 보임 | 장소의 SpawnLocation을 지우거나 멀리 옮긴다 |
| 블록이 폭발 전에 무너짐 | 다음 촬영은 다른 변형이 나온다. 반복되면 알려 주세요 |

로그·오류 화면을 캡처해서 보내 주시면 고치겠습니다.
