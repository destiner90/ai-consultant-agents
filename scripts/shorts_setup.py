#!/usr/bin/env python3
"""쇼츠 제작 도구 준비 (한 번만). 모두 무료·오픈소스.

  python scripts/shorts_setup.py

- pip: kokoro-onnx(음성 합성, MIT), imageio-ffmpeg(ffmpeg 실행 파일 포함), obsws-python(OBS 녹화 제어, Roblox 쇼츠용)
- Kokoro 모델 파일(약 120MB)을 ~/.ai-consultant-agents/kokoro/ 에 받는다 (GitHub 릴리스)
  파이썬 다운로드가 막히면 Windows 기본 curl로 다시 시도한다. 그래도 안 되면 브라우저로 받는 방법을 알려 준다.
- 짧은 문장을 합성해 동작을 확인한다
"""
import os
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path

DIR = Path(os.environ.get("KOKORO_DIR", Path.home() / ".ai-consultant-agents" / "kokoro"))
BASE = "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/"
FILES = {"kokoro-v1.0.int8.onnx": 92361271, "voices-v1.0.bin": 28214398}  # 파일 크기(바이트)로 완전히 받았는지 확인


def complete(p, size):
    return p.is_file() and p.stat().st_size == size


def download(name, size):
    dest = DIR / name
    part = DIR / (name + ".part")
    url = BASE + name
    errors = []
    # 1) 파이썬 기본 다운로드
    try:
        urllib.request.urlretrieve(url, part)
        if complete(part, size):
            part.replace(dest)
            return True
        errors.append(f"파이썬: 크기가 다름 ({part.stat().st_size} / {size})")
    except Exception as e:  # noqa: BLE001
        errors.append(f"파이썬: {type(e).__name__}: {e}")
    # 2) curl (Windows 10 이상 기본 포함). 끊긴 곳부터 이어 받는다.
    curl = shutil.which("curl") or shutil.which("curl.exe")
    if curl:
        print("   파이썬 다운로드 실패 → curl로 다시 시도")
        r = subprocess.run([curl, "-L", "--fail", "--retry", "3", "-C", "-", "-o", str(part), url])
        if r.returncode == 0 and complete(part, size):
            part.replace(dest)
            return True
        errors.append(f"curl: 종료 코드 {r.returncode}")
    print(f"\n✗ {name} 를 받지 못했습니다.")
    for e in errors:
        print(f"   - {e}")
    print("   브라우저로 직접 받아 주세요:")
    print(f"     {url}")
    print(f"   받은 파일을 이 폴더에 넣고 이 스크립트를 다시 실행하면 됩니다: {DIR}")
    return False


def main():
    print("1) 파이썬 패키지 설치")
    subprocess.run([sys.executable, "-m", "pip", "install", "-q", "kokoro-onnx", "imageio-ffmpeg", "obsws-python"], check=True)
    print(f"2) 모델 파일 → {DIR}")
    DIR.mkdir(parents=True, exist_ok=True)
    ok = True
    for name, size in FILES.items():
        if complete(DIR / name, size):
            print(f"   있음: {name}")
            continue
        print(f"   받는 중: {name} ({size / 1e6:.0f}MB)")
        ok &= download(name, size)
    if not ok:
        sys.exit(1)
    print("3) 시험 합성")
    from kokoro_onnx import Kokoro
    k = Kokoro(str(DIR / "kokoro-v1.0.int8.onnx"), str(DIR / "voices-v1.0.bin"))
    s, sr = k.create("Setup complete.", voice="af_heart", speed=1.0, lang="en-us")
    print(f"✓ 준비 완료 ({len(s) / sr:.1f}초 음성 합성됨)")


if __name__ == "__main__":
    main()
