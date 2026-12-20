import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from velog_gate import check_post  # noqa: E402

GOOD_META = """---
title: "MCP 서버 직접 만들기 (2026)"
description: "MCP 서버를 Python으로 만드는 방법을 정리했습니다."
tags: [MCP, Claude, Python]
slug: mcp-server-python
sources:
  - https://a.example/1
  - https://a.example/2
  - https://a.example/3
---
"""
GOOD_BODY = "> **TL;DR** 답입니다.\n\n## 1. 설치\n" + ("본문 내용입니다. " * 400) + \
    "\n## 자주 묻는 질문(FAQ)\n질문\n\n## 참고 자료\n- 링크\n"


def test_good_post_passes():
    assert check_post(GOOD_META + GOOD_BODY) == []


def test_bad_post_lists_every_problem():
    bad = "---\ntitle: \"" + "가" * 61 + "\"\ntags: [A]\nslug: Bad_Slug\n---\n# 제목\n짧음 [확인 필요]\n"
    text = "\n".join(check_post(bad))
    for s in ["60자", "description 없음", "tags는 3~5개", "slug", "sources 3개", "'# ' 제목", "TL;DR",
              "FAQ", "참고 자료", "본문이 짧음", "[확인 필요]"]:
        assert s in text, s
