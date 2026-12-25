# YouTube Shorts 파이프라인

velog 글 → 영어 쇼츠 대본(shorts-writer, Sonnet) → 검사 → 세로 영상(무료 도구) → YouTube **비공개** 업로드 → 사람이 Studio에서 보고 공개.

| 단계 | 도구 | 비용 |
|---|---|---|
| 대본 | `shorts-writer` 에이전트 | 편당 약 $0.16 (2026-12-25 1회 실측) |
| 음성 | Kokoro TTS (kokoro-onnx, MIT / 모델 Apache-2.0), 로컬 실행 | 무료 |
| 화면 | `scripts/render_short_frames.mjs` (Playwright) | 무료 |
| 합치기 | ffmpeg (imageio-ffmpeg) | 무료 |
| 업로드 | YouTube Data API v3, `scripts/youtube_upload.py` (표준 라이브러리) | 무료(일일 할당량 안) |

## 처음 한 번 (Windows cmd)
1. `python scripts\shorts_setup.py` — 음성 모델(약 120MB)과 ffmpeg 준비
2. 시험 영상: `python scripts\shorts_build.py outputs\shorts\scripts\2026-12-25_mcp-vs-cli-token-cost-measured.json`
3. YouTube 연결(업로드를 켤 때만): Google Cloud 콘솔에서 프로젝트 → YouTube Data API v3 사용 → OAuth 동의 화면(테스트 사용자에 채널 계정) → OAuth 클라이언트 ID "데스크톱 앱" JSON을 `%USERPROFILE%\.ai-consultant-agents\youtube-client.json`로 저장 → `python scripts\youtube_upload.py auth`
4. 매일 자동: `powershell -ExecutionPolicy Bypass -File scripts\register_windows_task.ps1 -Job shorts` (업로드까지: `-Upload`)

## 규칙
- 대본 규칙: `.claude/skills/youtube-shorts/SKILL.md` (반복·양산 콘텐츠 정책 대응, 사실은 원본 글 범위만)
- 예산·빈도: `config/shorts.json` (월 $5, 주 3편, 최소 2일 간격). 현황: `python scripts\shorts_plan.py report`
- 영상 파일(`videos/*.mp4`)과 중간 산출물(`build/`)은 git에 올리지 않는다. 대본·메타데이터·업로드 기록만 올린다.
- 설명란의 velog 링크는 `config/shorts.json`의 `velog_user`를 채우면 붙는다.
