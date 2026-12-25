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
SCENE_LIST = ("bob_tower", "tower_blast")


def default_scene():
    s = RCFG.get("scene", "bob_tower")
    return s if s in SCENE_LIST else "bob_tower"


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
    if isinstance(x, bool):
        return "true" if x else "false"
    if isinstance(x, (int, float)):
        return repr(x)
    if isinstance(x, str):
        return json.dumps(x)  # JSON 문자열은 Luau 문자열로도 유효(ASCII)
    raise TypeError(x)


def render_sources(v, out_dir):
    """장면 템플릿의 --@PARAMS / --@CAMERA 표를 실제 값으로 바꿔 out_dir에 쓴다."""
    keys = ["seed", "shape", "width", "depth", "layers", "blasts", "radius", "pressure",
            "introSeconds", "watchSeconds", "resultSeconds", "title"]
    if v["scene"] == "bob_tower":
        keys += ["outroSeconds", "bobDistance", "bobAngle", "episode"]
    params = {k: v[k] for k in keys}
    body = ", ".join(f"{k} = {lua_value(val)}" for k, val in params.items())
    pal = ", ".join(f"Color3.fromRGB({a}, {b}, {c})" for a, b, c in v["palette"])
    ptable = "{\n\t" + body + ",\n\tbrick = Vector3.new(4, 2, 4),\n\tpalette = { " + pal + " },\n}"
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


def scene_seconds(v):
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


def cut_points(segs, total=None):
    """첫 검은 구간의 끝 = 시작, 그다음 검은 구간의 시작 = 끝."""
    if not segs:
        raise RuntimeError("검은 시작 화면을 찾지 못했습니다. OBS가 게임 화면을 찍고 있는지 확인하세요.")
    start = segs[0][1]
    after = [s for s in segs[1:] if s[0] > start + 3]
    end = after[0][0] if after else total
    if end is None or end - start < 4:
        raise RuntimeError(f"장면 길이가 이상합니다 (시작 {start:.1f}s, 끝 {end}).")
    return start, end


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
    p = subprocess.run([ffmpeg(), "-hide_banner", "-loglevel", "error", "-i", str(video)], capture_output=True, text=True, encoding="utf-8", errors="replace")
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
    subprocess.run([ffmpeg(), "-y", "-hide_banner", "-loglevel", "error", "-i", str(recording),
                    "-vf", "fps=1/2,scale=480:-2,drawtext=text='%{pts\\:hms}':x=8:y=8:fontsize=28:fontcolor=yellow:box=1:boxcolor=black,tile=6x6",
                    "-frames:v", "1", str(out_png)], check=False)
    if not out_png.exists():  # drawtext(글꼴)가 없는 ffmpeg면 시간 표시 없이
        subprocess.run([ffmpeg(), "-y", "-hide_banner", "-loglevel", "error", "-i", str(recording),
                        "-vf", "fps=1/2,scale=480:-2,tile=6x6", "-frames:v", "1", str(out_png)], check=False)
    return out_png


def post(recording, shot_id, variant):
    recording = Path(recording)
    work = BUILD / f"roblox-{shot_id}"
    work.mkdir(parents=True, exist_ok=True)
    segs = black_segments(recording)
    try:
        start, end = cut_points(segs)
    except RuntimeError:
        sheet = contact_sheet(recording, work / "contact.png")
        print(f"녹화 파일: {recording}")
        print(f"녹화 미리보기 그림: {sheet}  ← 이 그림을 Claude에게 보내 주세요")
        raise
    crop = RCFG.get("viewport_crop")  # [x, y, w, h] 직접 정할 때만. null이면 검은 시작 화면으로 자동 감지
    if not crop:
        crop = detect_viewport(recording, (segs[0][0] + segs[0][1]) / 2)
        if crop:
            print(f"게임 화면 자동 감지: x={crop[0]} y={crop[1]} {crop[2]}x{crop[3]}")
    pre = f"crop={crop[2]}:{crop[3]}:{crop[0]}:{crop[1]}," if crop else ""
    vf = pre + "crop=trunc(ih*9/16/2)*2:ih:(iw-trunc(ih*9/16/2)*2)/2:0,scale=1080:1920,fps=30,format=yuv420p"
    voice = hook_voice(variant["title"], work / "hook.wav")
    out = VIDS / f"roblox-{shot_id}.mp4"
    VIDS.mkdir(parents=True, exist_ok=True)
    cmd = [ffmpeg(), "-y", "-hide_banner", "-loglevel", "error", "-ss", f"{start:.3f}", "-to", f"{end:.3f}", "-i", str(recording)]
    game_audio = has_audio(recording)
    if voice:
        cmd += ["-i", str(voice)]
    if game_audio and voice:
        af = "[0:a]volume=0.8[g];[1:a]adelay=300|300,volume=1.6[v];[g][v]amix=inputs=2:duration=first:normalize=0[a]"
        cmd += ["-filter_complex", f"[0:v]{vf}[vv];{af}", "-map", "[vv]", "-map", "[a]"]
    elif voice:
        cmd += ["-filter_complex", f"[0:v]{vf}[vv];[1:a]adelay=300|300,apad[a]", "-map", "[vv]", "-map", "[a]", "-shortest"]
    elif game_audio:
        cmd += ["-vf", vf]
    else:
        cmd += ["-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo", "-vf", vf, "-map", "0:v", "-map", "1:a", "-shortest"]
    cmd += ["-c:v", "libx264", "-preset", "medium", "-crf", "20", "-c:a", "aac", "-b:a", "160k", "-ar", "48000",
            "-movflags", "+faststart", str(out)]
    subprocess.run(cmd, check=True)

    if variant.get("scene") == "bob_tower":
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
        "language": "en", "seconds": round(end - start, 1), "variant": variant,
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


def run_director(server, client):
    name = mcp_server_name()
    prompt = (f"서버 스크립트 {server.relative_to(ROOT).as_posix()} 와 클라이언트 스크립트 "
              f"{client.relative_to(ROOT).as_posix()} 를 Studio에 넣고 Play 모드로 플레이테스트를 시작해.")
    p = subprocess.run([claude_exe(), "-p", prompt, "--agent", "roblox-director", "--output-format", "json",
                        "--max-budget-usd", str(RCFG.get("agent_cap_usd", 1.0)), "--permission-mode", "acceptEdits",
                        "--allowedTools", f"Read mcp__{name}__*",
                        "--disallowedTools", "Bash Write Edit NotebookEdit WebFetch WebSearch Agent"], capture_output=True, text=True, encoding="utf-8", errors="replace", cwd=ROOT)
    try:
        r = json.loads(p.stdout)
    except json.JSONDecodeError:
        sys.exit(f"에이전트 실행 실패: {p.stderr[-500:]}")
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
    server, client = render_sources(v, BUILD / f"roblox-{shot_id}")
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
        run_director(server, client)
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
    elif cmd == "frames":
        rec = argv[1] if len(argv) >= 2 else "latest"
        if rec == "latest":  # OBS 녹화 폴더에서 가장 최근 파일
            d = Path(obs_client().get_record_directory().record_directory)
            files = sorted([f for f in d.iterdir() if f.suffix.lower() in (".mp4", ".mkv", ".mov")], key=lambda f: f.stat().st_mtime)
            if not files:
                sys.exit(f"녹화 파일이 없습니다: {d}")
            rec = files[-1]
        print(f"녹화 파일: {rec}")
        print(f"미리보기 그림: {contact_sheet(rec, BUILD / 'contact.png')}")
    elif cmd == "check":
        return 0 if check() else 1
    else:
        print(__doc__); return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
