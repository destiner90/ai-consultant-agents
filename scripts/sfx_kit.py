#!/usr/bin/env python3
"""쇼츠 효과음 세트를 ffmpeg로 직접 합성한다 (외부 음원 없음 → 저작권·Content ID 걱정 없음).

  python scripts/sfx_kit.py            # outputs/shorts/sfx/*.wav 생성 (이미 있으면 건너뜀)
  python scripts/sfx_kit.py --force    # 다시 생성

효과음: boom(큰 폭발), impact(작은 타격), riser(긴장감 상승), whoosh(휙), beep / beep_go(카운트다운),
        stinger(결과 공개), slowmo(다시보기 시작 '부웅'), pop(마무리)
"""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SFX_DIR = ROOT / "outputs/shorts/sfx"

# 이름: (길이 초, aevalsrc 식, 뒤에 붙일 필터)
SOUNDS = {
    "boom": (2.5, "0.9*sin(2*PI*(55-35*t)*t)*exp(-2.2*t)+0.6*(random(0)*2-1)*exp(-5*t)",
             "lowpass=f=900,highpass=f=25,acompressor=threshold=0.3:ratio=4,volume=1.4"),
    "impact": (0.9, "0.8*sin(2*PI*(120-80*t)*t)*exp(-7*t)+0.5*(random(0)*2-1)*exp(-14*t)",
               "lowpass=f=2500,volume=1.2"),
    "riser": (2.2, "(0.25*sin(2*PI*(180+500*t*t)*t)+0.35*(random(0)*2-1))*(t/2.2)^2",
              "highpass=f=300,lowpass=f=6000,volume=1.1"),
    "whoosh": (0.8, "(random(0)*2-1)*sin(PI*t/0.8)^2", "bandpass=f=1200:width_type=o:w=2,volume=1.6"),
    "beep": (0.18, "0.5*sin(2*PI*880*t)*(1-t/0.18)", "volume=1"),
    "beep_go": (0.4, "0.5*sin(2*PI*1320*t)*(1-t/0.4)", "volume=1"),
    "stinger": (1.4, "0.35*(sin(2*PI*523*t)+sin(2*PI*659*t)+sin(2*PI*784*t))*exp(-2.5*t)",
                "aecho=0.6:0.4:60:0.3,volume=1"),
    "slowmo": (1.6, "0.7*sin(2*PI*(90-50*t)*t)*exp(-1.2*t)+0.2*(random(0)*2-1)*exp(-3*t)",
               "lowpass=f=500,volume=1.3"),
    "pop": (0.25, "0.6*sin(2*PI*(600-400*t)*t)*exp(-18*t)", "volume=1"),
}


def ffmpeg_bin():
    sys.path.insert(0, str(ROOT / "scripts"))
    from shorts_build import ffmpeg_exe
    return ffmpeg_exe()


def ensure_kit(force=False):
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    ff = None
    for name, (dur, expr, post) in SOUNDS.items():
        out = SFX_DIR / f"{name}.wav"
        if out.exists() and not force:
            continue
        ff = ff or ffmpeg_bin()
        subprocess.run([ff, "-y", "-hide_banner", "-loglevel", "error", "-f", "lavfi",
                        "-i", f"aevalsrc='{expr}':s=48000:d={dur}",
                        "-af", f"{post},aformat=channel_layouts=stereo,alimiter=limit=0.95", str(out)], check=True)
    return {n: SFX_DIR / f"{n}.wav" for n in SOUNDS}


if __name__ == "__main__":
    kit = ensure_kit(force="--force" in sys.argv)
    for n, p in kit.items():
        print(f"{n:8s} {p}")
