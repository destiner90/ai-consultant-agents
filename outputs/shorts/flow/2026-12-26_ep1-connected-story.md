# EP1 에펠탑 브릭 모형 지진 테스트 — 컷이 이어지는 버전 (Google Flow, 심의 안전판)

## 왜 컷이 따로 놀았나
처음 쓴 프롬프트는 컷마다 처음부터 새로 장면을 만들게 되어 있었습니다. 그래서 아래 다섯 가지가 컷마다 달라졌습니다.

1. **장소·시간·카메라 방향이 컷마다 다름** → 같은 광장, 같은 시간이라는 느낌이 사라짐
2. **컷 1에 너무 많은 내용을 담음** (붕괴 → 되감기 → 소개를 8초에) → 모델이 뒤죽박죽 처리
3. **앞 컷이 끝난 모습을 다음 컷이 모름** → Bob 위치, 리모컨, 건물 상태가 끊김
4. **원인과 결과 연결이 약함** → "버튼을 누른다 → 그래서 운석이 온다 → 그래서 무너진다"가 화면으로 이어지지 않음
5. **새 컷을 매번 새로 생성함** → Flow의 이어 만들기(Extend) 기능을 쓰지 않음

## 고친 방식
- **장면 설정(SCENE BIBLE)** 블록을 4컷 모두에 똑같이 붙입니다. 장소, 빛, 카메라 방향, 소품을 여기서 고정합니다.
- 각 컷은 **"시작 모습 → 일어나는 일 → 끝 모습"**으로 씁니다. 다음 컷의 시작 모습은 앞 컷의 끝 모습과 **같은 문장**으로 씁니다.
- 컷 2~4는 **Extend(이어 만들기)**로 만듭니다. 앞 컷의 마지막 장면에서 바로 이어지게 하기 위해서입니다.
- 심의 대비: 실제 도시가 아니라 **Bob의 시험장에 지은 장난감 모형**으로 설정합니다. 무기 대신 **지진대(셰이크 테이블) 테스트**를 쓰고, 사람은 나오지 않습니다.
- 이야기는 하나의 질문으로 끝까지 갑니다. **"Bob이 만든 거대한 브릭 에펠탑은 지진 3단계를 버틸까?"**
  - 컷 1: 질문 제시
  - 컷 2: 1·2단계 흔들기
  - 컷 3: 최대 단계와 붕괴
  - 컷 4: 결과를 보드에 적고, 다시 짓기와 다음 화 예고
- 콜드 오프닝(붕괴 장면 먼저 보여 주기)은 **편집할 때** 컷 3 끝부분 1초를 맨 앞에 복사해서 만듭니다. 생성할 때 넣지 않습니다.

---

## 공통 블록 — 4컷 모두 맨 뒤에 붙인다

```
SCENE BIBLE (keep identical in every shot): Bob's outdoor brick test yard on a sunny day: a wide flat green field with a huge square yellow-and-black striped shake table platform in the middle. On the platform stands a gigantic toy model of the Eiffel Tower built from thousands of brown plastic toy bricks, clearly a toy model, about 50 times taller than Bob. A small control booth with a big lever and a 3-level dial on the right side of the frame. A whiteboard scoreboard on the left. Clear blue sky. Camera always stays on the south side of the yard looking north at the model; the model fills the upper part of the vertical frame. Bob (see reference): small blocky toy figure, square yellow head, big round black goggles, red t-shirt with a white B, blue pants, white gloves, a yellow hard hat. Bob always appears in the lower part of the frame. No other people. Style: stylized blocky toy-brick world, chunky plastic bricks, bright saturated colors, playful cartoon physics, vertical 9:16, smooth cinematic camera, no on-screen text, no logos, no real people, no gore. Ambient audio: birds, light wind, consistent across shots.
```

---

## 컷 1 — 질문 (모드: Ingredients to Video, 재료: Bob 이미지)

```
START: Low camera in the test yard looking up at the gigantic brick Eiffel Tower model on the shake table.
ACTION: Bob walks into frame carrying one last brown brick, climbs a small ladder and clicks it onto the base of the model, then hops down. The camera tilts up the full height of the huge model, then back down to Bob, who puts on his hard hat and walks to the control booth. Bob says: "Day one. Can my brick Eiffel Tower survive an earthquake?"
END: Bob stands in the control booth on the right, hand on the big lever, the dial pointing at level 1; the model stands perfectly still.
```
+ 공통 블록

## 컷 2 — 1·2단계 (모드: **Extend**, 컷 1 끝에서 이어 만들기)

```
START: Continuing directly from the previous shot: Bob stands in the control booth, hand on the lever, the dial at level 1; the model stands still.
ACTION: Bob pulls the lever. The shake table rumbles gently; the giant brick model sways slightly and a few small bricks fall from the top. Bob nods confidently and turns the dial to level 2: the shaking gets stronger, the model wobbles, bricks rain from the upper deck, but it stays standing. Bob wipes his forehead. Audio: lever clunk, low mechanical rumble growing louder, bricks clattering.
END: The model is still standing but cracked and leaning slightly; Bob's hand hovers over the dial, now pointing toward level 3.
```
+ 공통 블록

## 컷 3 — 최대 단계와 붕괴 (모드: **Extend**, 컷 2 끝에서 이어 만들기)

```
START: Continuing directly from the previous shot: the model is cracked and leaning slightly; Bob's hand hovers over the dial.
ACTION: Bob turns the dial all the way to level 3 and the table shakes violently. The lower arches pop apart, thousands of brown bricks burst outward, and the whole giant model slowly tilts to the left of the frame and starts to fall. Bob ducks behind the booth window. Camera shakes. Audio: heavy rumble, rising tension, huge crash of plastic bricks.
END: The giant brick model is mid-fall, tilted strongly to the left, bricks raining, dust rising from the table.
```
+ 공통 블록

## 컷 4 — 결과, 다시 짓기, 다음 화 예고 (모드: **Extend**, 컷 3 끝에서 이어 만들기)

```
START: Continuing directly from the previous shot: the giant brick model is mid-fall, tilted strongly to the left.
ACTION: The model crashes onto the empty grass in slow motion, bricks bouncing everywhere. Bob walks out of the booth, picks up a marker and writes a big red mark on the whiteboard scoreboard. Then he rubs his hands, smiles, and starts stacking the fallen bricks back up in a quick time-lapse. He turns to the camera and points at the next empty shake table, where a leaning tower shape is covered by a big cloth. Bob says: "Level three wins. Next... the leaning tower."
END: Bob pointing at the covered leaning tower shape on the second shake table.
```
+ 공통 블록

---

## Flow에서 작업하는 순서
1. 컷 1을 **Ingredients to Video**로 2개 생성하고, 나은 것을 **장면(Scene)에 추가**합니다.
2. 장면 편집 화면에서 컷 1 오른쪽의 **+ → Extend**를 고르고, 컷 2 프롬프트를 붙여 넣습니다.
3. 컷 3과 컷 4도 같은 방법으로 앞 컷에 Extend합니다.
4. 중간 컷이 마음에 안 들면 **그 컷만** 다시 생성합니다. 이때 앞 컷은 그대로 둡니다.
5. Extend 결과가 앞 컷과 어긋나면 앞 컷의 마지막 프레임을 이미지로 저장해서 **Frames to Video의 시작 프레임**으로 넣고 같은 프롬프트로 다시 생성합니다.
6. 4컷이 다 이어지면 장면 전체를 다운로드합니다.

## 편집할 때 넣을 자막
| 시점 | 자막 |
|---|---|
| 맨 앞 1초 (컷 3 끝부분을 복사해서 붙임) | `Can a BRICK Eiffel Tower survive an earthquake?` |
| 컷 1 | `DAY 1 / 100 · BRICK EIFFEL TOWER` |
| 컷 2 | `LEVEL 1` → `LEVEL 2` |
| 컷 3 | `LEVEL 3 !!` |
| 컷 4 | `SURVIVED: LEVEL 2` → `Next: Leaning Tower` |
