#!/usr/bin/env python3
"""Google Flow에서 받은 영상을 쇼츠 완성본으로 편집한다.

하는 일:
  - 가로 영상이면 가운데를 잘라 세로 9:16 (1080x1920)으로 만든다.
  - 편집 계획 파일(.edit.json)에 적힌 자막을 컷 시점에 맞춰 넣는다.
  - 효과음을 넣는다 (outputs/shorts/sfx, 직접 합성한 효과음이라 저작권 문제 없음).
  - 음량을 쇼츠 기준(-14 LUFS)으로 맞춘다.

  python scripts/flow_edit.py <받은 영상.mp4> <편집 계획.edit.json> [결과.mp4]

편집 계획 예시 (시간은 '몇 번째 컷의 몇 초'로 적는다. 컷 길이는 영상 길이 ÷ 컷 수로 계산):
  {"cuts": 5,
   "captions": [{"cut": 1, "from": 0, "to": 2.5, "text": "PICK YOUR MARBLE!", "y": 0.12, "size": 70}],
   "sfx": [{"cut": 1, "at": 6.5, "name": "beep_go", "gain": 0.9}]}
"""
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from shorts_build import ffmpeg_exe  # noqa: E402

FONTS = ("C:/Windows/Fonts/arialbd.ttf", "C:/Windows/Fonts/segoeuib.ttf",
         "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf")
COLORS = {"red": "0xFF4040", "blue": "0x3FA0FF", "yellow": "0xFFD23F", "green": "0x37D67A", "white": "white"}


def probe(ff, path):
    """(길이 초, 가로, 세로, 소리 있음)"""
    import re
    err = subprocess.run([ff, "-hide_banner", "-i", str(path)], capture_output=True, text=True,
                         encoding="utf-8", errors="replace").stderr
    d = re.search(r"Duration: (\d+):(\d+):([\d.]+)", err)
    v = re.search(r"Video:.*?(\d{2,5})x(\d{2,5})", err)
    if not d or not v:
        sys.exit(f"영상 정보를 읽지 못했습니다: {path}")
    dur = int(d.group(1)) * 3600 + int(d.group(2)) * 60 + float(d.group(3))
    return dur, int(v.group(1)), int(v.group(2)), "Audio:" in err


def build(src, plan, out):
    ff = ffmpeg_exe()
    src, out = Path(src).resolve(), Path(out).resolve()
    plan = json.loads(Path(plan).read_text(encoding="utf-8"))
    dur, w, h, has_audio = probe(ff, src)
    cut = dur / max(1, int(plan.get("cuts", 1)))
    at = lambda c, s: max(0.0, min(dur, (int(c) - 1) * cut + float(s)))  # noqa: E731

    work = Path(tempfile.mkdtemp(prefix="flow_edit_"))
    font = next((f for f in FONTS if Path(f).exists()), None)
    if font:
        shutil.copy(font, work / "font.ttf")  # 상대 경로로 써서 Windows 경로 이스케이프 문제를 피한다

    vf = []
    if w / h > 9 / 16 + 0.01:
        vf.append("crop=ih*9/16:ih")
    elif w / h < 9 / 16 - 0.01:
        vf.append("crop=iw:iw*16/9")
    vf.append("scale=1080:1920,setsar=1")
    for i, c in enumerate(plan.get("captions", []) if font else []):
        (work / f"c{i}.txt").write_text(c["text"], encoding="utf-8")
        a, b = at(c["cut"], c.get("from", 0)), at(c["cut"], c.get("to", cut))
        y = float(c.get("y", 0.12))
        vf.append(
            f"drawtext=fontfile=font.ttf:textfile=c{i}.txt:fontsize={int(c.get('size', 64))}"
            f":fontcolor={COLORS.get(c.get('color', 'white'), 'white')}:borderw=6:bordercolor=black"
            f":x=(w-text_w)/2:y=h*{y:.3f}-text_h/2:enable='between(t,{a:.2f},{b:.2f})'")
    if not font:
        print("! 굵은 글꼴을 찾지 못해 자막 없이 편집합니다.")

    inputs = ["-i", str(src)]
    chains = [f"[0:v]{','.join(vf)}[v]"]
    base = "[0:a]aresample=48000,aformat=channel_layouts=stereo[a0]" if has_audio else \
        f"anullsrc=r=48000:cl=stereo,atrim=0:{dur:.2f}[a0]"
    chains.append(base)
    labels = ["[a0]"]
    sfx = plan.get("sfx", [])
    if sfx:
        from sfx_kit import ensure_kit
        kit = ensure_kit()
        for i, s in enumerate(sfx):
            inputs += ["-i", str(kit[s["name"]])]
            ms = int(at(s["cut"], s.get("at", 0)) * 1000)
            chains.append(f"[{i + 1}:a]aresample=48000,aformat=channel_layouts=stereo,volume={s.get('gain', 0.8)},"
                          f"adelay={ms}|{ms}[s{i}]")
            labels.append(f"[s{i}]")
    chains.append(f"{''.join(labels)}amix=inputs={len(labels)}:duration=first:normalize=0,"
                  f"loudnorm=I=-14:TP=-1.5:LRA=11,aresample=48000[a]")
    out.parent.mkdir(parents=True, exist_ok=True)
    cmd = [ff, "-y", "-hide_banner", "-loglevel", "error", *inputs, "-filter_complex", ";".join(chains),
           "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-preset", "medium", "-crf", "19", "-r", "30",
           "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", str(out)]
    subprocess.run(cmd, check=True, cwd=work)
    shutil.rmtree(work, ignore_errors=True)
    print(f"✓ {out} ({dur:.1f}초, 컷당 {cut:.1f}초, 원본 {w}x{h} → 1080x1920)")
    return out


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    src, plan = sys.argv[1], sys.argv[2]
    out = sys.argv[3] if len(sys.argv) > 3 else str(ROOT / "outputs/shorts/videos" / (Path(src).stem + "-final.mp4"))
    build(src, plan, out)
