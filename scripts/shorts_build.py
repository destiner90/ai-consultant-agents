#!/usr/bin/env python3
"""쇼츠 대본(JSON) → 세로 영상(mp4) + 업로드용 메타데이터(json). 전부 무료 도구로 만든다.

  python scripts/shorts_build.py outputs/shorts/scripts/2026-12-25_x.json [--tts kokoro|silent]

- 내레이션: Kokoro TTS (오픈소스, 로컬 실행). 모델 파일은 scripts/shorts_setup.py가 받아 둔다.
  --tts silent 는 음성 없이 길이만 맞춘 무음 영상(시험용).
- 화면: scripts/render_short_frames.mjs (Playwright)로 장면·자막 프레임을 만든다.
- 합치기: ffmpeg (PATH, 환경변수 FFMPEG, 또는 pip의 imageio-ffmpeg 순서로 찾는다).
결과: outputs/shorts/videos/<slug>.mp4, <slug>.json
"""
import json
import os
import shutil
import subprocess
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CFG = json.loads((ROOT / "config/shorts.json").read_text(encoding="utf-8"))
MODEL_DIR = Path(os.environ.get("KOKORO_DIR", Path.home() / ".ai-consultant-agents" / "kokoro"))
MODEL = "kokoro-v1.0.int8.onnx"
VOICES = "voices-v1.0.bin"
SR = 24000
LEAD, TAIL = 0.15, 0.30  # 장면 앞뒤 쉼(초)


def ffmpeg_exe():
    exe = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if exe:
        return exe
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except ImportError:
        sys.exit("ffmpeg를 찾지 못했습니다. `pip install imageio-ffmpeg` 하거나 ffmpeg를 설치하세요.")


def node_exe():
    return shutil.which("node") or sys.exit("node가 없습니다. Node.js를 설치하세요.")


class Tts:
    def __init__(self, mode):
        self.mode = mode
        if mode == "kokoro":
            try:
                from kokoro_onnx import Kokoro
            except ImportError:
                sys.exit("kokoro-onnx가 없습니다: python scripts/shorts_setup.py 를 먼저 실행하세요.")
            m, v = MODEL_DIR / MODEL, MODEL_DIR / VOICES
            if not (m.is_file() and v.is_file()):
                sys.exit(f"Kokoro 모델 파일이 없습니다({MODEL_DIR}). python scripts/shorts_setup.py 를 실행하세요.")
            self.k = Kokoro(str(m), str(v))

    def say(self, text):
        """float32 numpy 배열(24kHz mono)을 돌려준다."""
        import numpy as np
        if self.mode == "silent":
            n = max(1, len(text.split()))
            return np.zeros(int(SR * n / 2.6), dtype="float32")
        samples, sr = self.k.create(text, voice=CFG.get("voice", "af_heart"), speed=float(CFG.get("speed", 1.0)), lang="en-us")
        if sr != SR:
            raise RuntimeError(f"예상과 다른 샘플레이트 {sr}")
        return samples.astype("float32")


def write_wav(path, samples):
    import numpy as np
    pcm = (np.clip(samples, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm)


def description(script):
    parts = [script["description"].strip()]
    user = (CFG.get("velog_user") or "").strip().lstrip("@")
    if user:
        parts.append(f"Full write-up (Korean, with figures): https://velog.io/@{user}/{script['slug']}")
    parts.append("Sources:\n" + "\n".join(f"- {u}" for u in script["sources"]))
    parts.append("Narration is an AI voice (Kokoro TTS). The script was drafted with AI help from a written, sourced post and checked before publishing.")
    tags = " ".join("#" + "".join(t.split()) for t in script.get("tags", [])[:3])
    parts.append(f"#Shorts {tags}".strip())
    return "\n\n".join(parts)


def build(script_path, tts_mode="kokoro"):
    import numpy as np
    script_path = Path(script_path).resolve()
    script = json.loads(script_path.read_text(encoding="utf-8"))
    slug = script["slug"]
    work = ROOT / "outputs/shorts/build" / slug
    vids = ROOT / "outputs/shorts/videos"
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    vids.mkdir(parents=True, exist_ok=True)

    # 1) 프레임
    subprocess.run([node_exe(), str(ROOT / "scripts/render_short_frames.mjs"), str(script_path), str(work)], check=True, cwd=ROOT)
    frames = json.loads((work / "frames.json").read_text(encoding="utf-8"))

    # 2) 장면별 내레이션 → 하나의 wav, 장면 길이
    tts = Tts(tts_mode)
    audio, scene_secs = [], []
    for sc in script["scenes"]:
        s = tts.say(sc["say"])
        s = np.concatenate([np.zeros(int(SR * LEAD), "float32"), s, np.zeros(int(SR * TAIL), "float32")])
        audio.append(s)
        scene_secs.append(len(s) / SR)
    write_wav(work / "narration.wav", np.concatenate(audio))

    # 3) 프레임마다 보여 줄 시간: 장면 길이를 자막 조각 단어 수 비율로 나눈다
    lines = []
    for si, secs in enumerate(scene_secs):
        fs = [f for f in frames if f["scene"] == si]
        total = sum(f["words"] for f in fs)
        for f in fs:
            p = Path(f["png"]).resolve().as_posix()
            lines.append(f"file '{p}'\nduration {secs * f['words'] / total:.3f}")
    lines.append(f"file '{Path(frames[-1]['png']).resolve().as_posix()}'")  # concat 형식상 마지막 파일을 한 번 더
    (work / "frames.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")

    # 4) 합치기
    out = vids / f"{slug}.mp4"
    cmd = [ffmpeg_exe(), "-y", "-hide_banner", "-loglevel", "error",
           "-f", "concat", "-safe", "0", "-i", str(work / "frames.txt"),
           "-i", str(work / "narration.wav"),
           "-vf", "fps=30,scale=1080:1920,format=yuv420p",
           "-c:v", "libx264", "-preset", "medium", "-crf", "20",
           "-c:a", "aac", "-b:a", "160k", "-ar", "48000",
           "-shortest", "-movflags", "+faststart", str(out)]
    subprocess.run(cmd, check=True)

    meta = {
        "slug": slug,
        "script": script_path.relative_to(ROOT).as_posix() if script_path.resolve().is_relative_to(ROOT) else str(script_path),
        "video": out.relative_to(ROOT).as_posix(),
        "title": (script["title"].strip() + " #Shorts")[:100],
        "description": description(script)[:4900],
        "tags": script.get("tags", [])[:15],
        "category_id": str(CFG.get("category_id", "28")),
        "privacy": CFG.get("privacy", "private"),
        "synthetic_media": bool(script.get("synthetic_media", False)),
        "language": CFG.get("language", "en"),
        "seconds": round(sum(scene_secs), 1),
        "tts": tts_mode,
    }
    (vids / f"{slug}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"✓ {meta['video']} ({meta['seconds']}초, 프레임 {len(frames)}장, 음성 {tts_mode})")
    return meta


if __name__ == "__main__":
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        sys.exit(2)
    mode = args[args.index("--tts") + 1] if "--tts" in args else "kokoro"
    build(args[0], mode)
