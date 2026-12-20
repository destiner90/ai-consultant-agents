# Windows 작업 스케줄러에 "매일 오전 9시 velog 실행"을 등록한다. (macOS/Linux의 cron 대신)
#
#   powershell -ExecutionPolicy Bypass -File scripts\register_windows_task.ps1            # 임시저장 모드
#   powershell -ExecutionPolicy Bypass -File scripts\register_windows_task.ps1 -Mode publish
#   powershell -ExecutionPolicy Bypass -File scripts\register_windows_task.ps1 -Remove
#
# Git for Windows의 bash.exe로 scripts/daily_velog.sh를 실행한다. (WSL의 bash가 아님)
# 로그인한 상태에서만 실행된다: 로그인 브라우저 프로필과 claude 로그인이 이 사용자 계정에 있기 때문이다.
param(
  [ValidateSet("draft", "publish")] [string]$Mode = "draft",
  [string]$Time = "09:00",
  [switch]$Remove
)
$ErrorActionPreference = "Stop"
$TaskName = "velog-daily"

if ($Remove) {
  Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
  Write-Host "삭제했습니다: $TaskName"
  exit 0
}

$Repo = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$Git = (Get-Command git -ErrorAction Stop).Source              # ...\Git\cmd\git.exe
$Bash = Join-Path (Split-Path (Split-Path $Git)) "bin\bash.exe"  # ...\Git\bin\bash.exe
if (-not (Test-Path $Bash)) { throw "Git Bash를 찾지 못했습니다: $Bash  (Git for Windows를 설치하세요)" }
if (-not (Get-Command claude -ErrorAction SilentlyContinue)) { Write-Warning "claude 명령이 PATH에 없습니다. Claude Code를 설치하고 로그인하세요." }
if (-not (Get-Command node -ErrorAction SilentlyContinue)) { Write-Warning "node 명령이 PATH에 없습니다. Node.js를 설치하세요." }

$RepoUnix = $Repo -replace '\\', '/'
$Cmd = "cd '$RepoUnix' && mkdir -p logs && VELOG_MODE=$Mode ./scripts/daily_velog.sh >> logs/velog_cron.log 2>&1"
$Action = New-ScheduledTaskAction -Execute $Bash -Argument "-lc `"$Cmd`""
$Trigger = New-ScheduledTaskTrigger -Daily -At $Time
# PC가 9시에 꺼져 있었으면 켜진 뒤 바로 한 번 실행한다.
$Settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 1)
Register-ScheduledTask -TaskName $TaskName -Action $Action -Trigger $Trigger -Settings $Settings -Force | Out-Null

Write-Host "등록했습니다: 매일 $Time, 모드 $Mode"
Write-Host "  저장소: $Repo"
Write-Host "  지금 한 번 시험 실행: Start-ScheduledTask -TaskName $TaskName"
Write-Host "  로그: $Repo\logs\velog_daily.log"
