#!/usr/bin/env python3
"""velog 글 발행 전 품질 검사 (velog-post 스킬 5절 기준).

  python3 scripts/velog_gate.py outputs/velog/posts/2026-12-20_slug.md
통과하면 종료코드 0, 실패하면 1과 실패 항목을 출력한다.
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from graph_tool import parse_frontmatter  # noqa: E402

MIN_BODY_CHARS = 2500
BANNED = ["[확인 필요]", "TODO", "\\TODO", "[합의 필요]"]


def check_post(text):
    meta, body = parse_frontmatter(text)
    fails = []
    title = meta.get("title") if isinstance(meta.get("title"), str) else ""
    desc = meta.get("description") if isinstance(meta.get("description"), str) else ""
    tags = meta.get("tags") if isinstance(meta.get("tags"), list) else []
    sources = meta.get("sources") if isinstance(meta.get("sources"), list) else []
    slug = meta.get("slug") if isinstance(meta.get("slug"), str) else ""

    if not title:
        fails.append("앞머리 title 없음")
    elif len(title) > 60:
        fails.append(f"title이 60자를 넘음 ({len(title)}자)")
    if not desc:
        fails.append("앞머리 description 없음")
    elif len(desc) > 150:
        fails.append(f"description이 150자를 넘음 ({len(desc)}자)")
    if not 3 <= len(tags) <= 5:
        fails.append(f"tags는 3~5개 (현재 {len(tags)}개)")
    if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", slug or ""):
        fails.append("slug는 영문 소문자·숫자·하이픈만")
    if len(sources) < 3:
        fails.append(f"sources 3개 이상 필요 (현재 {len(sources)}개)")
    if re.search(r"(?m)^# ", body):
        fails.append("본문에 '# ' 제목 줄이 있음 (title로 대신)")
    if not re.search(r"TL;DR", body):
        fails.append("TL;DR 없음")
    if not re.search(r"(?m)^##\s.*(FAQ|자주 묻는 질문)", body):
        fails.append("FAQ(자주 묻는 질문) 절 없음")
    if not re.search(r"(?m)^##\s.*(참고|출처|References)", body):
        fails.append("참고 자료 절 없음")
    n = len(re.sub(r"\s+", "", body))
    if n < MIN_BODY_CHARS:
        fails.append(f"본문이 짧음 ({n}자 < {MIN_BODY_CHARS}자, 공백 제외)")
    for b in BANNED:
        if b in body or b in title:
            fails.append(f"남은 표시 있음: {b}")
    return fails


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 1
    fails = check_post(Path(argv[1]).read_text(encoding="utf-8"))
    if fails:
        print("발행 불가:")
        for f in fails:
            print(f"- {f}")
        return 1
    print("통과: 발행 가능")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
