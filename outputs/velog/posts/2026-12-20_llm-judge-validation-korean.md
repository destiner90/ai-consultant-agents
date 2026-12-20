---
title: "LLM-as-a-judge 검증법: 사람 라벨 50개로 judge 신뢰도 재기 (2026)"
description: "LLM judge를 쓰기 전에 사람 라벨 50개로 일치도(kappa)를 재고, 순서 편향을 확인하고, 규칙 검사와 역할을 나누는 절차를 정리했습니다."
tags: [LLM-as-a-judge, LLM평가, RAG, 평가셋, AI컨설팅]
series: "AI 에이전트 실무"
slug: llm-judge-validation-korean
keywords: [LLM-as-a-judge 사용법, LLM 평가셋 만들기, LLM judge 편향, RAG 평가 방법, LLM judge validation]
sources:
  - https://arxiv.org/abs/2306.05685
  - https://arxiv.org/abs/2406.12624
  - graph/학습/평가셋 구축.md
  - graph/학습/벤더 벤치마크 자체 검증.md
  - outputs/papers/sample-manufacturing-rag/plan.md
---

> **TL;DR** — LLM judge는 사람 라벨 50개 정도와 먼저 비교해 보고, 그 일치도가 기준을 넘을 때만 자동 채점에 쓴다. 일치율(%)만 보면 속기 쉬우니 Cohen's kappa를 함께 보고, 답변 순서를 바꿔 한 번 더 채점해 위치 편향도 확인한다. 규칙으로 확정할 수 있는 항목은 judge에 맡기지 않는다.

> **EN summary** — This post explains how to validate an LLM-as-a-judge before using it for evaluation, with a focus on Korean-language RAG projects. You label about 50 question-answer pairs by hand, score the same pairs with the judge, and compare the two with both percent agreement and Cohen's kappa. You also swap the answer order to check position bias, and keep deterministic checks outside the judge. The main takeaway is that a judge is a measuring instrument, so it needs its own calibration against human labels.

![LLM judge 검증 5단계: 평가셋, 사람 라벨, judge 채점, 일치도, 합격선 / Five steps to validate an LLM judge: eval set, human labels, judge scoring, agreement, pass threshold](images/llm-judge-validation-korean/fig1.png)

## 이 글에서 다루는 것
- judge를 따로 검증해야 하는 이유와 알려진 편향
- 사람 라벨 50개로 일치도를 재는 절차와 kappa 계산
- 규칙 기반 검사와 judge의 역할 분담, 고객에게 합격선을 설명하는 방법

대상 독자는 RAG나 에이전트 PoC의 품질을 숫자로 설명해야 하는 AI 엔지니어와 컨설턴트다.

## LLM-as-a-judge는 무엇이고, 왜 따로 검증해야 하나요?

LLM-as-a-judge는 사람 대신 LLM에게 답변의 품질을 채점시키는 평가 방식이다. 사람이 수백 개 답변을 읽는 비용을 줄여 주지만, judge도 모델이라 틀린다. 그래서 judge를 쓰기 전에 사람 판단과 얼마나 맞는지 먼저 재야 한다.

Zheng 등의 논문(NeurIPS 2023)은 GPT-4 judge가 사람 선호와 80% 넘게 일치했고, 이는 사람끼리의 일치율과 비슷한 수준이라고 보고했다([arXiv 2306.05685](https://arxiv.org/abs/2306.05685)). 같은 논문은 위치 편향(position bias), 길이 편향(verbosity bias), 자기 선호 편향(self-enhancement bias)과 제한된 추론 능력을 한계로 짚는다. 다만 이 결과는 일반 대화형 벤치마크에서 나온 것이다. 한국어 사내 문서 QA에서도 같은 수치가 나온다는 보장은 없다.

그래서 내 문서, 내 루브릭(rubric, 채점 기준표), 내 judge 모델 조합에서 직접 재야 한다.

## 평가셋은 몇 개, 어떻게 만드나요?

처음 검증용으로는 질문 50개 안팎이면 시작할 수 있다. 숫자 자체에 근거가 있는 것은 아니고, 사람이 하루 안에 라벨링할 수 있는 현실적인 크기라서 고른 값이다. 더 중요한 것은 개수가 아니라 구성이다.

저장소의 평가셋 노트(`graph/학습/평가셋 구축.md`)에는 제조 품질문서 검색 PoC를 검토하며 남긴 메모가 있다. 문항 수만 적으면 부족하고, 언어·문서 유형·권한 그룹별로 나눠 뽑는 층화 설계가 필요하다는 지적이다. 논문 계획(`outputs/papers/sample-manufacturing-rag/plan.md`)에는 답할 수 없는 질의를 포함하고, 독립 채점자를 2명 이상 두고, 일치도를 보고한다는 항목이 있다. 이 글의 절차는 그 메모를 일반화한 것이다.

평가셋 구성 체크리스트는 다음과 같다.

1. 문서 유형별로 질문을 고르게 뽑는다(표, 본문, 목록 등).
2. 문서에 답이 없는 질문을 일부 넣는다. "모른다"고 답해야 정답이다.
3. 질문마다 정답과 근거 위치(문서·페이지)를 적는다.
4. 사람 채점자 2명이 독립적으로 라벨을 붙이고, 둘의 일치도부터 확인한다.

4번이 빠지는 경우가 많다. 사람끼리도 의견이 갈리는 문항은 judge에게도 기준선이 될 수 없다.

## 사람 라벨과 judge 점수는 어떻게 비교하나요?

일치율(percent agreement)과 Cohen's kappa를 함께 계산한다. 일치율은 두 채점이 같은 판정을 낸 비율이고, kappa는 우연히 맞을 확률을 빼고 계산한 일치도다. 라벨이 한쪽으로 쏠린 평가셋에서는 일치율만 보면 judge를 과대평가한다.

![일치율 90%인데 kappa가 0인 계산 예시: 전부 pass로 답하는 judge A와 일부 구분하는 judge B / Calculation example where 90% agreement gives kappa 0](images/llm-judge-validation-korean/fig2.png)

위 그림은 사람 라벨이 pass 45개, fail 5개인 가정의 계산 예시다. 실측 데이터가 아니다. 전부 pass라고 답하는 judge A는 일치율이 0.90이지만 우연 일치 기대값도 0.90이라 kappa가 0이다. fail을 3개 잡고 pass 2개를 잘못 fail로 판정한 judge B는 일치율 0.92, kappa 약 0.56이다.

「Judging the Judges」 논문도 같은 방향의 주장을 한다. 저자들은 Cohen's kappa가 일치율보다 judge를 더 잘 구별한다고 보고, 일치율이 높아도 점수가 크게 달라지는 경우가 있다고 지적한다. 같은 논문은 오류 분석에서 프롬프트 복잡도·길이에 대한 민감성과 관대한 채점 경향을 짚었다([arXiv 2406.12624](https://arxiv.org/abs/2406.12624)). 이 논문은 버전에 따라 주요 지표가 kappa에서 Scott's pi로 바뀌었으니, 인용할 때 버전을 확인해야 한다.

kappa 계산 코드는 다음과 같다. 표준 라이브러리만 쓴다.

```python
from collections import Counter

def cohen_kappa(a, b):
    n = len(a)
    po = sum(x == y for x, y in zip(a, b)) / n          # 관측 일치율
    ca, cb = Counter(a), Counter(b)
    pe = sum(ca[k] * cb[k] for k in set(a) | set(b)) / (n * n)  # 우연 일치 기대값
    return po, (po - pe) / (1 - pe)

human = ["pass"] * 45 + ["fail"] * 5
judge = ["pass"] * 50
print(cohen_kappa(human, judge))   # 손으로 계산하면 (0.9, 0.0)
```

scikit-learn을 쓴다면 `sklearn.metrics.cohen_kappa_score`가 같은 값을 계산한다. 계산식은 직접 풀어 확인했고, 위 코드는 이 글을 쓰는 환경에서 실행하지 못했다. 복사해서 쓰기 전에 직접 돌려 보기 바란다.

kappa를 어떻게 해석할지는 합의된 기준이 하나로 정해져 있지 않다. 그래서 "kappa 0.6 이상이면 합격" 같은 선을 정할 때는 근거를 고객과 같이 정해야 한다.

## 위치 편향은 어떻게 확인하나요?

같은 답변 쌍의 순서를 바꿔 judge에게 두 번 채점시키고, 판정이 달라진 비율을 센다. 순서만 바꿨는데 판정이 바뀌면 judge가 내용이 아니라 위치에 반응하는 것이다.

절차는 간단하다.

1. 비교 평가(A와 B 중 나은 답)라면 A/B 순서를 바꿔 한 번 더 채점한다.
2. 두 번 모두 같은 쪽을 고른 경우만 judge의 판정으로 인정한다.
3. 판정이 바뀐 비율을 따로 기록한다. 이 값이 크면 루브릭이나 judge 모델을 바꾼다.

단일 답변을 pass/fail로 채점할 때는 순서 교환이 해당하지 않는다. 그 경우에는 답변 길이를 일부러 늘려 점수가 오르는지 확인하는 방법을 쓴다. 이 부분은 직접 측정한 값이 없어서 수치는 적지 않는다.

## 규칙 검사와 judge 채점은 어떻게 나누나요?

문자열이나 정규식으로 확정할 수 있는 항목은 규칙으로 채점하고, 의미 판단이 필요한 항목만 judge에게 맡긴다. 규칙은 틀리지 않고 비용이 거의 없다.

![규칙 기반 검사와 judge 채점의 역할 분담 표 / Table: which items rule checks grade and which items the LLM judge grades](images/llm-judge-validation-korean/fig3.png)

| 구분 | 규칙 기반 검사 | LLM judge |
|---|---|---|
| 결과의 재현성 | 항상 같음 | 같은 입력에도 달라질 수 있음 |
| 비용 | 거의 없음 | 호출당 비용 발생 |
| 맡길 항목 | 근거 ID, 숫자, 날짜, 형식 | 근거 충실성, 질문 적합성 |
| 검증 필요 여부 | 규칙 테스트만 | 사람 라벨과 일치도 검증 필수 |

규칙으로 걸러내면 judge가 봐야 할 항목이 줄고, 그만큼 사람 라벨링 부담도 준다.

## 삽질 기록과 주의할 점

- **judge가 틀린 문항을 직접 읽지 않는 것.** 일치도 숫자만 보고 넘어가면 루브릭 문제를 놓친다. 불일치 문항을 전부 읽고, 사람이 틀린 건지 judge가 틀린 건지 나눠야 한다.
- **judge와 평가 대상을 같은 모델로 쓰는 것.** 자기 선호 편향이 있다고 알려져 있어서 가능하면 다른 계열을 쓴다.
- **루브릭을 중간에 바꾸는 것.** 바꾸면 일치도를 처음부터 다시 재야 한다.
- **벤더 벤치마크 수치를 그대로 믿는 것.** 저장소 노트(`graph/학습/벤더 벤치마크 자체 검증.md`)에도 신규 모델 성능은 벤더 발표 수치라 고객 문서의 자체 평가셋으로 다시 재야 한다고 적혀 있다.

## 고객에게 PoC 합격선을 어떻게 설명하나요?

"judge가 사람과 얼마나 맞는지"를 먼저 보여 주고, 그다음에 시스템 점수를 보여 준다. 합격선은 두 단계로 나눈다.

1. judge 합격선: 사람 라벨과의 kappa 기준을 사전에 합의한다.
2. 시스템 합격선: judge가 통과한 뒤에, 그 judge로 잰 점수에 기준을 둔다.

이 순서를 지키면 "채점기가 틀렸다"는 반론에 답할 수 있다. 문항 규모와 합격선 숫자는 프로젝트마다 가정이 들어가므로, 제안서에는 가정이라고 명시하는 편이 안전하다.

## 한국어 평가에서 특히 조심할 점은?

한국어는 존댓말·높임 표현과 어순 변화로 같은 뜻이 여러 문장으로 나온다. 그래서 정답 문자열 일치만으로는 채점이 어렵고 judge가 필요해진다. 반대로 숫자·단위 표기(예: 1,000개와 천 개)나 한자어·외래어 표기 차이는 judge가 놓치기 쉬워서 규칙으로 정규화한 뒤 비교하는 편이 낫다. 이 두 가지는 내 관찰이 아니라 한국어 특성에서 추론한 주의 사항이다. 한국어 judge 일치도를 직접 비교한 수치는 확보하지 못했다.

## 정리

- judge는 측정 도구라서 사람 라벨 50개 정도로 먼저 보정한다.
- 일치율은 kappa와 같이 본다. 쏠린 라벨에서는 일치율 90%도 kappa 0일 수 있다.
- 규칙으로 확정되는 항목은 규칙에, 의미 판단만 검증된 judge에 맡긴다.

## 자주 묻는 질문(FAQ)

### 사람 라벨은 정말 50개면 충분한가요?
검증을 시작하기에는 충분하지만 신뢰구간은 넓다. 50개는 하루 안에 끝낼 수 있는 현실적 크기라서 고른 값이다. 판정이 갈리는 문항이 많으면 라벨을 늘려야 한다.

### kappa가 몇이면 judge를 믿어도 되나요?
보편적인 기준선은 없다. 프로젝트의 위험도에 따라 고객과 사전에 합의한다. 먼저 사람 채점자 사이의 kappa를 재서, judge가 그보다 크게 낮은지를 보는 방법이 현실적이다.

### 규칙 검사만으로 평가하면 안 되나요?
형식·숫자·근거 ID 같은 항목은 규칙으로 충분하다. 하지만 답이 근거에 충실한지, 질문에 맞는지는 규칙으로 판정하기 어렵다. 이 부분에서 judge가 필요하다.

### Is an LLM judge reliable enough to replace human evaluation?
Not by default. A judge can match humans well on some tasks, as reported for GPT-4 on general chat benchmarks, but the result depends on your documents, rubric, and model. Validate it against a small set of human labels using Cohen's kappa, check position bias by swapping answer order, and keep human review for the cases where the judge disagrees.

## 참고 자료
- [Judging LLM-as-a-Judge with MT-Bench and Chatbot Arena (arXiv 2306.05685)](https://arxiv.org/abs/2306.05685)
- [Judging the Judges: Evaluating Alignment and Vulnerabilities in LLMs-as-Judges (arXiv 2406.12624)](https://arxiv.org/abs/2406.12624)
- 저장소 노트: `graph/학습/평가셋 구축.md`, `graph/학습/벤더 벤치마크 자체 검증.md`, `outputs/papers/sample-manufacturing-rag/plan.md`

---
기업 문서 RAG와 에이전트 PoC의 평가 설계를 다루는 AI 컨설턴트가 정리했습니다.
