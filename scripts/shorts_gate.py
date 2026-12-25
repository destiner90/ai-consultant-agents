#!/usr/bin/env python3
"""YouTube Shorts 대본(JSON)과 완성 영상의 품질 게이트.

  python scripts/shorts_gate.py outputs/shorts/scripts/2026-12-25_x.json [--video outputs/shorts/videos/x.mp4]

통과하면 "통과" 를 출력하고 0으로 끝난다. 실패하면 이유를 줄마다 적고 1로 끝난다.
규칙 근거: .claude/skills/youtube-shorts/SKILL.md
"""
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MIN_SCENES, MAX_SCENES = 4, 7
MIN_WORDS, MAX_WORDS = 90, 160
HOOK_MAX_WORDS = 15
HEADLINE_MAX_WORDS = 7
MAX_FIGURES = 2
MAX_SECONDS = 60.0
BANNED = ["TODO", "[확인 필요]", "lorem", "ipsum", "[합의 필요]"]
WORD_RE = re.compile(r"[A-Za-z0-9][A-Za-z0-9'.,%+-]*")


def words(s):
    return WORD_RE.findall(s or "")


def first_words(s, n=4):
    return " ".join(w.lower().strip(".,!?") for w in words(s)[:n])


def check_script(data, base_dir=ROOT, others=()):
    """대본 dict를 검사해 실패 이유 목록을 돌려준다. others: 비교할 다른 대본 dict들."""
    fails = []
    for key in ("slug", "title", "description", "scenes", "sources"):
        if not data.get(key):
            fails.append(f"'{key}' 없음")
    if fails:
        return fails
    if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", data["slug"]):
        fails.append("slug 형식 오류 (영문 소문자-하이픈)")
    title = data["title"]
    if len(title) > 90:  # '#Shorts'를 붙여도 100자 이하
        fails.append(f"title이 너무 김 ({len(title)}자 > 90)")
    if re.search(r"[가-힣]", title + data["description"]):
        fails.append("title/description에 한글이 있음 (영어 채널)")
    if not isinstance(data.get("synthetic_media"), bool):
        fails.append("synthetic_media(true/false) 필요")
    tags = data.get("tags") or []
    if not (2 <= len(tags) <= 10):
        fails.append("tags 2~10개 필요")
    srcs = data["sources"]
    if not all(isinstance(u, str) and u.startswith("http") for u in srcs) or not (1 <= len(srcs) <= 5):
        fails.append("sources는 http URL 1~5개")

    scenes = data["scenes"]
    if not (MIN_SCENES <= len(scenes) <= MAX_SCENES):
        fails.append(f"장면 {MIN_SCENES}~{MAX_SCENES}개 필요 (현재 {len(scenes)})")
    total = 0
    figures = 0
    for i, sc in enumerate(scenes, 1):
        say = sc.get("say", "")
        n = len(words(say))
        total += n
        if not say.strip():
            fails.append(f"장면 {i}: say 없음")
        if re.search(r"[가-힣]", say + sc.get("headline", "") + sc.get("body", "")):
            fails.append(f"장면 {i}: 한글이 있음")
        if len(words(sc.get("headline", ""))) > HEADLINE_MAX_WORDS:
            fails.append(f"장면 {i}: headline {HEADLINE_MAX_WORDS}단어 초과")
        if sc.get("headline") and sc.get("headline").strip().lower() == say.strip().lower():
            fails.append(f"장면 {i}: headline이 say와 똑같음")
        if "rows" in sc:
            rows = sc["rows"]
            if not (isinstance(rows, list) and 2 <= len(rows) <= 4 and all(isinstance(r, list) and len(r) == 2 for r in rows)):
                fails.append(f"장면 {i}: rows는 [이름, 값] 쌍 2~4개")
            elif any(len(str(k)) > 12 or len(str(v)) > 24 for k, v in rows):
                fails.append(f"장면 {i}: rows 글자가 너무 김 (이름 12자, 값 24자 이하)")
        if sc.get("figure"):
            figures += 1
            if not (Path(base_dir) / sc["figure"]).is_file():
                fails.append(f"장면 {i}: figure 파일 없음 ({sc['figure']})")
    if scenes:
        if len(words(scenes[0].get("say", ""))) > HOOK_MAX_WORDS:
            fails.append(f"첫 장면(훅) say가 {HOOK_MAX_WORDS}단어 초과")
        if re.match(r"\s*(hi|hello|hey|welcome)\b", scenes[0].get("say", ""), re.I):
            fails.append("훅이 인사로 시작함")
        last = scenes[-1].get("say", "")
        if re.search(r"subscribe", last, re.I) and len(words(last)) < 8:
            fails.append("마지막 장면이 구독 요청뿐임")
    if not (MIN_WORDS <= total <= MAX_WORDS):
        fails.append(f"내레이션 {MIN_WORDS}~{MAX_WORDS}단어 필요 (현재 {total})")
    if figures > MAX_FIGURES:
        fails.append(f"figure는 {MAX_FIGURES}장면 이하")

    text = json.dumps(data, ensure_ascii=False)
    for b in BANNED:
        if b.lower() in text.lower():
            fails.append(f"금지 표현: {b}")
    if scenes:
        hook = first_words(scenes[0].get("say", ""))
        for o in others:
            if o.get("slug") == data["slug"]:
                continue
            osc = o.get("scenes") or [{}]
            if hook and first_words(osc[0].get("say", "")) == hook:
                fails.append(f"훅 첫 4단어가 다른 대본({o.get('slug')})과 같음: '{hook}'")
    return fails


def probe_video(path):
    """ffmpeg -i 출력에서 길이, 해상도, 오디오 유무를 읽는다 (ffprobe가 없어도 된다)."""
    from shorts_build import ffmpeg_exe  # 같은 폴더
    p = subprocess.run([ffmpeg_exe(), "-hide_banner", "-i", str(path)], capture_output=True, text=True, encoding="utf-8", errors="replace")
    err = p.stderr
    m = re.search(r"Duration: (\d+):(\d+):([\d.]+)", err)
    dur = int(m.group(1)) * 3600 + int(m.group(2)) * 60 + float(m.group(3)) if m else None
    v = re.search(r"Video: .*?(\d{3,5})x(\d{3,5})", err)
    size = (int(v.group(1)), int(v.group(2))) if v else None
    return {"duration": dur, "size": size, "audio": "Audio:" in err}


def check_video(path):
    fails = []
    if not Path(path).is_file():
        return [f"영상 파일 없음: {path}"]
    info = probe_video(path)
    if info["duration"] is None or info["duration"] > MAX_SECONDS:
        fails.append(f"영상 길이 {info['duration']}초 (≤{MAX_SECONDS:.0f}초 필요)")
    if info["size"] != (1080, 1920):
        fails.append(f"해상도 {info['size']} (1080x1920 필요)")
    if not info["audio"]:
        fails.append("오디오 트랙 없음")
    return fails


def load_others(script_path):
    d = Path(script_path).resolve().parent
    out = []
    for p in sorted(d.glob("*.json"))[-6:]:
        if p.resolve() == Path(script_path).resolve():
            continue
        try:
            out.append(json.loads(p.read_text(encoding="utf-8")))
        except (OSError, json.JSONDecodeError):
            pass
    return out


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    path = argv[0]
    try:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as e:
        print(f"실패:\n- JSON을 읽지 못함: {e}")
        return 1
    fails = check_script(data, ROOT, load_others(path))
    if "--video" in argv:
        fails += check_video(argv[argv.index("--video") + 1])
    if fails:
        print("실패:")
        for f in fails:
            print(f"- {f}")
        return 1
    n = sum(len(words(s.get("say", ""))) for s in data["scenes"])
    print(f"통과: 장면 {len(data['scenes'])}개, 내레이션 {n}단어 (약 {n / 2.7:.0f}초)")
    return 0


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    sys.exit(main(sys.argv[1:]))
