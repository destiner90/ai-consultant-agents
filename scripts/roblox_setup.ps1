# Roblox 쇼츠 촬영 준비 자동 설치 (Windows). cmd에서:
#   powershell -ExecutionPolicy Bypass -File scripts\roblox_setup.ps1
#   (녹화 폴더를 바꾸려면 끝에 -RecordDir D:\ShortsRec)
# 하는 일: OBS 설치 → OBS WebSocket 켜기·비밀번호 생성(환경변수에만 저장) → Roblox Studio 설치
#          → 촬영용 장소 파일 복사·열기 → OBS 장면·창 캡처 자동 설정 → 준비 확인
# 사람이 할 일: Roblox 로그인, Studio Assistant에서 Claude Code MCP 연결(허락 버튼)
param([string]$RecordDir = "")
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"  # PowerShell 5 다운로드가 진행 표시 때문에 아주 느려지는 문제 방지
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

function Step($msg) { Write-Host "`n== $msg" -ForegroundColor Cyan }
function Pause-Enter($msg) { Write-Host $msg -ForegroundColor Yellow; [void](Read-Host "다 했으면 Enter") }

$ObsExe = "C:\Program Files\obs-studio\bin\64bit\obs64.exe"

# 1) OBS 설치
Step "1/6 OBS Studio"
if (Test-Path $ObsExe) { Write-Host "이미 설치됨" }
elseif (Get-Command winget -ErrorAction SilentlyContinue) {
    winget install --id OBSProject.OBSStudio -e --accept-source-agreements --accept-package-agreements
} else {
    Write-Host "winget이 없습니다. https://obsproject.com 에서 설치해 주세요." -ForegroundColor Red
    Pause-Enter "OBS 설치를 마치면"
}

# 2) OBS WebSocket 설정 (OBS가 꺼진 상태에서 설정 파일을 쓴다)
Step "2/6 OBS WebSocket 켜기"
Get-Process obs64 -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host "OBS를 잠시 종료합니다 (설정 파일 쓰기)"; $_.CloseMainWindow() | Out-Null; Start-Sleep 3
    if (-not $_.HasExited) { Stop-Process -Id $_.Id }
}
$WsDir = Join-Path $env:APPDATA "obs-studio\plugin_config\obs-websocket"
New-Item -ItemType Directory -Force -Path $WsDir | Out-Null
$Pw = [Environment]::GetEnvironmentVariable("OBS_WS_PASSWORD", "User")
if (-not $Pw) {
    $chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789".ToCharArray()
    $Pw = -join (1..24 | ForEach-Object { $chars | Get-Random })
    [Environment]::SetEnvironmentVariable("OBS_WS_PASSWORD", $Pw, "User")
    Write-Host "비밀번호를 새로 만들어 사용자 환경변수 OBS_WS_PASSWORD 에 저장했습니다 (화면에 표시하지 않음)"
} else { Write-Host "기존 OBS_WS_PASSWORD 사용" }
$env:OBS_WS_PASSWORD = $Pw
$cfg = @{ alerts_enabled = $false; auth_required = $true; first_load = $false; server_enabled = $true
          server_password = $Pw; server_port = 4455 } | ConvertTo-Json
[IO.File]::WriteAllText((Join-Path $WsDir "config.json"), $cfg)
Write-Host "WebSocket: 켜짐, 포트 4455"

# 3) Roblox Studio 설치
Step "3/6 Roblox Studio"
$StudioDir = Join-Path $env:LOCALAPPDATA "Roblox\Versions"
$hasStudio = (Test-Path $StudioDir) -and (Get-ChildItem $StudioDir -Recurse -Filter RobloxStudioBeta.exe -ErrorAction SilentlyContinue | Select-Object -First 1)
if ($hasStudio) { Write-Host "이미 설치됨" }
else {
    $inst = Join-Path $env:TEMP "RobloxStudioInstaller.exe"
    Write-Host "설치 파일 받는 중... (최대 2분)"
    Remove-Item $inst -ErrorAction SilentlyContinue
    & curl.exe -L --fail --silent --show-error --max-time 120 -o $inst "https://www.roblox.com/download/studio"
    $okExe = (Test-Path $inst) -and ((Get-Item $inst).Length -gt 500KB)
    if ($okExe) { Start-Process $inst -Wait }
    else {
        Write-Host "설치 파일을 자동으로 받지 못했습니다. 브라우저에서 Studio 다운로드 페이지를 엽니다." -ForegroundColor Yellow
        Start-Process "https://create.roblox.com/landing"
        Pause-Enter "페이지에서 Studio를 내려받아 설치하면"
    }
}
Pause-Enter "Roblox Studio가 열리면 Roblox 계정으로 로그인해 주세요 (비밀번호는 Studio 창에만 입력)."

# 4) 촬영용 장소 파일
Step "4/6 촬영용 장소"
$Place = Join-Path ([Environment]::GetFolderPath("MyDocuments")) "shorts-studio.rbxlx"
if (-not (Test-Path $Place)) { Copy-Item "scripts\roblox\shorts-studio.rbxlx" $Place }
Write-Host "장소 파일: $Place (캐릭터 출현 지점 없음, 공개하지 않음)"
Start-Process $Place
Pause-Enter @"
Studio에서 촬영용 장소가 열리면:
  위쪽 Assistant 버튼 → 톱니(설정) → MCP Servers → Claude Code 연결
  (메뉴 이름이 다르면 그 화면을 캡처해서 Claude에게 보내 주세요)
"@

# 5) OBS 실행 + 장면·창 캡처 자동 설정
Step "5/6 OBS 장면 설정"
Start-Process -FilePath $ObsExe -WorkingDirectory (Split-Path $ObsExe)
Write-Host "OBS가 켜지기를 기다리는 중 (15초)..."; Start-Sleep 15
$args5 = @("scripts\obs_setup.py")
if ($RecordDir) { $args5 += @("--record-dir", $RecordDir) }
python @args5

# 6) 준비 확인
Step "6/6 준비 확인"
python scripts\roblox_shoot.py check
Write-Host "`n완료. 이 결과 화면을 캡처해서 Claude에게 보내 주세요." -ForegroundColor Green
Write-Host "새 cmd 창부터 OBS_WS_PASSWORD 가 적용됩니다."
