#!/usr/bin/env python3
"""쇼츠 제작 도구 준비 (한 번만). 모두 무료·오픈소스.

  python scripts/shorts_setup.py

- pip: kokoro-onnx(음성 합성, MIT), imageio-ffmpeg(ffmpeg 실행 파일 포함), obsws-python(OBS 녹화 제어, Roblox 쇼츠용)
- Kokoro 모델 파일(약 120MB)을 ~/.ai-consultant-agents/kokoro/ 에 받는다 (GitHub 릴리스)
- 짧은 문장을 합성해 동작을 확인한다
"""
import os
import subprocess
import sys
import urllib.request
from pathlib import Path

DIR = Path(os.environ.get("KOKORO_DIR", Path.home() / ".ai-consultant-agents" / "kokoro"))
BASE = "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/"
FILES = ["kokoro-v1.0.int8.onnx", "voices-v1.0.bin"]


def main():
    print("1) 파이썬 패키지 설치")
    subprocess.run([sys.executable, "-m", "pip", "install", "-q", "kokoro-onnx", "imageio-ffmpeg", "obsws-python"], check=True)
    print(f"2) 모델 파일 → {DIR}")
    DIR.mkdir(parents=True, exist_ok=True)
    for f in FILES:
        p = DIR / f
        if p.is_file() and p.stat().st_size > 1_000_000:
            print(f"   있음: {f}")
            continue
        print(f"   받는 중: {f}")
        urllib.request.urlretrieve(BASE + f, p)
    print("3) 시험 합성")
    from kokoro_onnx import Kokoro
    k = Kokoro(str(DIR / FILES[0]), str(DIR / FILES[1]))
    s, sr = k.create("Setup complete.", voice="af_heart", speed=1.0, lang="en-us")
    print(f"✓ 준비 완료 ({len(s) / sr:.1f}초 음성 합성됨)")


if __name__ == "__main__":
    main()
