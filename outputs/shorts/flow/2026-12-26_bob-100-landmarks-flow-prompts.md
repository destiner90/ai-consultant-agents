# Bob vs 100 Landmarks — Google Flow 프롬프트 (시즌 1, 1~10화)

- 도구: Google Flow (Veo 영상 생성). 한 클립은 약 8초이므로 **1화 = 4컷 × 8초 ≈ 32초**로 만든다.
- 화면 비율: **세로 9:16**으로 설정한다.
- 프롬프트는 영어로 쓴다. 영어가 결과가 가장 안정적이고, 채널도 해외 시청자용이다.
- 자막(DAY 1/100, % 미터, 등급)은 **편집할 때 넣는다**. 생성 영상 속 글자는 자주 깨지기 때문이다. 프롬프트에도 "no text"를 넣어 두었다.

---

## 0. 먼저 할 일: 캐릭터와 화풍 고정

매 화 Bob 얼굴이 바뀌면 시리즈 느낌이 사라진다. 그래서 순서를 이렇게 잡는다.

1. Flow에서 **이미지로 Bob 기준 이미지**를 먼저 만든다. 아래 "캐릭터 시트" 프롬프트를 쓴다.
2. 마음에 드는 한 장을 **재료(Ingredients)**로 저장한다. Rob도 같은 방법으로 만든다.
3. 영상 컷은 **Ingredients to Video**로 만들고, Bob 이미지를 재료로 넣는다.
4. 컷끼리 이어 붙일 때는 Scene builder에서 **Extend / Jump to**를 쓴다.

### 공통 화풍 블록 (STYLE) — 모든 컷 프롬프트 맨 뒤에 붙인다
```
Style: stylized blocky toy-brick video game world, chunky low-poly plastic blocks, bright saturated colors, clean sunny lighting, playful cartoon physics, slightly exaggerated scale, smooth cinematic camera, vertical 9:16 framing, no on-screen text, no logos, no real people, no gore.
```

### 캐릭터 시트 — Bob (이미지 생성용)
```
Character sheet of "Bob", a small blocky toy-figure demolition expert: square yellow head, big round black goggles pushed up on the forehead, confident grin, red t-shirt with a white letter B, blue pants, white gloves, chunky boots, tiny compared to buildings. Front, side and back views on a plain light background. Same style as: stylized blocky toy-brick video game character, bright colors.
```

### 캐릭터 시트 — Rob (3화부터 등장하는 라이벌)
```
Character sheet of "Rob", Bob's rival: a small blocky toy-figure with a square light-blue head, sleek blue visor goggles, smug smirk, green hoodie with a white letter R, black pants, a tiny clipboard. Front, side and back views on a plain light background. Stylized blocky toy-brick video game character, bright colors.
```

> 컷 프롬프트 속 `Bob (see reference)`는 재료로 넣은 Bob 이미지를 가리킨다.

---

## 1. 인기 Roblox 쇼츠에서 빌려 온 전개 방식

조회수가 잘 나오는 Roblox 계열 쇼츠에서 자주 보이는 전개 장치를 뽑아, 각 화에 하나씩 녹였다. 구조만 빌렸고, 특정 게임의 캐릭터·맵·이름은 쓰지 않는다.

| 장치 | 원래 많이 쓰이는 형태 | 우리 시리즈에 녹인 방식 |
|---|---|---|
| 일차 카운터 챌린지 | "Day 1 of …" 시리즈 | 매 화 "DAY N / 100" + 세계지도 진행도 |
| 콜드 오프닝 | 결말 0.5초 먼저 보여 주기 | 붕괴 순간을 첫 1초에 보여 주고 되감기 |
| Noob vs Pro vs Hacker | 단계별로 실력·도구가 올라감 | 무기 3단계 (망치 → 철구 → 레이저) |
| 라이벌 대결 | 두 사람이 같은 과제로 대결 | Bob vs Rob, 시즌 전적 표시 |
| $1 vs $1,000,000 | 싼 것 vs 비싼 것 비교 | 1달러 무기 vs 백만 달러 무기 |
| 재난 생존 | "이 건물은 살아남을까?" | 공격 3웨이브를 버티는지 % 미터로 표시 |
| 반전 페이크 | 다 끝난 줄 알았는데 반전 | 99%에서 멈춤 → 마지막 한 방 |
| 시청자 투표 | "댓글로 골라 줘" | 지난 화 댓글로 고른 건물 |
| 다시 짓기 반전 | 부수고 나서 재건 | 부순 블록으로 엉뚱한 걸 다시 지음 |
| 클리프행어 | 다음 화 예고로 끝내기 | 매 화 마지막 1초에 다음 건물 실루엣 |

모든 화의 공통 규칙은 세 가지다.
- 첫 1초는 붕괴 장면(콜드 오프닝)으로 연다.
- 마지막 컷은 다음 화 예고로 끝낸다.
- 관광객은 항상 미리 도망가게 한다. 다치는 사람은 나오지 않는다.

---

## 2. 회차별 프롬프트

> 각 컷 프롬프트 뒤에 위의 **STYLE 블록**을 붙여 넣는다.
> "편집 자막" 줄은 프롬프트에 넣지 않는다. 편집할 때 자막으로 넣는 문구다.

### EP1 — DAY 1 / 100 · 에펠탑 · "시즌 시작"
**빌려 온 장치:** 일차 카운터 + 콜드 오프닝
**편집 자막:** `DAY 1 / 100 · PARIS` → `Can Bob destroy the Eiffel Tower?` → `DESTROYED 87%` → `Next: Leaning Tower of Pisa`

- **컷 1 (콜드 오프닝 + 소개)**
```
A huge blocky Eiffel Tower made of thousands of brown toy bricks collapses in slow motion, bricks flying everywhere, then the shot freezes and rewinds quickly. Cut to a low worm's-eye view from the plaza: tiny blocky tourists walk past, the gigantic tower looms overhead against a blue sky. Bob (see reference), tiny at the tower's base, looks up, pulls his goggles down and cracks his knuckles. Audio: a tape-rewind whoosh, city ambience, Bob says "Day one. Let's go big."
```
- **컷 2 (무기 공개 + 카운트다운)**
```
Close-up of Bob (see reference) pressing a big red button on a blocky remote. The sky turns orange as giant flaming blocky meteors appear high above the tower. Tiny blocky tourists run away from the plaza in a funny panic. Fast push-in on the tower. Audio: three countdown beeps, a rising whoosh.
```
- **컷 3 (공격)**
```
Wide shot: blocky meteors slam into the lower arches of the giant brick Eiffel Tower, explosions of orange light, thousands of brown bricks bursting outward, the middle section buckles and the top half tilts. Camera shakes on each impact. Audio: deep booming impacts, crumbling bricks.
```
- **컷 4 (결과 + 다음 화 예고)**
```
Slow-motion replay of the tower's top section falling and shattering into bricks on the plaza, dust clouds. Bob (see reference) stands on a pile of bricks and gives a thumbs up. Final second: a dark silhouette of a leaning tower appears on a glowing world map. Audio: slow-motion low boom, triumphant short sting.
```

### EP2 — DAY 2 / 100 · 피사의 사탑 · "Noob vs Pro vs Hacker 무기"
**빌려 온 장치:** 단계별 상승 (무기 3단계)
**편집 자막:** `DAY 2 / 100 · PISA` → `NOOB weapon` / `PRO weapon` / `HACKER weapon` → `DESTROYED 100%`

- **컷 1**
```
Low angle: a gigantic blocky Leaning Tower of Pisa made of white marble toy bricks, tiny tourists pretending to hold it up. Bob (see reference) walks up with a tiny wooden mallet and taps the base: one single brick falls off. He stares at the camera, unimpressed. Audio: a tiny "tok" sound, comedic silence, crickets.
```
- **컷 2**
```
Bob (see reference) swings a giant black wrecking ball on a crane into the tower's middle floors. A chunk of columns explodes into bricks, the tower leans even more dramatically but stays standing. Tourists run away. Audio: heavy metal swoosh, loud crash.
```
- **컷 3**
```
Bob (see reference) wears glowing green goggles and opens a holographic keyboard; a giant green laser beam slices the tower diagonally from the sky. The top half slides off in a perfect cut. Audio: digital charge-up, laser zap, huge crash.
```
- **컷 4**
```
The entire leaning tower topples over in slow motion and breaks into thousands of white bricks, dust clouds rolling across the square. Bob does a little victory dance. Final second: a silhouette of a clock tower on the glowing world map. Audio: slow-motion rumble, victory sting.
```

### EP3 — DAY 3 / 100 · 빅벤 · "라이벌 Rob 등장"
**빌려 온 장치:** 라이벌 대결 (시즌 전적 시작)
**편집 자막:** `DAY 3 / 100 · LONDON` → `BOB vs ROB` → `BOB 62%` / `ROB 78%` → `ROB WINS · Season: Bob 0 – Rob 1`

- **컷 1**
```
A giant blocky Big Ben clock tower made of sandy-colored bricks with glowing clock faces, low angle. Bob (see reference) arrives confidently, then Rob (see reference) slides in next to him with a clipboard and a smug smirk. They face off like rivals, wind blowing. Audio: clock chime, dramatic western-style whistle, Rob says "My turn first."
```
- **컷 2**
```
Bob (see reference) launches three giant blocky rockets that hit the clock section; bricks and clock pieces explode outward, the clock hands spin wildly. Audio: rocket whooshes, explosions, Bob says "Beat that."
```
- **컷 3**
```
Rob (see reference) calmly pulls a lever: a gigantic bowling ball rolls down the street and smashes the base of the tower; the whole tower wobbles and the spire breaks off. Audio: rolling rumble, massive strike sound like bowling pins, crowd "ooh".
```
- **컷 4**
```
The tower collapses in slow motion. Rob holds a tiny trophy, Bob crosses his arms, annoyed. Final second: silhouette of a pyramid on the glowing world map. Audio: slow-motion boom, Rob laughing, short sting.
```

### EP4 — DAY 4 / 100 · 대피라미드 · "$1 무기 vs $1,000,000 무기"
**빌려 온 장치:** 싼 것 vs 비싼 것 비교
**편집 자막:** `DAY 4 / 100 · GIZA` → `$1 WEAPON` → `$1,000,000 WEAPON` → `DESTROYED 94%`

- **컷 1**
```
A colossal blocky Great Pyramid made of thousands of sandstone toy bricks in a desert, tiny camels and tourists at the base for scale. Bob (see reference) holds a tiny slingshot labeled with a price tag. He fires one pebble; it bounces off harmlessly and hits his own head. Audio: desert wind, "boing", comedic tuba sound.
```
- **컷 2**
```
A gigantic golden blocky drill machine rolls in across the sand, Bob (see reference) waving from the cockpit. Tourists ride camels away quickly. Audio: heavy engine rumble, cash register "ka-ching".
```
- **컷 3**
```
The giant golden drill bores into the side of the pyramid, sandstone bricks spray out like a fountain, cracks spread up the faces, the peak sinks inward. Camera shakes. Audio: grinding drill, crumbling stone, deep rumble.
```
- **컷 4**
```
The pyramid caves in and slides apart in slow motion, a giant sand cloud rising. Bob climbs out of the dust coughing and gives a thumbs up. Final second: silhouette of an oval arena on the glowing world map. Audio: slow-motion collapse, triumphant sting.
```

### EP5 — DAY 5 / 100 · 콜로세움 · "3웨이브를 버틸 수 있을까?"
**빌려 온 장치:** 재난 생존 (% 미터)
**편집 자막:** `DAY 5 / 100 · ROME` → `WAVE 1/3` `WAVE 2/3` `FINAL WAVE` → 미터 `0% → 35% → 61% → ???`

- **컷 1**
```
Aerial orbit around a massive blocky Colosseum made of thousands of travertine toy bricks, tiny tourists inside the arena. Bob (see reference) stands on a hill with three giant red buttons labeled by color. Tourists hurry out of the gates. Audio: crowd murmur, wind, a dramatic drum hit.
```
- **컷 2**
```
Wave one: a rain of blocky cannonballs hits the outer arches; wave two: blocky tornado sweeps through, ripping bricks off the top tier. Quick cuts, camera shakes. Audio: cannon booms, howling wind, crumbling stone.
```
- **컷 3**
```
Final wave: one gigantic blocky meteor descends in slow motion over the arena, shadow covering everything; impact in the middle, a shockwave ring of bricks blasting outward. Audio: rising riser, huge boom, ringing silence.
```
- **컷 4**
```
Dust clears slowly: only one small section of arches is still standing. Bob (see reference) shrugs at the camera. Final second: silhouette of an opera house with shell roofs on the glowing world map. Audio: dust settling, a single brick falling "clink", sting.
```

### EP6 — DAY 6 / 100 · 시드니 오페라하우스 · "99%에서 멈춤"
**빌려 온 장치:** 반전 페이크
**편집 자막:** `DAY 6 / 100 · SYDNEY` → `DESTROYED 99%` → `...` → `100%`

- **컷 1**
```
A huge blocky Sydney Opera House with white shell-shaped roofs made of thousands of white toy bricks, on a blue harbor with tiny boats. Bob (see reference) arrives on a small blocky speedboat holding a giant hammer. Audio: seagulls, waves, Bob says "Easy one."
```
- **컷 2**
```
Bob (see reference) fires blocky torpedoes from the boat; they hit the base, white shells crack and fall into the water one by one, huge splashes. Audio: torpedo whoosh, explosions, splashes.
```
- **컷 3**
```
Everything is destroyed except one single small white shell roof still standing alone. Bob stares at it, then at the camera, in total disbelief. A long awkward pause, wind blowing. Audio: silence, one cricket.
```
- **컷 4**
```
A tiny seagull lands on the last shell roof and it crumbles instantly into bricks. Bob facepalms. Final second: silhouette of a long red suspension bridge on the glowing world map. Audio: soft "pop", crumble, comedic sting.
```

### EP7 — DAY 7 / 100 · 금문교 · "댓글이 고른 건물"
**빌려 온 장치:** 시청자 투표
**편집 자막:** `DAY 7 / 100 · YOU CHOSE THIS` → `SAN FRANCISCO` → `DESTROYED 90%` → `Comment the next one!`

- **컷 1**
```
Bob (see reference) reads a giant scroll of comments that rolls out across the ground, then points dramatically at the horizon: a gigantic blocky red suspension bridge made of thousands of red toy bricks over the bay, fog rolling in. Empty bridge, no cars. Audio: paper unrolling, foghorn, dramatic drum.
```
- **컷 2**
```
A giant blocky crab-shaped robot, piloted by Bob (see reference), climbs out of the water and grabs the bridge cables. Audio: mechanical clanking, waves crashing, Bob shouts "You asked for it!"
```
- **컷 3**
```
The robot snaps the main cables; the bridge deck sways, then whole sections fall into the bay in a chain reaction, massive splashes. Camera shakes. Audio: cable snap twangs, metal groan, splashes.
```
- **컷 4**
```
Slow-motion: a red tower tips over into the fog. Bob waves from the robot. Final second: silhouette of a red-and-white lattice tower on the glowing world map. Audio: slow-motion splash, sting.
```

### EP8 — DAY 8 / 100 · 도쿄타워 · "라이벌 재대결 (협동 반전)"
**빌려 온 장치:** 라이벌 대결 + 협동 반전
**편집 자막:** `DAY 8 / 100 · TOKYO` → `REMATCH` → `BOB + ROB = ?` → `Season: Bob 1 – Rob 1`

- **컷 1**
```
A giant blocky red-and-white lattice tower made of thousands of toy bricks above a blocky city at sunset. Bob and Rob (see references) arrive on opposite sides, each with a giant toy hammer, glaring at each other. Audio: city ambience, rival drumroll.
```
- **컷 2**
```
Both hit the tower legs at the same time from opposite sides; the tower barely shakes. They look at each other, nod, and team up. Audio: two dull "bonk" sounds, then a hopeful music swell.
```
- **컷 3**
```
Bob and Rob (see references) ride a giant blocky rubber duck balloon together and drop it from the sky; it bounces off the tower top and the whole lattice bends and snaps in the middle. Audio: comedic squeak, huge crash, metal groan.
```
- **컷 4**
```
The top half falls in slow motion; Bob and Rob high-five. Final second: silhouette of a ring of standing stones on the glowing world map. Audio: slow-motion crash, buddy-style sting.
```

### EP9 — DAY 9 / 100 · 스톤헨지 · "부수고 다시 짓기"
**빌려 온 장치:** 다시 짓기 반전
**편집 자막:** `DAY 9 / 100 · STONEHENGE` → `DESTROYED 100%` → `...wait` → `Bob rebuilt it?!`

- **컷 1**
```
A giant blocky Stonehenge made of gray stone toy bricks on a green field at sunrise, sheep nearby. Bob (see reference) arrives pushing a giant bowling ball. Sheep run away. Audio: birds, wind, Bob says "Strike time."
```
- **컷 2**
```
The giant bowling ball rolls through the stone circle, knocking every standing stone over like bowling pins in a chain reaction. Audio: rolling thunder, perfect bowling strike, crowd cheer.
```
- **컷 3**
```
Time-lapse: Bob (see reference) quickly stacks the fallen gray bricks back up, but builds them into a goofy giant statue of himself giving a thumbs up. Audio: fast building clicks, upbeat music.
```
- **컷 4**
```
The giant Bob statue wobbles and tips over onto Bob, who pops out of the bricks with a dazed face. Final second: silhouette of a big statue holding a torch on the glowing world map. Audio: wobble, crash, comedic sting.
```

### EP10 — DAY 10 / 100 · 자유의 여신상 · "시즌 1부 결승 (클리프행어)"
**빌려 온 장치:** 결승전 + 클리프행어
**편집 자막:** `DAY 10 / 100 · FINAL ROUND` → `BOB vs ROB` → `BOB 96%` / `ROB 95%` → `BOB WINS · Season: Bob 2 – Rob 1` → `DAY 11: ???`

- **컷 1**
```
A colossal blocky Statue of Liberty made of thousands of green toy bricks on a small island, harbor at golden hour, empty of visitors. Bob and Rob (see references) stand on two blocky boats facing the statue, each holding a different giant remote. Dramatic slow push-in. Audio: waves, epic drum build.
```
- **컷 2**
```
Rob (see reference) launches a swarm of blocky drones that knock bricks off the torch and crown; Bob launches a giant wrecking ball from a crane ship that hits the pedestal. Split-screen feeling, fast cuts. Audio: drone buzzing, heavy swoosh, explosions.
```
- **컷 3**
```
The entire statue topples in slow motion, green bricks raining into the harbor, a giant splash wave lifting both boats. Audio: deep slow-motion rumble, massive splash.
```
- **컷 4**
```
Bob holds a big golden trophy on his boat while Rob sulks. Suddenly the sky darkens and a mysterious giant shadow of an unknown landmark appears on the glowing world map with a question mark. Audio: victory sting cut off by an ominous low drone.
```

---

## 3. 제작·업로드 체크리스트

- [ ] 한 화를 끝까지 만들어 보고 걸린 시간과 크레딧을 기록한다. 화당 비용을 알아야 매일 올릴 수 있는지 판단할 수 있다.
- [ ] 컷 사이 Bob 생김새가 달라지면, 재료 이미지를 다시 넣고 그 컷만 다시 생성한다.
- [ ] 편집(CapCut 등)에서 할 일:
  - 자막(DAY N/100, % 미터, 등급)
  - 효과음 세트: `outputs/shorts/sfx/` (`python scripts\sfx_kit.py`로 생성)
  - 배경음악: YouTube 오디오 보관함
- [ ] 업로드할 때:
  - 설명란에 "AI로 생성한 영상(Google Flow)"이라고 적는다.
  - 실제와 착각할 수 있는 사실적 영상이면 YouTube Studio의 **변경되거나 합성된 콘텐츠** 항목을 '예'로 표시한다.
  - 업로드는 비공개로 하고, 공개 전환은 직접 한다.
- [ ] 이름 정하기: 프롬프트와 제목에는 "Roblox"를 쓰지 않는다. 상표 문제가 있고, 실제 Roblox 영상이 아니기 때문이다. 대신 "blocky", "brick" 같은 표현을 쓴다.
- [ ] 회차를 고를 때: 종교 시설(사원·성당·모스크)과 인물 기념 석상(러시모어 등), 실제 사건을 떠올리게 하는 고층빌딩 공격은 피한다.
