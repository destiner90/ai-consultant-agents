# Marble Race League 1회차 — 뉴욕 도심 코스 (Google Flow, 컷이 이어지는 버전)

- 길이: **5컷 × 약 8초 ≈ 40초**. 화면은 세로 9:16.
- 이야기: 출발(옥상) → 빌딩 나선 트랙 → 도심 투명 튜브 → 네온 광장 점프대 → 다리 위 결승
- 출전 구슬: **4개**. 생성 AI는 구슬이 많으면 서로 헷갈리기 때문에, 색과 무늬를 아주 다르게 정했다.
- Bob은 실황 해설자로 나온다. 출발 신호와 결승 장면에만 등장한다.
- 심의 대비:
  - 파괴, 사고, 사람이 다치는 장면 없음
  - 실제 브랜드 간판이나 로고 없음 (빈 네온 간판으로 대체)
  - 실제 건물 이름을 쓰지 않고 "뉴욕풍 블록 도시"로 표현

---

## 0. 재료(Ingredients) 2개를 먼저 만든다

**재료 A — 구슬 4개 (이미지 생성)**
```
Product-style photo of four large glossy glass marbles lined up side by side on a white background, each very distinct: 1) RED marble, solid ruby red with a white flame swirl; 2) BLUE marble, deep blue with white ocean-wave swirls; 3) YELLOW marble, golden yellow with sparkling glitter inside; 4) GREEN marble, emerald green with a black zigzag stripe. Bright studio lighting, sharp reflections, toy style.
```
**재료 B — Bob (이미 만들어 둔 Bob 이미지를 그대로 쓴다)**

컷을 만들 때마다 재료 A를 넣는다. Bob이 나오는 컷(1, 5)에는 재료 B도 넣는다.

---

## 1. 공통 블록 — 5컷 모두 맨 뒤에 붙인다

```
SCENE BIBLE (keep identical in every shot): A bright blocky toy-brick version of a New York-style city at golden hour: tall blocky skyscrapers, yellow toy taxis parked along closed streets, green parks, a river with a long suspension bridge. A continuous marble race track runs through the city: a shiny transparent tube and open orange plastic channels with white edges. The four racing marbles (see reference): RED with white flame swirl, BLUE with white wave swirls, YELLOW with glitter, GREEN with black zigzag. Marbles are large, glossy, reflective and always clearly visible; keep each marble's colors exactly the same in every shot. Tiny blocky spectators cheer only from behind barriers and windows, far from the track. Style: stylized blocky toy-brick world, chunky plastic bricks, bright saturated colors, realistic marble rolling physics, vertical 9:16, dynamic low follow-camera, no on-screen text, no logos, no brand names, no real people, no crashes involving people. Audio: rolling glass-marble sounds, distant city ambience and crowd cheers, consistent across shots.
```

---

## 컷 1 — 출발 (모드: Ingredients to Video, 재료 A + B)

```
START: Close-up on a rooftop starting gate on top of the tallest blocky skyscraper: the four marbles sit side by side behind a small red gate, the city spread out far below.
ACTION: The camera slides slowly past each marble in order: RED, BLUE, YELLOW, GREEN, each glinting in the sunset. Bob (see reference), wearing a headset, stands beside the gate, raises a checkered flag and shouts: "Pick your marble... GO!" He drops the flag, the gate flips down and the four marbles roll off together into the track. Audio: wind on the rooftop, a countdown beep, gate clack, marbles starting to roll.
END: The four marbles roll side by side into the top of a spiral track that wraps around the outside of the skyscraper; order: RED, BLUE, YELLOW, GREEN, nearly tied.
```
+ 공통 블록

## 컷 2 — 빌딩 나선 트랙 (모드: **Extend**)

```
START: Continuing directly from the previous shot: the four marbles roll side by side into the top of the spiral track around the skyscraper.
ACTION: A low follow-camera chases the marbles as they spiral down the outside of the skyscraper, faster and faster, windows flashing past, city lights below. On a tight curve, BLUE dives to the inside line and takes the lead; YELLOW swings wide and drops to last. The track exits the bottom of the building into a transparent tube. Audio: accelerating rolling sound, whoosh on each curve.
END: The marbles shoot into a transparent tube above a street lined with yellow toy taxis; order: BLUE first, RED second, GREEN third, YELLOW last.
```
+ 공통 블록

## 컷 3 — 도심 투명 튜브 (모드: **Extend**)

```
START: Continuing directly from the previous shot: the marbles shoot into a transparent tube above a street lined with yellow toy taxis; order: BLUE, RED, GREEN, YELLOW.
ACTION: Inside the transparent tube the camera follows just behind the marbles as they race above the street, between skyscrapers and over a park, spectators waving from windows. The tube splits into two lanes: BLUE and RED take the left lane, GREEN and YELLOW take the right lane, which turns out to be a shortcut. YELLOW's glitter sparkles as it speeds up. Audio: echoing tube rolling sound, crowd "ooh" as the lanes split.
END: The two lanes merge at the edge of a bright neon plaza; order: BLUE first, YELLOW second, RED third, GREEN last.
```
+ 공통 블록

## 컷 4 — 네온 광장 점프대 (모드: **Extend**)

```
START: Continuing directly from the previous shot: the two lanes merge at the edge of a bright neon plaza; order: BLUE, YELLOW, RED, GREEN.
ACTION: The marbles race across a plaza surrounded by huge glowing blank billboards in pink, cyan and yellow light. A big orange jump ramp: each marble flies off it in slow motion, reflections of neon on their glass. BLUE lands badly, bounces off the edge rail and spins out into a soft catch net beside the track. GREEN lands perfectly and gains speed. Audio: rising whoosh, slow-motion airborne hum, soft bounce and a crowd gasp.
END: The track leaves the plaza toward the river; three marbles still racing: YELLOW first, GREEN second, RED third; BLUE resting in the net behind.
```
+ 공통 블록

## 컷 5 — 다리 위 결승 (모드: **Extend**, 마지막에 재료 B Bob 등장)

```
START: Continuing directly from the previous shot: the track leaves the plaza toward the river; YELLOW first, GREEN second, RED third.
ACTION: The marbles roll onto a long track along the top of the suspension bridge, the river and city skyline glowing behind them. In the final stretch GREEN pulls alongside YELLOW; they cross the checkered finish line almost together in extreme slow motion, GREEN ahead by a tiny gap. Confetti bursts. Bob (see reference) in his headset jumps and shouts: "GREEN wins by a hair!" The camera pulls back to show the whole glowing city at dusk. Audio: tense heartbeat, slow-motion finish, confetti pop, crowd roar.
END: GREEN marble sitting on a small golden podium at the finish, YELLOW second, RED third, city skyline behind.
```
+ 공통 블록

---

## Flow에서 작업하는 순서
1. 재료 A(구슬 4개)를 이미지로 만들어 저장합니다. Bob 이미지는 기존 것을 씁니다.
2. 컷 1을 **Ingredients to Video**로 2개 생성하고, 나은 것을 **장면(Scene)에 추가**합니다.
3. 컷 2~5는 앞 컷 오른쪽의 **+ → Extend**로 이어 만듭니다. Extend에서 재료를 넣을 수 있으면 재료 A를 넣습니다.
4. **구슬 색이 바뀌거나 개수가 달라진 컷은 그 컷만 다시 생성**합니다.
5. 다 이어지면 장면 전체를 다운로드합니다.

## 편집할 때 넣을 자막
| 시점 | 자막 |
|---|---|
| 컷 1 시작 | `PICK YOUR MARBLE IN 1 SECOND!` + 구슬 4개 이름표 (RED / BLUE / YELLOW / GREEN) |
| 컷 1 출발 | `RACE 1 · NEW YORK` |
| 컷 2 | 화면 구석에 실시간 순위 `1 BLUE 2 RED 3 GREEN 4 YELLOW` |
| 컷 3 | `SHORTCUT!?` |
| 컷 4 | `BLUE IS OUT!` |
| 컷 5 | `PHOTO FINISH` → `WINNER: GREEN` |
| 끝 | 시즌 순위표 (GREEN 10점, YELLOW 6, RED 4, BLUE 0) + `Did your marble win? Comment!` |
