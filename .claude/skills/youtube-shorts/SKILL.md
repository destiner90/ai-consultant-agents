---
name: youtube-shorts
description: 해외(영어권) 시청자용 YouTube Shorts 대본 규칙 - 대본 JSON 형식, 장면 구성, 수익화 정책(반복·양산 콘텐츠 금지, AI 표시), 사실 검증, 게이트 기준. velog 글을 쇼츠 대본으로 바꾸거나 쇼츠를 검토할 때 사용한다.
---

# YouTube Shorts 대본 규칙

대상: 미국·영국·캐나다·호주의 개발자와 AI 도구 사용자. 언어는 영어. 주제는 "AI tools, measured" — 이 저장소의 velog 글에 있는 실측값·공식 문서 사실을 60초 안에 전한다.

## 1. 왜 이 규칙이 필요한가 (수익화 정책)
- YouTube는 "generic or repetitive"(템플릿으로 찍어 낸 듯한, 연달아 보면 똑같은) 콘텐츠와 가짜 AI 전문가를 수익화하지 않는다. AI 사용 자체는 문제가 아니다.
- 그래서 매 편마다 **그 글에만 있는 구체적 사실 1개**(측정값, 버전, 설정 이름, 놀라운 결과)를 중심에 둔다. 일반론("AI is changing everything")만 있는 대본은 실패다.
- 장면 구성·첫 문장 형식·끝맺음을 편마다 바꾼다. 최근 대본 3개(`outputs/shorts/scripts/`)를 읽고 같은 첫 문장 패턴을 쓰지 않는다.
- 사람 얼굴·실존 인물 목소리를 흉내 내지 않는다. 내레이션은 일반 AI 음성(Kokoro)이고 설명란에 그렇게 밝힌다.
- 실제처럼 보이는 합성 영상·사진을 쓰면 `synthetic_media: true`. 그림·도표·텍스트 화면만이면 `false`.

## 2. 사실 규칙
- 숫자·주장은 원본 velog 글이나 그 글의 출처에 있는 것만 쓴다. 새 수치를 만들지 않는다.
- 측정값이면 조건(버전, 표본 수)을 한 장면에 짧게라도 밝힌다. 예: "Claude Code 2.1.358, two runs each."
- 저자 개인 경험인 척하지 않는다("I've deployed this at 50 companies" 금지). "I measured"는 글에 측정 기록(knowledge/measurements/)이 있을 때만.
- `sources`에 1~3개 URL. 설명란 끝에 자동으로 붙는다.

## 3. 대본 JSON 형식 (`outputs/shorts/scripts/YYYY-MM-DD_<slug>.json`)
```json
{
  "slug": "mcp-vs-cli-token-cost-measured",
  "source_post": "outputs/velog/posts/2026-12-25_mcp-vs-cli-token-cost-measured.md",
  "title": "4 MCP servers cost you 17,000 tokens per request. Unless...",
  "description": "2-3 sentences in plain English. What was measured, the one surprising result.",
  "tags": ["MCP", "Claude Code", "AI agents", "LLM cost"],
  "synthetic_media": false,
  "scenes": [
    {"say": "narration, one or two short sentences", "headline": "big on-screen text, <= 7 words", "stat": "+17,072", "body": "optional small line"},
    {"say": "...", "headline": "Same task: CLI vs MCP", "rows": [["CLI", "2 turns · $0.007"], ["MCP", "3 turns · $0.021"]], "highlight": 0}
  ],
  "sources": ["https://..."]
}
```
- `scenes`: 4~7개. 전체 `say` 단어 수 90~160 (약 40~58초).
- 장면 1(훅): `say` 15단어 이하, 결과나 질문으로 시작. 인사·자기소개 금지.
- 마지막 장면: 한 줄 결론 + "Full numbers in the description." 같은 안내. "Like and subscribe"만으로 끝내지 않는다.
- `headline`은 화면에 크게 나오니 7단어 이하. `say`를 그대로 반복하지 않는다(자막은 `say`로 자동 생성).
- `stat`은 화면 가운데 큰 숫자. 근거가 있는 숫자만.
- 비교는 `rows`([이름, 값] 2~4쌍, 이름 12자·값 24자 이하)로 화면에 직접 그린다. `highlight`는 강조할 줄 번호(0부터).
- `figure`(이미지 경로)는 영어로 된 큰 글씨 그림일 때만, 2장면 이하. velog 그림은 한글·작은 글씨라 쓰지 않는다.
- `title`: 100자 이하, 영어, 낚시성 거짓 금지. `#Shorts`는 스크립트가 붙인다.

## 4. 게이트 (`python scripts/shorts_gate.py <대본.json>`)
JSON 형식, 장면 수, 단어 수, 훅 길이, headline 길이, figure 파일 존재, sources, 금지 표현(TODO, [확인 필요], lorem, "subscribe" 단독 결말), 최근 대본과 첫 문장 중복을 본다. 영상까지 만들었으면 `--video`로 길이(≤60초)·세로 1080×1920·오디오를 본다.
