---
title: "Claude API가 갑자기 TLS 핸드셰이크 에러를 낸다면: P-384 인증서 전환 점검 5단계"
description: "2026년 12월 18일 Claude API 인증서가 P-384 키로 바뀌었습니다. TLS 1.2 클라이언트, 사내 프록시, 인증서 핀닝 환경에서 영향을 확인하고 고치는 5단계를 공식 문서 기준으로 정리했습니다."
tags: [Claude, TLS, 인증서, 프록시, 트러블슈팅]
series: "AI 에이전트 실무"
slug: claude-api-tls-p384-troubleshooting
title_en: "Claude API TLS handshake errors after the P-384 certificate change: a 5-step check"
thumb_title: "Claude API TLS 에러 점검"
thumb_sub: "P-384 인증서 전환 대응 5단계 · 2026"
thumb_points: [TLS 1.3, P-384, 프록시, 인증서 핀닝]
keywords: [Claude API TLS 에러, Claude API 인증서 변경, P-384 TLS 핸드셰이크 실패, Claude API certificate pinning, anthropic api tls 1.3 required]
sources:
  - https://platform.claude.com/docs/en/release-notes/overview
  - https://platform.claude.com/docs/en/api/errors#tls-handshake-errors
  - https://platform.claude.com/docs/en/managed-agents/limited-sandbox-api-calls
  - https://code.claude.com/docs/en/network-config
---

> **TL;DR** — 2026년 12월 18일, Claude API·Claude Console·claude.ai의 TLS 인증서가 P-384 키로 바뀌었습니다([릴리스 노트](https://platform.claude.com/docs/en/release-notes/overview)). 대부분의 클라이언트는 손댈 것이 없습니다. 다만 P-384 없이 TLS 1.2만 쓰는 클라이언트나 프록시는 TLS 1.3(권장) 또는 P-384를 켜야 합니다. 인증서를 핀닝(pinning)하고 있다면 리프·중간 인증서 핀을 빼야 합니다.

> **EN summary** — On December 18, 2026, the TLS certificates for the Claude API, Claude Console and claude.ai moved to P-384 keys. Most clients need no change. Clients or proxies that use TLS 1.2 without P-384 should enable TLS 1.3 (recommended) or P-384, and anyone pinning leaf or intermediate certificates should remove those pins. This post gives a 5-step check: map the call path, test with the official P-384 URL, separate TLS failures from policy denials, fix the failing segment, and clean up pins.

![TLS 1.3 사용 여부, TLS 1.2의 P-384 지원 여부, 인증서 핀닝 여부로 영향을 판정하는 흐름 / Decision flow: TLS 1.3, TLS 1.2 with P-384, and certificate pinning](images/claude-api-tls-p384-troubleshooting/fig1.png)

## 이 글에서 다루는 것

- 12월 18일에 정확히 무엇이 바뀌었고, 누가 영향을 받는지
- 내 환경이 영향권인지 공식 테스트 URL로 확인하고, 에러를 TLS 문제와 정책 거부로 나누는 방법
- 사내 TLS 검사 프록시, 인증서 핀닝, Claude Code 환경에서 고칠 위치와 고객사 공지용 점검표

대상 독자는 폐쇄망이나 사내 프록시 뒤에서 Claude API를 호출하는 백엔드·플랫폼 엔지니어입니다. 고객사 보안팀과 협의해야 하는 FDE(Forward Deployed Engineer)에게도 맞습니다.

## 12월 18일에 무엇이 바뀌었나요?

Claude API, Claude Console, claude.ai의 TLS 인증서 키가 P-384로 바뀌었습니다. 공지 원문은 다음과 같습니다([Claude Platform release notes, 2026-12-18](https://platform.claude.com/docs/en/release-notes/overview)).

> The TLS certificates for the Claude API, Claude Console, and claude.ai are changing to P-384 keys. Most clients need no changes. If your client or proxy uses TLS 1.2 without P-384, enable TLS 1.3 (recommended) or P-384 now. The Claude API will require TLS 1.3 in the future. If you pin our certificates, check your pins.

핵심은 세 가지입니다.

1. **인증서 키 변경**: 대상 호스트는 `api.anthropic.com`, `platform.claude.com`, `claude.ai`입니다([API errors 문서](https://platform.claude.com/docs/en/api/errors#tls-handshake-errors)).
2. **지금 할 일**: P-384 없이 TLS 1.2를 쓰는 클라이언트·프록시는 TLS 1.3 또는 P-384를 켭니다.
3. **앞으로 올 일**: Claude API는 향후 TLS 1.3을 필수로 요구합니다. 2026년 12월 20일 기준으로 시행일은 공개되지 않았습니다.

P-384는 TLS 키 교환과 서명에 쓰이는 384비트 타원곡선입니다. 공식 문서는 같은 곡선을 `secp384r1`이라는 이름으로도 적습니다([API errors 문서](https://platform.claude.com/docs/en/api/errors#tls-handshake-errors)). 설정 파일에서는 이 이름으로 찾는 경우가 많습니다.

## 누가 영향을 받나요?

영향을 받는 쪽은 "P-384를 협상하지 못하는 TLS 1.2 구간"과 "인증서 핀닝"입니다. 아래 표로 내 환경을 먼저 분류합니다. 판정 기준은 위 두 공식 문서에 적힌 조건만 썼습니다.

| 환경 | 영향 | 해야 할 일 |
|---|---|---|
| 최신 SDK, 최신 OS, TLS 1.3 사용 | 대부분 없음 | 공식 테스트 URL로 한 번 확인 |
| TLS 1.2 고정, P-384 미지원 클라이언트 | 핸드셰이크 실패 가능 | TLS 1.3 활성화(권장) 또는 P-384 추가 |
| 사내 TLS 검사 프록시 경유 | 프록시가 Anthropic과 맺는 구간에 영향 | 프록시의 업스트림 TLS 설정 점검 |
| 리프·중간 인증서 핀닝 | 인증서 교체로 실패 | 리프·중간 인증서 핀 제거 |
| 오래된 임베디드·레거시 런타임 | 지원 범위 불명확 | 같은 런타임으로 테스트 URL 시험 |

## 5단계 점검 절차

### 1단계. 내 호출 경로를 그립니다

먼저 "어떤 클라이언트가, 어떤 프록시를 거쳐, 어떤 TLS 설정으로" Claude API에 닿는지 적습니다. 공식 테스트는 반드시 실제와 같은 경로로 해야 의미가 있기 때문입니다.

적어 둘 항목은 다음과 같습니다.

- 런타임과 TLS 라이브러리(언어, SDK, OS)
- 코드나 설정에 TLS 최소·최대 버전을 고정했는지
- 곡선(curve, named group) 목록을 직접 지정했는지
- `HTTPS_PROXY` 등 프록시를 쓰는지, 그 프록시가 TLS를 검사하는지
- 인증서나 공개키를 핀닝하는지

### 2단계. 공식 테스트 URL로 P-384 지원을 시험합니다

Anthropic은 P-384 인증서를 이미 쓰는 `https://code.claude.com/docs`를 테스트 대상으로 안내합니다. Claude를 호출할 때와 **같은 클라이언트, 같은 프록시, 같은 TLS 설정**으로 이 URL을 요청합니다([API errors 문서 - Test for P-384 support](https://platform.claude.com/docs/en/api/errors#tls-handshake-errors)).

```text
테스트 대상: https://code.claude.com/docs   (P-384 인증서 사용)
조건:        Claude API 호출과 같은 클라이언트 / 프록시 / TLS 설정
실패 신호:   핸드셰이크 단계에서 wrong curve 같은 에러
```

여기서 흔히 하는 실수가 있습니다. 내 노트북 브라우저로 열어 보고 "된다"고 결론 내리는 것입니다. 브라우저는 서버의 런타임, TLS 라이브러리, 프록시 설정과 다릅니다. 운영 서버와 같은 컨테이너 이미지 안에서, 같은 프록시 환경변수로 시험해야 합니다.

### 3단계. 에러가 TLS 문제인지 정책 거부인지 나눕니다

HTTP 상태 코드를 받았다면 TLS 핸드셰이크는 이미 성공한 것입니다. TLS 문제는 상태 코드가 나오기 전 연결 단계에서 실패합니다. 이 구분만 해도 어느 팀이 볼 문제인지가 갈립니다.

![연결 순서대로 본 실패 계층: 프록시 정책, TLS 협상, 인증서 검증, HTTP 응답 / Failure layers in order: proxy policy, TLS negotiation, certificate validation, HTTP response](images/claude-api-tls-p384-troubleshooting/fig2.png)

| 보이는 증상 | 실패 지점 | 의심할 것 |
|---|---|---|
| 핸드셰이크 에러, `wrong curve` 류 메시지 | TLS 협상 | TLS 1.2 고정, P-384 미지원 |
| 인증서 검증 실패, 핀 불일치 | 인증서 검증 | 핀닝, 오래된 CA 번들, 검사 프록시 CA 미신뢰 |
| 403 `Access restricted by network policy. Contact IT Administrator.` | HTTP 응답(TLS는 성공) | Managed Agents의 `limited` 네트워크 샌드박스 정책 |
| `proxy refused the connection` 또는 프록시의 403 | 프록시 정책 | 허용 호스트 목록 |

세 번째 줄의 403 메시지 원문은 Managed Agents 문서에 있습니다. `limited` 네트워크 샌드박스에서 다른 조직의 키로 Messages API를 부르면 이 메시지가 납니다([Claude API restrictions in limited sandboxes](https://platform.claude.com/docs/en/managed-agents/limited-sandbox-api-calls)). 같은 주 12월 15일에 이 거부 범위가 넓어졌다는 공지도 있었습니다([릴리스 노트, 2026-12-15](https://platform.claude.com/docs/en/release-notes/overview)). 그래서 "12월 셋째 주부터 Claude 호출이 실패한다"는 신고가 들어오면 두 변경을 모두 의심해야 합니다.

### 4단계. 실패한 구간의 TLS 설정을 고칩니다

공식 권장 순서는 **TLS 1.3 활성화가 먼저, 그다음이 P-384(`secp384r1`) 추가**입니다([API errors 문서](https://platform.claude.com/docs/en/api/errors#tls-handshake-errors)). TLS 1.3을 고르는 이유는 단순합니다. 공지에 "The Claude API will require TLS 1.3 in the future."라고 적혀 있습니다. 지금 P-384만 추가하면 TLS 1.3 필수화 때 한 번 더 손봐야 합니다.

고칠 위치는 환경마다 다릅니다.

![TLS 검사 프록시는 연결을 두 구간으로 나누며, P-384 인증서를 받는 프록시-Anthropic 구간의 설정을 고쳐야 한다 / A TLS-inspecting proxy splits the connection; fix the proxy-to-Anthropic segment](images/claude-api-tls-p384-troubleshooting/fig3.png)

- **애플리케이션이 직접 연결하는 경우**: 코드나 설정에서 TLS 최대 버전을 1.2로 묶어 둔 곳, 곡선 목록을 직접 지정한 곳을 찾아 풉니다.
- **사내 TLS 검사 프록시를 거치는 경우**: 프록시는 TLS를 두 구간으로 나눕니다. 클라이언트-프록시 구간과 프록시-Anthropic 구간입니다. 이 구조에서는 Anthropic의 P-384 인증서를 직접 받는 쪽이 프록시입니다. 그래서 애플리케이션 서버가 아니라 **프록시의 업스트림 TLS 설정**을 점검해야 합니다.
- **Claude Code를 쓰는 경우**: Claude Code는 기본으로 번들된 Mozilla CA와 OS 인증서 저장소를 함께 신뢰합니다. 검사 프록시의 루트 인증서가 OS 저장소에 있으면 추가 설정 없이 동작합니다. 사설 CA는 `NODE_EXTRA_CA_CERTS`로 지정합니다([Enterprise network configuration](https://code.claude.com/docs/en/network-config)).

Claude Code에서 설정이 실제로 읽혔는지는 `claude --debug`로 확인합니다. 문서에 나온 로그 예시는 다음과 같습니다([Enterprise network configuration - Verify your configuration](https://code.claude.com/docs/en/network-config)).

```text
CA certs: Appended extra certificates from NODE_EXTRA_CA_CERTS (/etc/ssl/certs/corp-ca.pem)
mTLS: Loaded client certificate from CLAUDE_CODE_CLIENT_CERT
mTLS: Loaded client key from CLAUDE_CODE_CLIENT_KEY
```

mTLS 클라이언트 인증서를 쓰는 조직이라면 하나 더 알아 둡니다. Claude Code는 연결 리셋이나 TLS 핸드셰이크 에러 같은 연결 단계 실패가 나면 인증서·키 파일을 다시 읽고 재시도합니다. v2.1.232 이전에는 이 재시도 때 파일을 다시 읽지 않았습니다([Enterprise network configuration - mTLS authentication](https://code.claude.com/docs/en/network-config)). 오래된 버전에서 인증서를 교체했다면 재시작이 필요할 수 있습니다.

### 5단계. 인증서 핀닝을 정리합니다

공식 안내는 "remove any leaf or intermediate certificate pins"입니다. 리프(leaf) 인증서나 중간(intermediate) 인증서를 고정해 두었다면 핀을 제거하라는 뜻입니다([API errors 문서](https://platform.claude.com/docs/en/api/errors#tls-handshake-errors)). 인증서 핀닝(certificate pinning)은 클라이언트가 특정 인증서나 공개키만 받아들이도록 고정하는 보안 기법입니다. 키 자체가 P-384로 바뀌었으므로 기존 리프·중간 인증서 핀은 맞지 않게 됩니다.

핀을 그대로 두고 싶다는 보안팀 요청이 올 수 있습니다. 이때 다른 고정 방식이 안전한지는 공식 문서가 말하지 않습니다. 저는 문서에 없는 우회책을 제안하지 않고, 공식 문구를 그대로 전달한 뒤 보안팀 판단에 맡깁니다.

## 삽질 기록과 주의할 점

- **검증 끄기로 해결하지 않습니다.** 급하면 인증서 검증을 끄는 설정이 눈에 들어옵니다. 이건 문제를 고치는 게 아니라 중간자 공격을 열어 두는 일입니다. 공식 안내의 해결책도 TLS 1.3·P-384 활성화와 핀 제거뿐입니다.
- **출처 불명의 환경변수를 쓰지 않습니다.** 검색하다 보면 핀닝을 끈다는 환경변수를 안내하는 블로그가 보입니다. 저는 공식 문서에서 그런 변수를 찾지 못했습니다. 확인되지 않은 변수는 효과가 없거나, 있더라도 언제 사라질지 모릅니다.
- **"브라우저에서는 된다"는 증거가 아닙니다.** 2단계에서 말했듯이 운영 경로와 같은 조건으로 시험해야 합니다.
- **같은 주의 다른 변경과 섞지 않습니다.** 12월 15일 샌드박스 거부 확대는 HTTP 403으로 나타나고, 이번 인증서 변경은 핸드셰이크 실패로 나타납니다. 증상 계층이 다릅니다.

## 고객사에 보낼 점검표

고객사 공지에는 아래 표를 그대로 붙여 씁니다. 업종과 관계없이 공통으로 쓸 수 있게 만들었습니다.

| # | 점검 항목 | 확인 방법 | 담당 |
|---|---|---|---|
| 1 | Claude 호출 경로(클라이언트, 프록시, TLS 라이브러리) 목록화 | 구성 문서, 환경변수 | 개발 |
| 2 | 같은 경로로 `https://code.claude.com/docs` 요청 성공 | 운영과 같은 이미지에서 시험 | 개발 |
| 3 | TLS 1.2 고정 설정 여부, 곡선 목록 지정 여부 | 코드·설정 검색 | 개발 |
| 4 | TLS 검사 프록시의 업스트림 구간 TLS 1.3 또는 P-384 지원 | 프록시 설정 | 보안·인프라 |
| 5 | 리프·중간 인증서 핀 존재 여부 | 코드·설정·MDM 정책 | 보안 |
| 6 | TLS 1.3 필수화 공지 모니터링 담당 지정 | 릴리스 노트 구독 | PM |

## 정리

- 12월 18일부터 Claude API 인증서는 P-384 키를 씁니다. P-384 없는 TLS 1.2 구간과 리프·중간 인증서 핀만 고치면 됩니다.
- 진단은 `https://code.claude.com/docs`를 운영과 같은 경로로 요청하는 것부터 시작합니다. HTTP 상태 코드가 나오면 TLS 문제가 아닙니다.
- 고칠 때는 TLS 1.3을 먼저 켭니다. 향후 TLS 1.3 필수화까지 한 번에 대비됩니다.

## 자주 묻는 질문(FAQ)

### Claude API P-384 인증서 변경으로 코드를 고쳐야 하나요?

대부분은 고칠 것이 없습니다. 공식 공지도 "Most clients need no changes."라고 적었습니다. P-384 없이 TLS 1.2만 쓰는 클라이언트·프록시, 또는 인증서 핀닝을 쓰는 경우에만 조치가 필요합니다.

### Claude API는 언제부터 TLS 1.3을 필수로 요구하나요?

2026년 12월 20일 기준으로 시행일은 공개되지 않았습니다. 공식 문서에는 "in the future"라고만 적혀 있습니다. 지금 TLS 1.3을 켜 두면 시행일과 관계없이 대비가 끝납니다.

### TLS 1.3을 켤 수 없는 레거시 환경은 어떻게 하나요?

공식 문서가 제시하는 대안은 TLS 1.2에서 P-384 곡선(`secp384r1`)을 활성화하는 것입니다. 다만 TLS 1.3 필수화 이후에는 이 방법도 통하지 않습니다. 레거시 구간 앞에 TLS 1.3을 지원하는 프록시를 두는 등의 이전 계획을 미리 세워 두는 편이 좋습니다.

### 403 에러가 나는데 이번 인증서 변경 때문인가요?

아닙니다. 403을 받았다면 TLS 핸드셰이크는 성공한 것입니다. Managed Agents의 `limited` 샌드박스 정책이나 사내 프록시의 허용 호스트 정책을 먼저 확인합니다.

### 인증서 핀닝은 전부 없애야 하나요?

공식 안내는 리프·중간 인증서 핀을 제거하라는 것입니다. 그 밖의 고정 방식에 대해서는 공식 문서가 따로 말하지 않습니다. 보안 정책상 핀이 필요하면 공식 문구를 근거로 보안팀과 협의합니다.

### Do I need to change my code for the Claude API P-384 certificate change?

Usually not. Only clients or proxies that use TLS 1.2 without P-384, or that pin leaf or intermediate certificates, need changes. Enabling TLS 1.3 is the recommended fix because the Claude API will require TLS 1.3 in the future.

## 참고 자료

- [Claude Platform release notes](https://platform.claude.com/docs/en/release-notes/overview) — 2026-12-18 TLS 인증서 P-384 전환 공지, 2026-12-15 limited 샌드박스 거부 확대 공지
- [Claude API errors - TLS handshake errors](https://platform.claude.com/docs/en/api/errors#tls-handshake-errors) — 대상 호스트, 테스트 URL, `wrong curve`, `secp384r1`, 핀 제거 안내
- [Claude API restrictions in limited sandboxes](https://platform.claude.com/docs/en/managed-agents/limited-sandbox-api-calls) — 403 `Access restricted by network policy` 메시지
- [Claude Code - Enterprise network configuration](https://code.claude.com/docs/en/network-config) — 프록시, CA 저장소, `NODE_EXTRA_CA_CERTS`, mTLS, `claude --debug`

---

*고객사 현장에 들어가 사내 프록시·폐쇄망 환경에 LLM API를 붙이는 AI 컨설턴트/FDE가 썼습니다. 이 글의 사실은 2026년 12월 20일에 공식 문서를 다시 열어 확인했습니다.*
