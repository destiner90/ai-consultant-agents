import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from graph_tool import check, edges, load_notes, parse_frontmatter, stats, to_graph_json, write_html  # noqa: E402


def note(dirp, sub, name, body, **meta):
    p = dirp / "graph" / sub / f"{name}.md"
    p.parent.mkdir(parents=True, exist_ok=True)
    fm = ["---"]
    for k, v in meta.items():
        if isinstance(v, list):
            fm.append(f"{k}:")
            fm += [f"  - {x}" for x in v]
        else:
            fm.append(f"{k}: {v}")
    fm.append("---")
    p.write_text("\n".join(fm) + "\n" + body, encoding="utf-8")
    return p


def build(tmp):
    (tmp / "src.md").write_text("x")
    note(tmp, "기술", "RAG", "# RAG\n## 관계\n- 사용처: [[제조 PoC]]\n- 별칭 링크: [[하이브리드 검색|하이브리드]]",
         type="기술", aliases="[검색 증강 생성]", sources=["src.md"])
    note(tmp, "기술", "하이브리드 검색", "# 하이브리드 검색\n- [[검색 증강 생성]]", type="기술", sources=["src.md"])
    note(tmp, "프로젝트", "제조 PoC", "# 제조 PoC\n- [[RAG]]", type="프로젝트", sources=["src.md"])
    note(tmp, "", "_index", "# 목차\n[[RAG]] [[하이브리드 검색]] [[제조 PoC]]")
    return load_notes(tmp / "graph")


def test_frontmatter_lists_and_inline():
    meta, body = parse_frontmatter("---\ntype: 기술  # 주석\naliases: [a, 'b']\nsources:\n  - x.md\n---\n본문")
    assert meta == {"type": "기술", "aliases": ["a", "b"], "sources": ["x.md"]}
    assert body.strip() == "본문"


def test_edges_resolve_aliases_and_skip_index(tmp_path):
    notes = build(tmp_path)
    assert edges(notes) == [("RAG", "제조 PoC"), ("RAG", "하이브리드 검색")]


def test_clean_graph_has_no_issues(tmp_path):
    assert check(build(tmp_path), root=tmp_path) == []


def test_check_finds_problems(tmp_path):
    build(tmp_path)
    note(tmp_path, "규제", "AI 기본법", "# AI 기본법\n- [[없는 노트]]", type="규제", sources=["missing.md"])
    note(tmp_path, "산업", "제조", "# 제조", type="")
    issues = check(load_notes(tmp_path / "graph"), root=tmp_path)
    text = "\n".join(issues)
    for expected in ["끊어진 링크", "출처 파일 없음", "출처 없음", "type 없음", "고립 노트", "목차 누락"]:
        assert expected in text, expected


def test_stats_and_html(tmp_path):
    notes = build(tmp_path)
    s = stats(notes)
    assert s["notes"] == 3 and s["edges"] == 2 and s["top"][0] == ("RAG", 2)
    g = to_graph_json(notes, root=tmp_path)
    assert {n["id"] for n in g["nodes"]} == {"RAG", "하이브리드 검색", "제조 PoC"}
    out = write_html(notes, tmp_path / "g.html")
    html = out.read_text(encoding="utf-8")
    assert '"RAG"' in html and "__DATA__" not in html
