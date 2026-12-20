---
name: velog-post
description: velog 글 작성 규칙 - 인기 velog 글의 형식, AI 검색 노출(GEO/AEO)과 검색 엔진(SEO)에 맞춘 작성법, 업로드 스크립트가 읽는 앞머리 형식, 발행 전 품질 기준. velog 글을 쓰거나 검토할 때 사용한다.
---

# velog 글쓰기 스킬

## 1. 파일 형식 (업로드 스크립트와 품질 검사가 읽는다)
```markdown
---
title: "MCP 서버 직접 만들기: 30분 만에 사내 문서 검색 붙이기 (2026)"
description: "MCP 서버를 Python으로 만들어 사내 문서 검색을 Claude에 연결하는 방법을 코드와 함께 정리했습니다."   # 150자 이내, 첫 문단 요약
tags: [MCP, Claude, RAG, Python, AI에이전트]      # 3~5개, velog 태그
series: "AI 에이전트 실무"                        # 선택
slug: mcp-server-internal-docs-search            # 영문 소문자-하이픈
title_en: "Build an MCP server for internal document search in 30 minutes"  # 영어 제목 한 줄 (썸네일·해외 독자)
thumb_title: "MCP 서버 직접 만들기"                # 썸네일 큰 제목, 20자 안팎
thumb_sub: "사내 문서 검색을 30분 만에 · 2026"      # 썸네일 부제 한 줄
thumb_points: [MCP, Python, 사내 검색]             # 썸네일 하단 핵심어 2~4개
keywords: [MCP 서버 만들기, MCP Python, 사내 문서 검색 AI]  # 노릴 검색어
sources:
  - https://modelcontextprotocol.io/...
---

> **TL;DR** — 질문에 대한 직접 답 2~3문장.

> **EN summary** — 3~4 sentences in plain English for overseas readers and AI search: what this post answers, the key steps, and the main takeaway.

![한국어 설명 / English description](images/<slug>/fig1.png)

## 목차 ...
```
- `title`은 핵심 검색어를 앞쪽에 두고 60자 이내로 쓴다. 숫자, 연도, 결과를 넣는다.
- 본문에는 `# ` 제목 줄을 쓰지 않는다(velog가 title로 보여 준다). 소제목은 `##`, `###`.

## 2. 인기 velog 글 형식 (개발 블로그)
1. **TL;DR 인용 블록**: 이 글이 답하는 질문과 답을 바로 준다.
2. **이 글에서 다루는 것 / 대상 독자**: 불릿 3개.
3. **본문**: 단계별 실습형(`## 1. 설치`, `## 2. ...`). 코드 블록에는 언어 표시, 실행 결과도 함께 넣는다.
4. **삽질 기록 / 주의할 점**: 실제로 막힌 부분과 해결. 경험 신호가 가장 강한 부분이다.
5. **비교 표**: 선택지가 둘 이상이면 표로 정리한다.
6. **정리**: 핵심 3줄.
7. **자주 묻는 질문(FAQ)**: 질문 3~5개, 각 답은 2~3문장.
8. **참고 자료**: 1차 출처 링크(공식 문서, 릴리스 노트, 논문).

분량은 본문 2,500~6,000자, 읽는 시간 7~12분이 적당하다.

## 3. AI 검색 노출(GEO/AEO) 규칙
ChatGPT·Perplexity·Google AI 요약 같은 AI 답변이 인용하기 쉬운 글을 만드는 규칙이다.
- **질문형 소제목**: 사람들이 실제로 묻는 문장으로 쓴다. 예) `## MCP와 Function Calling은 뭐가 다른가요?`
- **소제목 바로 아래 첫 문장이 답**: 40~60단어 안에서 결론부터 쓰고, 설명은 그 뒤에 둔다.
- **정의 문장**: "X는 ~하는 ~이다." 형태를 주요 용어마다 한 번 쓴다.
- **구체적인 수치·버전·날짜**: "2026년 12월 기준", "v1.4에서" 등. 수치마다 출처 링크를 단다.
- **표와 번호 목록**: 비교, 절차, 체크리스트는 표나 목록으로 쓴다.
- **고유 정보**: 직접 측정한 값, 실제 비용, 에러 메시지 원문을 넣는다. AI가 다른 곳에서 얻을 수 없는 정보가 인용된다.
- **영문 용어 병기**: 한국어 키워드와 영문 키워드를 함께 쓴다(검색어가 둘로 나뉘기 때문).
- **저자 신호**: 글 끝에 한 줄 소개(실무 맥락)를 넣는다.

## 3-1. 그림 (글마다 2~4개)
그림은 글을 훑는 독자와 AI 요약 모두에게 가장 잘 읽힌다. 아래 도구로 직접 만든다. 외부 이미지는 저작권 때문에 쓰지 않는다.
1. `outputs/velog/posts/images/<slug>/fig1.html`에 `<div class="fig">...</div>` 하나를 쓴다. 쓸 수 있는 클래스는 `scripts/figure_kit/theme.css` 맨 위 주석과 각 블록 주석에 있다.
   - `flow`(흐름도), `layers`(아키텍처 계층), `cards cols-3`(개념 카드), `timeline`(릴리스·사건 순서), `vs`(전·후 / A vs B), `table.cmp`(비교표), `hero`(핵심 수치), `bars`(가로 막대)
   - 강조는 `c1`(파랑) `c2`(주황) `c3`(청록) 세 가지만 쓴다. 한 그림에 강조는 1~2곳.
   - 제목은 `<div class="fig-title">한국어 <span class="en">English</span></div>`처럼 한국어와 영어를 함께 쓴다.
   - 맨 아래 `<div class="fig-src">`에 출처를 쓴다. 직접 그린 개념도는 `그림: 저자 작성 · Figure by author`, 수치가 있으면 그 수치의 출처 URL 도메인과 날짜.
2. `node scripts/render_figure.mjs outputs/velog/posts/images/<slug>/fig1.html ...`로 PNG를 만든다.
3. 만든 PNG를 Read로 열어 글자 겹침, 잘림, 오타를 확인하고 고친다.
4. 본문에는 `![한국어 설명 / English description](images/<slug>/fig1.png)`로 넣는다. 경로는 글 파일 기준 상대 경로. 대체 텍스트는 두 언어로, 그림이 말하는 내용을 한 문장으로 쓴다.
- **막대·수치 그림은 출처가 있는 실제 수치만** 쓴다. 수치를 지어내거나 "예시 수치"로 막대를 그리지 않는다. 수치가 없으면 흐름도·비교표·카드로 그린다.
- 첫 그림은 TL;DR 바로 아래에 둔다(글 전체를 한 장으로 요약하는 그림). 나머지는 해당 절 안에 둔다.

## 3-1-1. 썸네일 (자동)
썸네일은 `scripts/make_thumbnail.mjs`가 앞머리의 `thumb_title`·`thumb_sub`·`title_en`·`thumb_points`로 만든다(1200×630). 업로드할 때 본문 맨 위 첫 그림으로 들어가 velog 대표 이미지가 된다. 글쓴이는 앞머리 네 줄만 채운다.
- `thumb_title`: velog 카드에서 가로 300px로 작게 보인다. 검색어가 들어간 20자 안팎 한 줄로 쓴다.
- `thumb_points`: 독자가 "이 글에 내가 찾는 게 있나"를 판단하는 핵심어. 태그와 겹쳐도 된다.
- 썸네일에 수치를 넣을 때는 본문에 출처가 있는 수치만 쓴다.

## 3-2. 해외 독자도 읽을 수 있게
- TL;DR 다음에 `> **EN summary** — ...` 영어 요약 단락(3~4문장, 25단어 이상)을 둔다.
- `slug`, 태그 하나 이상, 그림 제목·대체 텍스트에 영어를 쓴다.
- 고유명사·기술 용어는 영어 원문을 괄호로 함께 쓴다. 예) 검색 증강 생성(RAG, Retrieval-Augmented Generation)
- FAQ 중 1개는 영어 질문으로 쓴다. 예) `### Is MCP the same as function calling?`
- 한국에서만 의미 있는 내용(국내 규제, 한글 문서 등)은 한 문장으로 배경을 설명해서 해외 독자도 따라오게 한다.

## 4. 금지
- 존재 확인이 안 된 기능, 버전, 수치, 인용. 확인 못 한 것은 쓰지 않는다(발행되는 글이라 `[확인 필요]`도 남기면 안 된다).
- 고객사 이름, 프로젝트 금액, 내부 정보.
- 다른 글 문장 베끼기. 코드도 출처 라이선스를 지킨다.
- 낚시 제목, 내용과 다른 제목.
- `naver-blog-post/references/style-ko.md`의 AI 티 나는 표현.

## 5. 발행 기준 (`scripts/velog_gate.py`가 검사)
- 앞머리 `title`, `description`(150자 이내), `tags` 3~5개, `slug`, `sources` 3개 이상
- TL;DR, FAQ, 참고 자료 절 존재
- 본문 2,500자 이상
- 그림 2개 이상, 모든 그림에 대체 텍스트, 그림 파일이 실제로 있음
- `> **EN summary**` 단락 25단어 이상
- 앞머리 `title_en` 있음
- `[확인 필요]`, `TODO`, `\TODO` 없음
