# EP1 에펠탑 — 컷이 이어지는 버전 (Google Flow)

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
- 이야기는 하나의 목표로 끝까지 갑니다. **"Bob의 100개 지도 첫 번째 핀 = 에펠탑"**
  - 컷 1: 목표 제시
  - 컷 2: 행동
  - 컷 3: 결과
  - 컷 4: 지도에 표시하고 다음 목표 예고
- 콜드 오프닝(붕괴 장면 먼저 보여 주기)은 **편집할 때** 컷 3 끝부분 1초를 맨 앞에 복사해서 만듭니다. 생성할 때 넣지 않습니다.

---

## 공통 블록 — 4컷 모두 맨 뒤에 붙인다

```
SCENE BIBLE (keep identical in every shot): A huge sunny plaza in a blocky toy-brick Paris. A gigantic Eiffel Tower made of thousands of brown toy bricks stands at the north end of the plaza. Midday, clear blue sky, soft clouds. Camera always stays on the south side of the plaza looking north toward the tower; the tower fills the upper part of the vertical frame. Bob (see reference): small blocky toy figure, square yellow head, big round black goggles, red t-shirt with a white B, blue pants, white gloves, brown backpack. Bob always stands in the lower center of the frame with his back partly to the camera, facing the tower. Props: a rolled paper world map, a small red remote with one big round button. Tiny blocky tourists in colorful shirts. Style: stylized blocky toy-brick video game world, chunky plastic bricks, bright saturated colors, playful cartoon physics, vertical 9:16, smooth cinematic camera, no on-screen text, no logos, no real people, no gore. Ambient audio: light city ambience and wind, consistent across shots.
```

---

## 컷 1 — 목표 (모드: Ingredients to Video, 재료: Bob 이미지)

```
START: Low camera behind Bob in the plaza, the gigantic brick Eiffel Tower ahead.
ACTION: Bob walks into frame, stops, and unrolls a world map. The camera moves over his shoulder: on the map, Paris has a red pin with the number 1, and many empty pins around the world. Bob looks up from the map to the giant tower, then back at the camera with a determined grin. Bob says: "Day one of one hundred. Paris."
END: Bob stands in the lower center of the plaza holding the open map, facing the tower; tourists walk around him.
```
+ 공통 블록

## 컷 2 — 행동 (모드: **Extend**, 컷 1 끝에서 이어 만들기)

```
START: Continuing directly from the previous shot: Bob stands in the lower center of the plaza holding the open map, facing the tower.
ACTION: Bob rolls up the map, tucks it into his backpack and pulls out the small red remote. He holds it up toward the camera, then presses the big round button. The sky above the tower turns orange as three giant flaming blocky meteors appear high in the sky. The tourists notice, scream playfully and run out of the plaza to both sides. Audio: a button click, three rising countdown beeps, a low rumble from the sky.
END: The plaza is empty except Bob; three flaming meteors streak down toward the base of the tower; Bob looks up, remote in hand.
```
+ 공통 블록

## 컷 3 — 결과 (모드: **Extend**, 컷 2 끝에서 이어 만들기)

```
START: Continuing directly from the previous shot: three flaming meteors streak down toward the base of the tower; Bob looks up, remote in hand.
ACTION: The meteors slam into the tower's lower legs one after another. Each impact blasts thousands of brown bricks outward; the camera shakes. The lower arches give way and the whole tower slowly tilts to the left of the frame. Bob takes two steps back, covering his head. Audio: three deep booming impacts, crumbling bricks, creaking.
END: The huge brick tower is mid-fall, tilted strongly to the left, a cloud of dust rising from its base; Bob stands small in the lower center.
```
+ 공통 블록

## 컷 4 — 마무리와 다음 화 예고 (모드: **Extend**, 컷 3 끝에서 이어 만들기)

```
START: Continuing directly from the previous shot: the huge brick tower is mid-fall, tilted strongly to the left, dust rising.
ACTION: The tower crashes down across the empty left side of the plaza in slow motion, bricks bouncing, a wave of dust rolls toward the camera and covers Bob. The dust clears: Bob coughs, stands on a small pile of bricks, pulls the world map from his backpack and draws a big check mark over the Paris pin. He turns the map toward the camera: the next pin, on a leaning tower in Italy, starts glowing. Bob grins and says: "Next stop... Pisa."
END: Close-up of the map with the glowing Pisa pin, Bob's grin behind it.
```
+ 공통 블록

---

## Flow에서 작업하는 순서
1. 컷 1을 **Ingredients to Video**로 2개 생성하고, 나은 것을 **장면(Scene)에 추가**합니다.
2. 장면 편집 화면에서 컷 1 오른쪽의 **+ → Extend**를 고르고, 컷 2 프롬프트를 붙여 넣습니다.
3. 컷 3과 컷 4도 같은 방법으로 앞 컷에 Extend합니다.
4. 중간 컷이 마음에 안 들면 **그 컷만** 다시 생성합니다. 이때 앞 컷은 그대로 둡니다.
5. Extend 결과가 앞 컷과 어긋나면 이렇게 해 봅니다.
   - 앞 컷의 마지막 프레임을 이미지로 저장합니다("프레임 저장" 메뉴가 보이면 사용).
   - 그 이미지를 **Frames to Video의 시작 프레임**으로 넣고 같은 프롬프트로 다시 생성합니다.
6. 4컷이 다 이어지면 장면 전체를 다운로드합니다.

## 편집할 때 넣을 자막
| 시점 | 자막 |
|---|---|
| 맨 앞 1초 (컷 3 끝부분을 복사해서 붙임) | `Can Bob destroy the Eiffel Tower?` |
| 컷 1 | `DAY 1 / 100 · PARIS` |
| 컷 2 | `3… 2… 1…` |
| 컷 3 | `DESTROYED 87%` |
| 컷 4 끝 | `Next: Leaning Tower of Pisa` |
