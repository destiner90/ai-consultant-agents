---
title: "HWP RAG 파싱, Docling·MarkItDown은 읽을까? README로 확인 (2026)"
description: "Docling, MarkItDown, Unstructured의 GitHub 문서에서 HWP 지원 여부를 직접 확인하고, 전용 파서 pyhwp와 변환 경로 중 무엇을 고를지 정리했습니다."
tags: [RAG, HWP, 문서파싱, Docling, Python]
series: "한국어 문서 RAG 실무"
slug: hwp-rag-parsing-options
keywords: [HWP RAG, HWP 파싱, Docling HWP, 한글 문서 RAG 전처리, HWP parser Python]
sources:
  - https://raw.githubusercontent.com/docling-project/docling/main/docs/usage/supported_formats.md
  - https://raw.githubusercontent.com/docling-project/docling/main/README.md
  - https://raw.githubusercontent.com/microsoft/markitdown/main/README.md
  - https://raw.githubusercontent.com/Unstructured-IO/unstructured/main/README.md
  - https://raw.githubusercontent.com/mete0r/pyhwp/master/README
---

> **TL;DR** — 2026-12-20 기준 Docling과 MarkItDown의 GitHub 지원 형식 목록에는 HWP가 없고, Unstructured README에도 언급이 없습니다. 확인된 HWP 전용 파서는 HWP v5를 읽는 pyhwp(AGPL-3.0)였습니다. 그래서 "전용 파서"와 "먼저 변환" 두 경로를 공개 가능한 샘플로 시험해 고르는 것이 안전합니다.

> **EN summary** — HWP is the file format of Hancom Office, the word processor widely used in Korean companies and government. This post checks what the GitHub docs of Docling, MarkItDown and Unstructured say about HWP as of 2026-12-20: none of them list it. The only dedicated HWP parser I could verify was pyhwp, which reads HWP v5 and is licensed under AGPL-3.0. The practical takeaway is to test a dedicated parser and a convert-first path on sample files before committing.

![HWP를 RAG에 넣는 세 경로: 범용 파서, 전용 파서, 변환 후 파싱 / Three paths from HWP to a RAG index: generic parser, dedicated parser, convert first](images/hwp-rag-parsing-options/fig1.png)

## 이 글에서 다루는 것
- 대표 오픈소스 파서가 HWP를 지원한다고 문서에 적어 두었는지 (README와 지원 형식 문서 기준)
- HWP 전용 파서 pyhwp가 무엇을 읽고, 쓰기 전에 무엇을 따져야 하는지
- 파서를 고르기 전에 하는 샘플 추출 테스트 절차

대상 독자는 국내 기업·공공 문서로 검색 증강 생성(RAG, Retrieval-Augmented Generation)을 만드는 개발자입니다. 이 글은 직접 돌려 본 성능 측정이 아니라 문서 확인 결과입니다. 표 셀 복원율 같은 수치는 없습니다.

## HWP는 RAG에서 왜 따로 다뤄야 하나요?
HWP는 한컴오피스 한글의 문서 형식으로, 국내 기업과 공공기관 문서에 흔히 섞여 있습니다. 범용 파서의 지원 목록에 들어 있지 않으면 PDF나 DOCX처럼 바로 넣을 수 없어서, 별도 경로를 정해야 합니다.

추출이 깨지면 그 위의 검색과 답변 품질이 나오지 않습니다. 저장소에 있는 제조업 문서 검색 PoC 제안서도 이 점을 1순위 리스크로 두고, 1~2주차에 형식별 샘플 추출 테스트로 파서와 OCR을 고르도록 설계했습니다. 아래 "어떤 테스트를 하나요?" 절차가 그 방식과 같습니다.

## Docling, MarkItDown, Unstructured는 HWP를 읽나요?
2026-12-20 기준으로 세 도구 모두 문서에 HWP를 지원 형식으로 적어 두지 않았습니다. 다만 README에 없다는 것이 "열면 반드시 실패한다"는 증명은 아니므로, 실제 파일로 시험해야 합니다.

![README로 확인한 HWP 지원 여부 표 / HWP support as stated in each GitHub repo](images/hwp-rag-parsing-options/fig2.png)

- **Docling**: 지원 형식 문서(`docs/usage/supported_formats.md`)의 표에 PDF, DOCX·XLSX·PPTX, 레거시 DOC·XLS·PPT, RTF, ODT·ODS·ODP, EPUB, HTML, 이미지 등이 있고 HWP·HWPX는 없습니다. DOC, XLS, PPT, RTF는 LibreOffice가 필요하다고 적혀 있습니다. README의 형식 문장은 "PDF, DOCX, PPTX, XLSX, HTML, EPUB"으로 시작해 "and more"로 끝납니다.
- **MarkItDown**: README 지원 목록은 PDF, PowerPoint, Word, Excel, 이미지, 오디오, HTML, CSV·JSON·XML, ZIP, YouTube URL, EPub이고 HWP는 없습니다.
- **Unstructured**: README는 PDF, HTML, Word 문서 등을 예로 들 뿐 HWP를 언급하지 않습니다. 이 도구는 README만 봤고 별도 문서 사이트의 형식 목록은 보지 못했습니다.

도구 이름 옆의 "지원 안 함"과 "문서에 없음"은 다른 말입니다. 위 표에서도 Unstructured는 "언급 없음"으로 구분했습니다.

## HWP 전용 파서는 무엇이 있고 무엇을 따져야 하나요?
확인된 전용 파서는 pyhwp입니다. pyhwp는 HWP 문서 형식 v5를 해석하는 Python 파서로, 파일 내부 스트림을 꺼내고 OpenDocument(.odt)나 텍스트로 바꾸는 실험적 변환을 제공한다고 README에 적혀 있습니다.

쓰기 전에 README에서 확인한 조건 네 가지를 봐야 합니다.

| 항목 | README에 적힌 내용 | 실무에서 따질 것 |
|---|---|---|
| 지원 범위 | HWP v5 | 더 새로운 HWPX(XML 기반 형식)는 이 문서만으로는 지원 여부를 알 수 없음 |
| 변환 | ODT·텍스트 변환은 실험적 | 표·제목 구조가 남는지 샘플로 확인 |
| 파이썬 버전 | 2.7, 3.5~3.8 | 최신 파이썬 환경이면 별도 가상환경이 필요할 수 있음 |
| 라이선스 | GNU AGPL v3.0 | 사내 서비스로 배포하기 전에 법무·보안팀과 검토 |

HWPX 지원은 어떤 도구에 대해서도 이번에 확인하지 못했습니다. 그래서 HWPX가 많은 고객이라면 이 글의 결론을 그대로 쓰지 말고 HWPX 샘플로 따로 시험하세요.

## 먼저 변환하는 경로는 어떻게 시험하나요?
HWP를 DOCX, ODT, PDF처럼 범용 파서가 읽는 형식으로 먼저 바꾼 뒤 파싱하는 방법입니다. Docling 지원 표에 DOCX, ODT, PDF가 있으므로 변환만 잘 되면 이후 단계는 기존 파이프라인을 재사용할 수 있습니다.

단, 어떤 변환기가 HWP의 표와 제목 계층을 얼마나 보존하는지는 이번에 확인하지 못했습니다. pyhwp의 ODT 변환도 실험적이라고 적혀 있습니다. 그래서 변환 경로는 "가능한 설계"일 뿐 "검증된 해법"이 아닙니다.

## 파서를 고르기 전에 어떤 테스트를 하나요?
공개 가능한 샘플로 경로별 추출 결과를 사람이 대조합니다. 고객 문서는 테스트에 쓰지 않습니다.

![샘플 추출 테스트 흐름 / Sample extraction test before choosing a parser](images/hwp-rag-parsing-options/fig3.png)

1. 표, 다단, 각주가 들어 있는 공개 가능한 공문서 샘플을 5~10개 모읍니다.
2. 경로 A(범용 파서), B(전용 파서), C(변환 후 파싱)로 각각 추출합니다.
3. 표 셀이 맞는 칸에 들어갔는지, 제목 계층이 남았는지, 각주가 본문에 섞이지 않았는지 사람이 대조합니다.
4. 추출이 실패한 문서 목록을 남기고, 실패 유형이 가장 적은 경로를 고릅니다.
5. 스캔본은 텍스트 계층이 없으므로 OCR을 병행할지 따로 정합니다.

## 주의할 점
- 이 글의 "없음"은 2026-12-20에 GitHub 문서를 읽은 결과입니다. 이후 버전에서 바뀔 수 있으니 도입 전에 최신 문서를 다시 보세요.
- 한컴 데이터로더, LangChain·LlamaIndex의 HWP 로더는 GitHub 원문을 열지 못해 표에서 뺐습니다. 없다는 뜻이 아니라 확인하지 못했다는 뜻입니다.
- 처리 시간, 비용, 표 복원율은 측정하지 않았습니다. 위 절차로 직접 재야 합니다.

## 정리
- Docling·MarkItDown의 지원 목록에는 HWP가 없고, Unstructured README에도 언급이 없습니다.
- 확인한 전용 파서 pyhwp는 HWP v5 대상이며 AGPL-3.0이라 라이선스 검토가 먼저입니다.
- 전용 파서와 변환 경로는 샘플 5~10개로 시험해서 고르고, HWPX는 따로 시험합니다.

## 자주 묻는 질문

### Docling은 HWP 파일을 읽을 수 있나요?
2026-12-20 기준 Docling 지원 형식 문서의 표에는 HWP와 HWPX가 없습니다. 목록에 없으므로 기본 경로로 기대하지 말고, 변환 후 투입하거나 직접 시험해 확인하세요.

### HWP와 HWPX는 같은 형식인가요?
같지 않습니다. pyhwp README는 HWP 문서 형식 v5를 대상으로 하며, HWPX 지원은 해당 문서에서 확인되지 않습니다. 두 형식은 파서가 따로 필요할 수 있으니 파일 확장자별로 샘플을 시험하세요.

### pyhwp를 상용 서비스에 써도 되나요?
라이선스가 GNU AGPL v3.0입니다. 네트워크로 서비스를 제공하는 경우 소스 공개 의무가 걸릴 수 있어서, 도입 전에 법무 검토가 필요합니다. 이 글은 법률 자문이 아닙니다.

### Is there a standard HWP loader for RAG pipelines?
I could not confirm one. The Docling and MarkItDown format lists do not include HWP, and Unstructured's README does not mention it. The only dedicated parser I verified was pyhwp (HWP v5, AGPL-3.0), so test it and a convert-first path on your own sample files.

## 참고 자료
- [Docling 지원 형식 문서](https://raw.githubusercontent.com/docling-project/docling/main/docs/usage/supported_formats.md)
- [Docling README](https://raw.githubusercontent.com/docling-project/docling/main/README.md)
- [MarkItDown README](https://raw.githubusercontent.com/microsoft/markitdown/main/README.md)
- [Unstructured README](https://raw.githubusercontent.com/Unstructured-IO/unstructured/main/README.md)
- [pyhwp README](https://raw.githubusercontent.com/mete0r/pyhwp/master/README)

*AI 컨설턴트로 국내 기업의 사내 문서 RAG 도입을 지원하며, 파싱 품질 검증을 PoC 첫 단계로 설계합니다.*
