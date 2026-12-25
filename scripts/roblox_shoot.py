#!/usr/bin/env python3
"""Roblox 쇼츠 자동 촬영: 변형 만들기 → OBS 녹화 시작 → (에이전트가 Studio에 장면 넣고 Play) → 녹화 정지 → 자동 편집.

  python scripts/roblox_shoot.py plan                 # 오늘 변형(파라미터)과 장면 스크립트만 만든다
  python scripts/roblox_shoot.py shoot                # 사용자 PC에서: 실제 촬영 + 편집
  python scripts/roblox_shoot.py post <녹화.mp4> [--id ID]   # 이미 녹화한 파일만 편집 (시험용)
  python scripts/roblox_shoot.py check                # OBS·Studio MCP·ffmpeg 준비 상태 확인

준비(사용자 PC, Windows):
  - Roblox Studio 실행, 촬영용 장소(Baseplate) 열어 두기, Assistant 설정 > MCP Servers 에서 Claude Code 연결
  - OBS Studio: 도구 > WebSocket 서버 설정 켜기. 비밀번호는 환경변수 OBS_WS_PASSWORD 로 (채팅에 붙여 넣지 않는다)
    소스는 "창 캡처: Roblox Studio" 하나, Alt+드래그로 게임 화면(뷰포트)만 남게 자르기
  - pip install obsws-python
결과: outputs/shorts/videos/roblox-<id>.mp4 + .json (youtube_upload.py upload roblox-<id> 로 비공개 업로드)
"""
import datetime as dt
import json
import os
import random
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
CFG = json.loads((ROOT / "config/shorts.json").read_text(encoding="utf-8"))
RCFG = CFG.get("roblox", {})
SCENES = ROOT / "scripts/roblox/scenes"
BUILD = ROOT / "outputs/shorts/build"
VIDS = ROOT / "outputs/shorts/videos"
LEDGER = ROOT / "outputs/shorts/usage.jsonl"
LOGBOOK = ROOT / "outputs/shorts/roblox_shots.jsonl"

PALETTES = [
    [(37, 125, 224), (244, 114, 48), (0, 184, 148)],
    [(255, 209, 102), (239, 71, 111), (6, 214, 160), (17, 138, 178)],
    [(230, 57, 70), (241, 250, 238), (69, 123, 157)],
    [(155, 93, 229), (241, 91, 181), (254, 228, 64), (0, 187, 249)],
]
TITLES = [
    "Can {n} blocks survive {b}?",
    "{n} blocks vs {b}. How many are left?",
    "I built a {shape} of {n} blocks. Then {b}.",
    "Will this {shape} stand? {n} blocks, {b}",
]


BOB_TITLES = [
    "Can Bob survive a {n}-block {shape} collapse?",
    "Bob vs a {n}-block {shape}. Does he make it?",
    "Will Bob survive {b} next to {n} blocks?",
    "Bob stands next to {n} blocks. Then {b}.",
]
SCENE_LIST = ("landmark_wreck", "bob_tower", "tower_blast")

# "Bob vs Landmarks" 시리즈: 오래된 공공 건축물만 쓴다(블록으로 단순화한 직접 만든 모형).
LANDMARKS = {
    "eiffel": ("EIFFEL TOWER", "the Eiffel Tower"),
    "pisa": ("LEANING TOWER OF PISA", "the Leaning Tower of Pisa"),
    "bigben": ("BIG BEN", "Big Ben"),
    "pyramid": ("GREAT PYRAMID", "the Great Pyramid"),
    "colosseum": ("COLOSSEUM", "the Colosseum"),
    "tajmahal": ("TAJ MAHAL", "the Taj Mahal"),
}
WEAPONS = {  # 화면 표시, 문장 속 표현
    "meteor": ("METEOR SHOWER", "a meteor shower"),
    "rocket": ("ROCKET BARRAGE", "a rocket barrage"),
    "wrecking": ("WRECKING BALL", "a wrecking ball"),
    "tnt": ("TNT", "TNT"),
    "bowling": ("GIANT BOWLING BALL", "a giant bowling ball"),
}
LANDMARK_TITLES = [
    "Can Bob destroy {name}?",
    "Bob vs {name}: how much is left?",
    "Bob used {weapon} on {name}",
    "Will {name} survive {weapon}?",
]


def default_scene():
    s = RCFG.get("scene", "landmark_wreck")
    return s if s in SCENE_LIST else "landmark_wreck"


def recent_landmarks(n=4):
    if not LOGBOOK.exists():
        return []
    out = []
    for line in LOGBOOK.read_text(encoding="utf-8").splitlines():
        try:
            lm = json.loads(line).get("landmark")
        except json.JSONDecodeError:
            continue
        if lm:
            out.append(lm)
    return out[-n:]


def make_landmark_variant(seed, episode=1, recent=()):
    r = random.Random(seed)
    choices = [k for k in LANDMARKS if k not in recent] or list(LANDMARKS)
    lm = r.choice(choices)
    wp = r.choice(list(WEAPONS))
    v = {
        "scene": "landmark_wreck", "seed": seed, "landmark": lm, "weapon": wp, "episode": int(episode),
        "scale": float(RCFG.get("landmark_scale", 2.5)),
        "bobAngle": r.randint(0, 359), "clockTime": r.choice([9.5, 12, 14.5, 17.2]),
        "introSeconds": 3.5, "weaponSeconds": 3, "countdownSeconds": 3,
        "waveSeconds": [4, 4, 6], "resultSeconds": 4, "outroSeconds": 3,
        "landmarkName": LANDMARKS[lm][0], "weaponName": WEAPONS[wp][0],
        "camera": {"fov": r.choice([45, 50, 55]), "orbitDegPerSec": r.choice([-9, -6, 6, 9]),
                   "startAngle": r.randint(0, 359), "heightFactor": r.choice([0.25, 0.35, 0.5])},
    }
    v["title"] = r.choice(LANDMARK_TITLES).format(name=LANDMARKS[lm][1], weapon=WEAPONS[wp][1])
    v["title"] = v["title"][0].upper() + v["title"][1:]
    return v


def landmark_timeline(v):
    """영상 시작(검은 화면이 걷힌 순간) 기준 초: 마지막 공격 시작, 결과 끝(=다시보기 넣을 곳), 끝."""
    final = v["introSeconds"] + v["weaponSeconds"] + v["countdownSeconds"] + sum(v["waveSeconds"][:2])
    insert = final + v["waveSeconds"][2] + v["resultSeconds"]
    return {"final": final, "replay": (final + 0.3, final + 3.3), "insert": insert, "end": insert + v["outroSeconds"]}


def next_episode(scene):
    """Bob 시리즈 회차 = 지금까지 찍은 같은 장면 수 + 1."""
    if not LOGBOOK.exists():
        return 1
    n = 0
    for line in LOGBOOK.read_text(encoding="utf-8").splitlines():
        try:
            n += json.loads(line).get("scene") == scene
        except json.JSONDecodeError:
            pass
    return n + 1


def blasts_text(k):
    return "one blast" if k == 1 else f"{k} blasts"


def make_variant(seed, scene=None, episode=1):
    """하루치 변형. 모양·크기·폭발 수·카메라·색이 매번 달라진다(반복 콘텐츠 방지)."""
    scene = scene or default_scene()
    if scene == "landmark_wreck":
        return make_landmark_variant(seed, episode, recent_landmarks())
    r = random.Random(seed)
    shape = r.choice(["tower", "tower", "pyramid", "wall"])
    width = r.randint(4, 8) if shape != "wall" else r.randint(10, 16)
    depth = r.randint(4, 8) if shape == "tower" else (width if shape == "pyramid" else 1)
    layers = r.randint(10, 18) if shape != "wall" else r.randint(8, 12)
    blasts = r.choice([1, 1, 2, 3])
    v = {
        "seed": seed, "shape": shape, "width": width, "depth": depth, "layers": layers,
        "blasts": blasts, "radius": r.choice([10, 14, 18, 24]), "pressure": r.choice([300000, 600000, 1000000]),
        "introSeconds": 3, "watchSeconds": r.choice([5, 6, 7]), "resultSeconds": 3,
        "palette": r.choice(PALETTES),
        "camera": {"distance": r.choice([60, 70, 85]), "heightFactor": r.choice([0.4, 0.75, 1.1]),
                   "orbitDegPerSec": r.choice([-12, -8, 8, 12]), "fov": r.choice([40, 50, 60]), "startAngle": r.randint(0, 359)},
    }
    v["scene"] = scene
    v["count"] = count_bricks(v)
    if scene == "bob_tower":
        v.update({"outroSeconds": 2, "bobDistance": r.choice([3, 5, 8, 12]), "bobAngle": r.randint(0, 359),
                  "episode": int(episode)})
        v["title"] = r.choice(BOB_TITLES).format(n=v["count"], b=blasts_text(blasts), shape=shape)
    else:
        v["title"] = r.choice(TITLES).format(n=v["count"], b=blasts_text(blasts), shape=shape)
    return v


def count_bricks(v):
    n = 0
    for layer in range(v["layers"]):
        if v["shape"] == "pyramid":
            s = layer // 2
            n += max(1, v["width"] - s) * max(1, v["depth"] - s)
        else:
            n += v["width"] * v["depth"]
    return n


def lua_value(x):
    if isinstance(x, (list, tuple)):
        return "{ " + ", ".join(lua_value(i) for i in x) + " }"
    if isinstance(x, bool):
        return "true" if x else "false"
    if isinstance(x, (int, float)):
        return repr(x)
    if isinstance(x, str):
        return json.dumps(x)  # JSON 문자열은 Luau 문자열로도 유효(ASCII)
    raise TypeError(x)


def render_sources(v, out_dir):
    """장면 템플릿의 --@PARAMS / --@CAMERA 표를 실제 값으로 바꿔 out_dir에 쓴다."""
    if v["scene"] == "landmark_wreck":
        keys = ["seed", "scale", "landmark", "weapon", "episode", "bobAngle", "clockTime", "introSeconds", "weaponSeconds",
                "countdownSeconds", "waveSeconds", "resultSeconds", "outroSeconds", "title", "landmarkName", "weaponName"]
        ptable = "{\n\t" + ", ".join(f"{k} = {lua_value(v[k])}" for k in keys) + ",\n}"
        return _write_sources(v, out_dir, ptable)
    keys = ["seed", "shape", "width", "depth", "layers", "blasts", "radius", "pressure",
            "introSeconds", "watchSeconds", "resultSeconds", "title"]
    if v["scene"] == "bob_tower":
        keys += ["outroSeconds", "bobDistance", "bobAngle", "episode"]
    params = {k: v[k] for k in keys}
    body = ", ".join(f"{k} = {lua_value(val)}" for k, val in params.items())
    pal = ", ".join(f"Color3.fromRGB({a}, {b}, {c})" for a, b, c in v["palette"])
    ptable = "{\n\t" + body + ",\n\tbrick = Vector3.new(4, 2, 4),\n\tpalette = { " + pal + " },\n}"
    return _write_sources(v, out_dir, ptable)


def _write_sources(v, out_dir, ptable):
    ctable = "{\n\t" + ", ".join(f"{k} = {lua_value(val)}" for k, val in v["camera"].items()) + ",\n}"

    def sub(src, marker, table):
        pat = re.compile(r"\{--@" + marker + r"\n.*?\n\}", re.S)
        if not pat.search(src):
            raise ValueError(f"템플릿에 --@{marker} 표가 없음")
        return pat.sub(lambda m: table, src, count=1)

    out_dir.mkdir(parents=True, exist_ok=True)
    server = sub((SCENES / f"{v['scene']}.server.luau").read_text(encoding="utf-8"), "PARAMS", ptable)
    client = sub((SCENES / f"{v['scene']}.client.luau").read_text(encoding="utf-8"), "CAMERA", ctable)
    (out_dir / "scene.server.luau").write_text(server, encoding="utf-8")
    (out_dir / "scene.client.luau").write_text(client, encoding="utf-8")
    return out_dir / "scene.server.luau", out_dir / "scene.client.luau"


LANDMARK_KEYS = ["seed", "scale", "landmark", "weapon", "episode", "bobAngle", "clockTime", "introSeconds", "weaponSeconds",
                 "countdownSeconds", "waveSeconds", "resultSeconds", "outroSeconds", "title", "landmarkName", "weaponName"]


def install_sources(v, out_dir):
    """Studio에 넣을 스크립트 2개, 회차 값 스니펫, 버전.
    landmark_wreck은 템플릿을 그대로 넣고(한 번만), 회차 값은 ShortParams(JSON)로 바꾼다 → 다음 촬영부터 빠르다.
    다른 장면은 값을 박아 넣은 스크립트라 매번 새로 넣는다."""
    import hashlib
    out_dir.mkdir(parents=True, exist_ok=True)
    if v["scene"] == "landmark_wreck":
        server, client = SCENES / "landmark_wreck.server.luau", SCENES / "landmark_wreck.client.luau"
        params = {k: v[k] for k in LANDMARK_KEYS}
    else:
        server, client = render_sources(v, out_dir)
        params = {}
    version = hashlib.sha1(server.read_bytes() + client.read_bytes()).hexdigest()[:10]
    data = json.dumps({"params": params, "camera": v["camera"]}, ensure_ascii=True)
    snippet = "\n".join([
        "-- 회차 값 넣기 + 설치된 장면 버전 확인 (roblox_shoot.py가 만든 파일)",
        'local rs = game:GetService("ReplicatedStorage")',
        'local v = rs:FindFirstChild("ShortParams") or Instance.new("StringValue")',
        'v.Name = "ShortParams"',
        f"v.Value = [==[{data}]==]",
        "v.Parent = rs",
        'local s = game:GetService("ServerScriptService"):FindFirstChild("ShortScene")',
        'local c = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("ShortCamera")',
        'return "installed=" .. tostring(s and s:GetAttribute("Version")) .. "/" .. tostring(c and c:GetAttribute("Version"))',
    ])
    snip = out_dir / "scene.params.luau"
    snip.write_text(snippet + "\n", encoding="utf-8")
    return server, client, snip, version


WEAPON_DELAY = {"meteor": 1.1, "rocket": 1.0, "wrecking": 1.0, "tnt": 1.05, "bowling": 1.4}  # 발사→명중 초


def landmark_sfx(v):
    """장면 타이밍에 맞춘 효과음 목록. (다시보기 전 시각 기준 [(초, 이름, 볼륨)], 편집 후 시각 기준 [...])"""
    tl = landmark_timeline(v)
    d = WEAPON_DELAY.get(v["weapon"], 1.1)
    c0 = v["introSeconds"] + v["weaponSeconds"]
    w1 = c0 + v["countdownSeconds"]
    w2 = w1 + v["waveSeconds"][0]
    fin = tl["final"]
    pre = [(0.0, "whoosh", 0.6), (v["introSeconds"], "whoosh", 0.5), (v["introSeconds"] + 0.1, "impact", 0.35)]
    pre += [(c0 + i * v["countdownSeconds"] / 3, "beep", 0.9) for i in range(3)] + [(w1, "beep_go", 0.9)]
    pre += [(w1 + h * 0.5 + d, "impact", 0.8) for h in range(2)]
    pre += [(w2 + h * 0.5 + d, "impact", 0.9) for h in range(3)]
    pre += [(max(0, fin + d - 2.2), "riser", 0.8), (fin + d, "boom", 1.0), (fin + 0.6 + d, "boom", 0.7)]
    pre += [(tl["insert"] - v["resultSeconds"], "stinger", 1.8)]
    replay_len = (tl["replay"][1] - tl["replay"][0]) * 2
    post = [(tl["insert"] - 0.15, "whoosh", 0.8), (tl["insert"], "slowmo", 0.9), (tl["insert"] + replay_len, "pop", 0.8)]
    return pre, post


def scene_seconds(v):
    if v["scene"] == "landmark_wreck":
        return 1.5 + landmark_timeline(v)["end"]
    return 1.5 + v["introSeconds"] + v["blasts"] * 0.35 + v["watchSeconds"] + v["resultSeconds"] + v.get("outroSeconds", 0)


# ---------- 편집 ----------
def ffmpeg():
    from shorts_build import ffmpeg_exe
    return ffmpeg_exe()


def black_segments(video):
    """화면 가운데 영역 기준 검은 구간 [(start, end)]. 뷰포트 바깥 Studio 화면이 섞여도 되게 가운데만 본다."""
    p = subprocess.run([ffmpeg(), "-hide_banner", "-i", str(video), "-an",
                        "-vf", "crop=iw*0.3:ih*0.3:iw*0.35:ih*0.35,blackdetect=d=0.25:pic_th=0.95:pix_th=0.08",
                        "-f", "null", "-"], capture_output=True, text=True, encoding="utf-8", errors="replace")
    return [(float(a), float(b)) for a, b in re.findall(r"black_start:([\d.]+) black_end:([\d.]+)", p.stderr)]


def has_audio(video):
    p = subprocess.run([ffmpeg(), "-hide_banner", "-i", str(video)], capture_output=True, text=True, encoding="utf-8", errors="replace")
    return "Audio:" in p.stderr


def merge_segments(segs, gap=1.0):
    out = []
    for a, b in segs:
        if out and a - out[-1][1] < gap:
            out[-1] = (out[-1][0], b)
        else:
            out.append((a, b))
    return out


def cut_points(segs, total=None, expected=None, with_index=False):
    """장면 = 검은 화면이 걷힌 뒤부터 다음 검은 화면까지.
    녹화 앞쪽엔 Studio 로딩 화면 같은 다른 검은 화면이 있을 수 있어서, 후보 중
    expected(장면 길이)에 가장 가까운 구간을, 모르면 길이 8초 이상인 마지막 구간을 고른다."""
    if not segs:
        raise RuntimeError("검은 시작 화면을 찾지 못했습니다. OBS가 게임 화면을 찍고 있는지 확인하세요.")
    segs = merge_segments(segs)
    cands = []
    for i, (_, s) in enumerate(segs):
        after = [x for x in segs[i + 1:] if x[0] > s + 3]
        e = after[0][0] if after else total
        if e is not None and e - s >= 4:
            cands.append((i, s, e))
    if not cands:
        raise RuntimeError(f"장면 길이가 이상합니다 (검은 구간 {segs}).")
    if expected:
        i, s, e = min(cands, key=lambda c: abs((c[2] - c[1]) - expected))
    else:
        long = [c for c in cands if c[2] - c[1] >= 8]
        i, s, e = (long or cands)[-1]
    return (s, e, segs[i]) if with_index else (s, e)


def dark_box(gray, w, h, th=16, frac=0.9):
    """검은 화면 한 장(회색조 바이트)에서 거의 검은 영역의 사각형 (x, y, 폭, 높이). 없으면 None."""
    rows = [y for y in range(h) if sum(1 for v in gray[y * w:(y + 1) * w] if v < th) >= frac * w * 0.3]
    if not rows:
        return None
    y0, y1 = rows[0], rows[-1]
    band = y1 - y0 + 1
    cols = [x for x in range(w) if sum(1 for y in range(y0, y1 + 1) if gray[y * w + x] < th) >= frac * band]
    if not cols:
        return None
    x0, x1 = cols[0], cols[-1]
    return x0, y0, x1 - x0 + 1, band


def detect_viewport(video, t):
    """녹화의 검은 시작 화면(t초)에서 게임 화면 위치를 찾는다. OBS에서 직접 자르지 않아도 된다."""
    p = subprocess.run([ffmpeg(), "-hide_banner", "-i", str(video)], capture_output=True, text=True, encoding="utf-8", errors="replace")
    m = re.search(r"Video:.*?(\d{3,5})x(\d{3,5})", p.stderr)
    W, H = (int(m.group(1)), int(m.group(2))) if m else (1920, 1080)
    sw, sh = 320, 180
    raw = subprocess.run([ffmpeg(), "-hide_banner", "-loglevel", "error", "-ss", f"{t:.2f}", "-i", str(video),
                          "-frames:v", "1", "-vf", f"scale={sw}:{sh},format=gray", "-f", "rawvideo", "-"],
                         capture_output=True).stdout
    if len(raw) < sw * sh:
        return None
    box = dark_box(raw, sw, sh)
    if not box:
        return None
    x, y, w, h = box
    if w * h > 0.97 * sw * sh:  # 화면 전체가 게임 화면이면 자를 필요 없음
        return None
    sx, sy = W / sw, H / sh
    # 가장자리 흐림을 피해 안쪽으로 1칸씩 줄이고 짝수로 맞춘다
    c = [int((x + 1) * sx), int((y + 1) * sy), int((w - 2) * sx), int((h - 2) * sy)]
    return [v - v % 2 for v in c]


def hook_voice(text, wav):
    """제목을 Kokoro로 읽는다. 모델이 없으면 None (게임 소리만 쓴다)."""
    try:
        from shorts_build import Tts, write_wav
        write_wav(wav, Tts("kokoro").say(text))
        return wav
    except SystemExit:
        return None


def contact_sheet(recording, out_png):
    """녹화를 2초에 한 장씩(최대 72초) 뽑아 한 장짜리 그림(바둑판)으로 만든다. 문제를 볼 때 이 그림을 보내면 된다."""
    out_png.parent.mkdir(parents=True, exist_ok=True)
    dur = probe_seconds(recording) or 72
    step = max(2, -(-int(dur) // 36))  # 36칸 안에 영상 전체가 들어가게
    subprocess.run([ffmpeg(), "-y", "-hide_banner", "-loglevel", "error", "-i", str(recording),
                    "-vf", f"fps=1/{step},scale=480:-2,drawtext=text='%{{pts\\:hms}}':x=8:y=8:fontsize=28:fontcolor=yellow:box=1:boxcolor=black,tile=6x6",
                    "-frames:v", "1", str(out_png)], check=False)
    if not out_png.exists():  # drawtext(글꼴)가 없는 ffmpeg면 시간 표시 없이
        subprocess.run([ffmpeg(), "-y", "-hide_banner", "-loglevel", "error", "-i", str(recording),
                        "-vf", f"fps=1/{step},scale=480:-2,tile=6x6", "-frames:v", "1", str(out_png)], check=False)
    return out_png


def font_file():
    """drawtext용 굵은 글꼴. 없으면 None (글자 없이 편집)."""
    for f in ("C:/Windows/Fonts/arialbd.ttf", "C:/Windows/Fonts/segoeuib.ttf",
              "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf"):
        if Path(f).exists():
            return f.replace("\\", "/").replace(":", "\\:")
    return None


def pick_music():
    d = RCFG.get("music_dir") or ""
    if not d or not Path(d).is_dir():
        return None
    files = sorted(f for f in Path(d).iterdir() if f.suffix.lower() in (".mp3", ".wav", ".m4a", ".ogg"))
    return random.choice(files) if files else None


def probe_seconds(video):
    p = subprocess.run([ffmpeg(), "-hide_banner", "-i", str(video)], capture_output=True, text=True, encoding="utf-8", errors="replace")
    m = re.search(r"Duration: (\d+):(\d+):([\d.]+)", p.stderr)
    return round(int(m.group(1)) * 3600 + int(m.group(2)) * 60 + float(m.group(3)), 1) if m else None


def render_edit(recording, start, end, vf, voice, out, tl=None, sfx=None):
    """잘라 내기 + 세로 화면 + (있으면) 슬로모션 다시보기 + 제목 음성 + 배경음악 + 음량 맞추기."""
    inputs = ["-ss", f"{start:.3f}", "-to", f"{end:.3f}", "-i", str(recording)]
    n = 1
    game_audio = has_audio(recording)
    if game_audio:
        ga = "[0:a]aresample=48000,aformat=channel_layouts=stereo,highpass=f=40[ga0]"
    else:
        inputs += ["-f", "lavfi", "-t", f"{end - start:.3f}", "-i", "anullsrc=r=48000:cl=stereo"]
        ga = f"[{n}:a]anull[ga0]"
        n += 1
    ga = ga.replace("[ga0]", "[gaw]")
    chains = [f"[0:v]{vf}[v0]", ga]
    pre, post = sfx or ([], [])
    kit = {}
    if pre or post:
        from sfx_kit import ensure_kit
        kit = ensure_kit()

    def add_sfx(events, src, dst):
        nonlocal n
        if not events:
            chains.append(f"[{src}]anull[{dst}]")
            return
        labs = []
        for i, (at, name, gain) in enumerate(events):
            inputs.extend(["-i", str(kit[name])])
            ms = int(max(0, at) * 1000)
            chains.append(f"[{n}:a]aresample=48000,aformat=channel_layouts=stereo,volume={gain},adelay={ms}|{ms}[{dst}{i}]")
            labs.append(f"[{dst}{i}]")
            n += 1
        chains.append(f"[{src}]{''.join(labs)}amix=inputs={len(labs) + 1}:duration=first:normalize=0[{dst}]")

    add_sfx(pre, "gaw", "ga0")
    length = end - start
    if tl and tl["insert"] < length - 0.5 and tl["replay"][1] < length:
        ra, rb = tl["replay"]
        ins = tl["insert"]
        font = font_file()
        text = (f",drawtext=fontfile='{font}':text='REPLAY  0.5x':x=(w-tw)/2:y=h*0.12:fontsize=86:"
                "fontcolor=white:borderw=6:bordercolor=black") if font else ""
        chains += [
            "[v0]split=3[va][vr][vc]",
            f"[va]trim=0:{ins:.3f},setpts=PTS-STARTPTS[v1]",
            f"[vr]trim={ra:.3f}:{rb:.3f},setpts=2*(PTS-STARTPTS),fps=30,"
            f"crop=iw*0.82:ih*0.82:(iw-iw*0.82)/2:(ih-ih*0.82)/2,scale=1080:1920,setsar=1,eq=saturation=1.15{text}[v2]",
            f"[vc]trim=start={ins:.3f},setpts=PTS-STARTPTS[v3]",
            "[ga0]asplit=3[aa][ar][ac]",
            f"[aa]atrim=0:{ins:.3f},asetpts=PTS-STARTPTS[a1]",
            f"[ar]atrim={ra:.3f}:{rb:.3f},asetpts=PTS-STARTPTS,asetrate=24000,aresample=48000[a2]",
            f"[ac]atrim=start={ins:.3f},asetpts=PTS-STARTPTS[a3]",
            "[v1][a1][v2][a2][v3][a3]concat=n=3:v=1:a=1[vout][gam]",
        ]
    else:
        chains += ["[v0]null[vout]", "[ga0]anull[gam0]"]
        post = []
    if tl and "[gam]" in chains[-1]:
        chains[-1] = chains[-1].replace("[gam]", "[gam0]")
    add_sfx(post, "gam0", "gam")
    mix = ["[gam]volume=0.9[g]"]
    labels = ["[g]"]
    if voice:
        inputs += ["-i", str(voice)]
        mix.append(f"[{n}:a]aresample=48000,aformat=channel_layouts=stereo,adelay=250|250,volume=1.7[vo]")
        labels.append("[vo]")
        n += 1
    music = pick_music()
    if music:
        inputs += ["-stream_loop", "-1", "-i", str(music)]
        mix.append(f"[{n}:a]aresample=48000,aformat=channel_layouts=stereo,volume=0.12[mu]")
        labels.append("[mu]")
        n += 1
        print(f"배경음악: {Path(music).name}")
    mix.append(f"{''.join(labels)}amix=inputs={len(labels)}:duration=first:normalize=0,"
               "loudnorm=I=-14:TP=-1.5:LRA=11,aresample=48000[aout]")
    graph = ";".join(chains + mix)
    cmd = [ffmpeg(), "-y", "-hide_banner", "-loglevel", "error", *inputs, "-filter_complex", graph,
           "-map", "[vout]", "-map", "[aout]", "-c:v", "libx264", "-preset", "medium", "-crf", "19",
           "-r", "30", "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart", "-shortest", str(out)]
    subprocess.run(cmd, check=True)


def post(recording, shot_id, variant):
    recording = Path(recording)
    work = BUILD / f"roblox-{shot_id}"
    work.mkdir(parents=True, exist_ok=True)
    segs = black_segments(recording)
    try:
        expected = (landmark_timeline(variant)["end"] if variant.get("scene") == "landmark_wreck"
                    else scene_seconds(variant) - 1.5)
        start, end, mark = cut_points(segs, probe_seconds(recording), expected, with_index=True)
    except RuntimeError:
        sheet = contact_sheet(recording, work / "contact.png")
        print(f"녹화 파일: {recording}")
        print(f"녹화 미리보기 그림: {sheet}  ← 이 그림을 Claude에게 보내 주세요")
        raise
    crop = RCFG.get("viewport_crop")  # [x, y, w, h] 직접 정할 때만. null이면 검은 시작 화면으로 자동 감지
    if not crop:
        crop = detect_viewport(recording, (mark[0] + mark[1]) / 2)
        if crop:
            print(f"게임 화면 자동 감지: x={crop[0]} y={crop[1]} {crop[2]}x{crop[3]}")
    pre = f"crop={crop[2]}:{crop[3]}:{crop[0]}:{crop[1]}," if crop else ""
    vf = pre + "crop=trunc(ih*9/16/2)*2:ih:(iw-trunc(ih*9/16/2)*2)/2:0,scale=1080:1920,setsar=1,fps=30,format=yuv420p"
    voice = hook_voice(variant["title"], work / "hook.wav")
    out = VIDS / f"roblox-{shot_id}.mp4"
    VIDS.mkdir(parents=True, exist_ok=True)
    tl = landmark_timeline(variant) if variant.get("scene") == "landmark_wreck" else None
    sfx = landmark_sfx(variant) if tl else None
    render_edit(recording, start, end, vf, voice, out, tl, sfx)
    seconds = probe_seconds(out)

    if variant.get("scene") == "landmark_wreck":
        name = LANDMARKS[variant["landmark"]][1]
        desc = "\n\n".join([
            f"Bob vs Landmarks #{variant['episode']}: Bob takes on {name} with {WEAPONS[variant['weapon']][1]}. "
            "Every block falls with real physics, so every run ends differently. Watch the slow-motion replay at the end.",
            "The landmark is a simplified block model I built myself in my own Roblox Studio place "
            "(AI-assisted scripting). Bob is my original character. Title voice: AI (Kokoro TTS).",
            "Which landmark should Bob take on next? Comment below.",
            "#Shorts #physics #destruction",
        ])
        tags = ["Bob vs Landmarks", name.replace("the ", ""), "physics", "destruction", "simulation", "satisfying"]
    elif variant.get("scene") == "bob_tower":
        desc = "\n\n".join([
            f"Experiment #{variant['episode']} in Bob's Block Lab: {variant['count']} blocks, "
            f"{blasts_text(variant['blasts'])}, real physics. Does Bob make it? Watch to the end.",
            "Bob is my own character. Built and filmed in my own Roblox Studio place. "
            "The scene is generated by a script (AI-assisted) and every run plays out differently. "
            "Title voice is an AI voice (Kokoro TTS).",
            "What should Bob try next? Comment the next experiment.",
            "#Shorts #physics #experiment",
        ])
        tags = ["physics", "experiment", "ragdoll", "blocks", "explosion", "Bob's Block Lab"]
    else:
        tags = ["physics", "blocks", "explosion", "simulation", "satisfying"]
        desc = "\n\n".join([
            f"{variant['count']} blocks, {blasts_text(variant['blasts'])}, real physics. "
            f"Built and filmed in my own Roblox Studio place.",
            "The scene is generated by a script (AI-assisted) and every run plays out differently. "
            "Title voice is an AI voice (Kokoro TTS).",
            "#Shorts #physics #blocks",
        ])
    meta = {
        "slug": f"roblox-{shot_id}", "video": out.relative_to(ROOT).as_posix(),
        "title": (variant["title"] + " #Shorts")[:100], "description": desc,
        "tags": tags,
        "category_id": str(RCFG.get("category_id", "20")), "privacy": "private",
        "synthetic_media": False, "made_for_kids": bool(RCFG.get("made_for_kids", False)),
        "language": "en", "seconds": seconds, "variant": variant,
    }
    (VIDS / f"roblox-{shot_id}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"✓ {meta['video']} ({meta['seconds']}초, 자른 구간 {start:.1f}~{end:.1f}s)")
    return meta


# ---------- 촬영 (사용자 PC) ----------
def claude_exe():
    """Windows에서는 claude가 claude.CMD라서 전체 경로로 불러야 한다."""
    exe = shutil.which("claude")
    if not exe:
        sys.exit("claude 명령을 찾지 못했습니다. Claude Code가 설치돼 있는지 확인하세요.")
    return exe


def mcp_server_name():
    if RCFG.get("mcp_server"):
        return RCFG["mcp_server"]
    p = subprocess.run([claude_exe(), "mcp", "list"], capture_output=True, text=True, encoding="utf-8", errors="replace")
    for line in p.stdout.splitlines():
        m = re.match(r"\s*([^:\s]+):", line)
        if m and "roblox" in line.lower():
            return m.group(1)
    sys.exit("Claude Code에 Roblox Studio MCP 서버가 없습니다. Studio > Assistant 설정 > MCP Servers 에서 Claude Code를 연결하세요.")


def obs_client():
    try:
        import obsws_python as obs
    except ImportError:
        sys.exit("pip install obsws-python 를 먼저 하세요.")
    pw = os.environ.get(RCFG.get("obs_password_env", "OBS_WS_PASSWORD"), "")
    return obs.ReqClient(host=RCFG.get("obs_host", "localhost"), port=int(RCFG.get("obs_port", 4455)), password=pw, timeout=5)


def run_director(server, client, snippet, version):
    name = mcp_server_name()
    rel = lambda p: Path(p).resolve().relative_to(ROOT).as_posix()  # noqa: E731
    # Windows에서 claude는 claude.CMD(배치 파일)라 인자 속 줄바꿈이 명령을 끊는다 → 한 줄로 보낸다
    prompt = (f"회차 값 스니펫: {rel(snippet)} / 서버 스크립트: {rel(server)} / 클라이언트 스크립트: {rel(client)} / "
              f"기대 버전: {version} / 순서대로 진행하고 Play 모드로 플레이테스트를 시작해.")
    p = subprocess.run([claude_exe(), "-p", prompt, "--agent", "roblox-director", "--output-format", "json",
                        "--max-budget-usd", str(RCFG.get("agent_cap_usd", 1.0)), "--permission-mode", "acceptEdits",
                        "--allowedTools", f"Read mcp__{name}__*",
                        "--disallowedTools", "Bash Write Edit NotebookEdit WebFetch WebSearch Agent"], capture_output=True, text=True, encoding="utf-8", errors="replace", cwd=ROOT)
    try:
        r = json.loads(p.stdout)
    except json.JSONDecodeError:
        sys.exit(f"에이전트 실행 실패 (종료 코드 {p.returncode}):\n{(p.stderr or '')[-800:]}\n{(p.stdout or '')[-800:]}")
    with open(LEDGER, "a", encoding="utf-8") as f:
        f.write(json.dumps({"agent": "roblox-director", "total_cost_usd": r.get("total_cost_usd"),
                            "ts": dt.datetime.now().isoformat(timespec="seconds"), "session_id": r.get("session_id")}) + "\n")
    res = (r.get("result") or "").strip()
    print(f"[감독] {res[-200:]}  (비용 ${r.get('total_cost_usd', 0):.3f})")
    if "STARTED" not in res:
        sys.exit("Studio 플레이테스트를 시작하지 못했습니다.")


def shoot(seed=None):
    seed = seed or int(dt.datetime.now().strftime("%Y%m%d%H"))
    shot_id = dt.datetime.now().strftime("%Y%m%d-%H%M")
    scene = default_scene()
    v = make_variant(seed, scene, next_episode(scene))
    server, client, snippet, version = install_sources(v, BUILD / f"roblox-{shot_id}")
    o = obs_client()
    if not o.get_record_status().output_active:
        o.start_record()
    for _ in range(20):  # 녹화가 실제로 시작됐는지 최대 5초 확인
        if o.get_record_status().output_active:
            break
        time.sleep(0.25)
    else:
        sys.exit("OBS 녹화가 시작되지 않았습니다. OBS 창에서 '녹화 시작'을 직접 눌러 보고, 뜨는 오류 메시지를 캡처해 주세요.")
    print("● OBS 녹화 시작")
    res = None
    try:
        run_director(server, client, snippet, version)
        time.sleep(scene_seconds(v) + 6)  # 에이전트 응답 지연 + 여유
    finally:
        try:
            if o.get_record_status().output_active:
                res = o.stop_record()
                print("■ OBS 녹화 정지")
            else:
                print("! OBS 녹화가 중간에 멈춰 있었습니다 (OBS 창의 오류 메시지를 확인하세요)")
        except Exception as e:  # noqa: BLE001
            print(f"! OBS 녹화 정지 실패: {e}")
    recording = getattr(res, "output_path", None)
    if not recording:
        sys.exit("녹화 파일 경로를 받지 못했습니다(OBS 30 이상 필요).")
    meta = post(recording, shot_id, v)
    with open(LOGBOOK, "a", encoding="utf-8") as f:
        f.write(json.dumps({"ts": dt.datetime.now().isoformat(timespec="seconds"), "id": shot_id, "seed": seed,
                            "scene": v["scene"], "episode": v.get("episode"), "title": v["title"], "seconds": meta["seconds"]}, ensure_ascii=False) + "\n")
    print(f"RESULT=video roblox-{shot_id}")
    return meta


def latest_recording():
    """OBS 녹화 폴더에서 가장 최근 파일."""
    d = Path(obs_client().get_record_directory().record_directory)
    files = sorted([f for f in d.iterdir() if f.suffix.lower() in (".mp4", ".mkv", ".mov")], key=lambda f: f.stat().st_mtime)
    if not files:
        sys.exit(f"녹화 파일이 없습니다: {d}")
    return files[-1]


def check():
    ok = True
    try:
        print("ffmpeg:", ffmpeg())
    except SystemExit as e:
        ok = False; print("ffmpeg: 없음 -", e)
    print("claude:", shutil.which("claude") or "없음")
    if shutil.which("claude"):
        p = subprocess.run([claude_exe(), "mcp", "list"], capture_output=True, text=True, encoding="utf-8", errors="replace")
        rob = [line for line in p.stdout.splitlines() if "roblox" in line.lower()]
        print("Roblox Studio MCP:", rob[0].strip() if rob else "연결 안 됨")
        ok &= bool(rob)
    try:
        v = obs_client().get_version()
        print("OBS:", v.obs_version, "/ WebSocket", v.obs_web_socket_version)
    except BaseException as e:  # noqa: BLE001
        ok = False; print("OBS 연결 실패:", e)
    print("준비 완료" if ok else "준비 안 됨: 위 항목을 확인하세요")
    return ok


def main(argv):
    if not argv:
        print(__doc__); return 2
    cmd = argv[0]
    if cmd == "plan":
        seed = int(argv[1]) if len(argv) > 1 else int(dt.date.today().strftime("%Y%m%d"))
        v = make_variant(seed)
        s, c = render_sources(v, BUILD / f"roblox-plan-{seed}")
        print(json.dumps(v, ensure_ascii=False, indent=1)); print(f"장면 스크립트: {s.parent}")
    elif cmd == "shoot":
        shoot()
    elif cmd == "post" and len(argv) >= 2:
        shot_id = argv[argv.index("--id") + 1] if "--id" in argv else dt.datetime.now().strftime("%Y%m%d-%H%M")
        seed = int(argv[argv.index("--seed") + 1]) if "--seed" in argv else 1
        post(argv[1], shot_id, make_variant(seed))
    elif cmd == "repost" and len(argv) >= 2:
        # 이미 찍은 녹화를 다시 편집: repost <영상 이름 또는 날짜-시각> [녹화 파일|latest]
        shot_id = argv[1].removeprefix("roblox-").removesuffix(".mp4").removesuffix(".json")
        meta_path = VIDS / f"roblox-{shot_id}.json"
        if not meta_path.exists():
            sys.exit(f"메타데이터가 없습니다: {meta_path}")
        variant = json.loads(meta_path.read_text(encoding="utf-8"))["variant"]
        rec = argv[2] if len(argv) >= 3 else "latest"
        if rec == "latest":
            rec = latest_recording()
        print(f"녹화 파일: {rec}")
        post(rec, shot_id, variant)
    elif cmd == "frames":
        rec = argv[1] if len(argv) >= 2 else "latest"
        if rec == "latest":
            rec = latest_recording()
        print(f"녹화 파일: {rec}")
        print(f"미리보기 그림: {contact_sheet(rec, BUILD / 'contact.png')}")
    elif cmd == "check":
        return 0 if check() else 1
    else:
        print(__doc__); return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
