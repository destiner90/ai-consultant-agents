import datetime as dt
import http.server
import json
import sys
import threading
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import shorts_gate  # noqa: E402
import shorts_plan  # noqa: E402

SAY = "This sentence has exactly ten words in it for testing."  # 10 words


def good_script(**over):
    d = {
        "slug": "demo-post",
        "title": "Demo: one surprising number",
        "description": "A short plain English description.",
        "tags": ["MCP", "AI agents"],
        "synthetic_media": False,
        "scenes": [{"say": "Four servers, seventeen thousand extra tokens per request.", "headline": "Hook"}]
        + [{"say": SAY + " " + SAY, "headline": f"Scene {i}"} for i in range(5)],
        "sources": ["https://example.com/a"],
    }
    d.update(over)
    return d


def test_good_script_passes():
    assert shorts_gate.check_script(good_script()) == []


def test_word_and_scene_limits():
    d = good_script(scenes=good_script()["scenes"][:3])
    fails = shorts_gate.check_script(d)
    assert any("장면" in f for f in fails)
    assert any("내레이션" in f for f in fails)


def test_hook_rules_and_korean():
    d = good_script()
    d["scenes"][0]["say"] = "Hello everyone and welcome back to the channel today we talk tokens"
    d["title"] = "한글 제목"
    fails = shorts_gate.check_script(d)
    assert any("인사" in f for f in fails)
    assert any("한글" in f for f in fails)


def test_rows_and_duplicate_hook():
    d = good_script()
    d["scenes"][2]["rows"] = [["only one", "row"]]
    other = good_script(slug="other-post")
    fails = shorts_gate.check_script(d, others=[other])
    assert any("rows" in f for f in fails)
    assert any("훅 첫 4단어" in f for f in fails)


def test_missing_figure_and_banned():
    d = good_script(description="TODO later")
    d["scenes"][1]["figure"] = "nope/missing.png"
    fails = shorts_gate.check_script(d)
    assert any("figure" in f for f in fails)
    assert any("TODO" in f for f in fails)


CFG = {"monthly_usd": 5, "max_per_week": 3, "min_days_between": 2, "est_writer_usd": 0.4}
POSTS = [("2026-12-25", "new-post", ROOT / "outputs/velog/posts/x.md")]


def test_plan_writes_when_room():
    r = shorts_plan.plan(dt.date(2026, 12, 28), [], {"old": dt.date(2026, 12, 20)}, [(a, b, ROOT / "p.md") for a, b, _ in POSTS], CFG)
    assert r["DECISION"] == "write" and r["SLUG"] == "new-post"


def test_plan_respects_gap_week_and_budget():
    today = dt.date(2026, 12, 31)  # Thursday
    assert shorts_plan.plan(today, [], {"a": today}, POSTS, CFG)["DECISION"] == "skip"
    week = {"a": dt.date(2026, 12, 28), "b": dt.date(2026, 12, 29), "c": dt.date(2026, 12, 29)}
    assert "주 한도" in shorts_plan.plan(today, [], week, POSTS, CFG)["REASON"]
    costs = [{"ts": "2026-12-02T09:00", "total_cost_usd": 4.9}]
    assert "예산" in shorts_plan.plan(today, costs, {}, POSTS, CFG)["REASON"]
    assert "새 velog" in shorts_plan.plan(today, [], {}, [], CFG)["REASON"]


def test_upload_is_private_and_resumable(tmp_path, monkeypatch):
    seen = {}

    class H(http.server.BaseHTTPRequestHandler):
        def do_POST(self):
            body = self.rfile.read(int(self.headers.get("content-length", 0)))
            if self.path.startswith("/token"):
                seen["refresh"] = body.decode()
                out = b'{"access_token": "AT"}'
                self.send_response(200); self.end_headers(); self.wfile.write(out); return
            seen["meta"] = json.loads(body)
            seen["auth"] = self.headers["Authorization"]
            self.send_response(200)
            self.send_header("Location", f"http://127.0.0.1:{self.server.server_port}/put")
            self.end_headers()

        def do_PUT(self):
            seen["bytes"] = len(self.rfile.read(int(self.headers.get("content-length", 0))))
            self.send_response(200); self.end_headers()
            self.wfile.write(b'{"id": "vid123", "status": {"privacyStatus": "private"}}')

        def log_message(self, *a):
            pass

    srv = http.server.HTTPServer(("127.0.0.1", 0), H)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    base = f"http://127.0.0.1:{srv.server_port}"

    import youtube_upload as yu
    home = tmp_path / "home"
    home.mkdir()
    (home / "youtube-client.json").write_text(json.dumps({"installed": {"client_id": "cid", "client_secret": "cs", "token_uri": base + "/token"}}))
    (home / "youtube-token.json").write_text(json.dumps({"refresh_token": "RT"}))
    monkeypatch.setattr(yu, "CLIENT", home / "youtube-client.json")
    monkeypatch.setattr(yu, "TOKEN", home / "youtube-token.json")
    monkeypatch.setattr(yu, "UPLOAD_URL", base + "/upload")
    monkeypatch.setattr(yu, "LOG", tmp_path / "uploads.jsonl")
    monkeypatch.setattr(yu, "ROOT", tmp_path)
    vids = tmp_path / "outputs/shorts/videos"
    vids.mkdir(parents=True)
    (vids / "demo.mp4").write_bytes(b"x" * 1234)
    (vids / "demo.json").write_text(json.dumps({"title": "T #Shorts", "description": "D", "tags": ["a"], "privacy": "public", "synthetic_media": False}))

    assert yu.upload("demo") == "vid123"
    srv.shutdown()
    assert "refresh_token=RT" in seen["refresh"]
    assert seen["auth"] == "Bearer AT"
    assert seen["meta"]["status"]["privacyStatus"] == "private"  # public 요청도 비공개로 내린다
    assert seen["meta"]["status"]["containsSyntheticMedia"] is False
    assert seen["bytes"] == 1234
    assert "vid123" in (tmp_path / "uploads.jsonl").read_text()


import roblox_shoot  # noqa: E402


def test_roblox_variants_differ_and_count():
    a, b = roblox_shoot.make_variant(1, "tower_blast"), roblox_shoot.make_variant(2, "tower_blast")
    assert a != b
    assert a["count"] == roblox_shoot.count_bricks(a) > 0
    assert str(a["count"]) in a["title"]


def test_roblox_render_sources_replaces_tables(tmp_path):
    v = roblox_shoot.make_variant(7, "tower_blast")
    s, c = roblox_shoot.render_sources(v, tmp_path)
    src, cli = s.read_text(), c.read_text()
    assert "--@PARAMS" not in src and f"seed = 7" in src and v["title"] in src
    assert "--@CAMERA" not in cli and f"fov = {v['camera']['fov']}" in cli


def test_roblox_cut_points():
    assert roblox_shoot.cut_points([(2.0, 3.5), (14.5, 15.5)]) == (3.5, 14.5)
    assert roblox_shoot.cut_points([(0.0, 1.0), (1.5, 1.9), (12.0, 13.0)]) == (1.9, 12.0)  # 붙어 있는 검은 구간은 하나로
    # 앞쪽 Studio 로딩 화면(0~10초)은 건너뛰고, 장면 길이(30초)에 맞는 구간을 고른다
    segs = [(0.0, 11.6), (100.0, 102.0), (132.5, 140.0)]
    assert roblox_shoot.cut_points(segs, 140.0, expected=30.5) == (102.0, 132.5)
    assert roblox_shoot.cut_points(segs, 140.0) == (102.0, 132.5)
    import pytest
    with pytest.raises(RuntimeError):
        roblox_shoot.cut_points([])


def test_roblox_dark_box_finds_viewport():
    w, h = 40, 20
    g = bytearray([60] * (w * h))  # Studio 화면(회색)
    for y in range(4, 16):
        for x in range(10, 34):
            g[y * w + x] = 0  # 게임 화면(검은 시작 화면)
    assert roblox_shoot.dark_box(bytes(g), w, h) == (10, 4, 24, 12)
    assert roblox_shoot.dark_box(bytes([60] * (w * h)), w, h) is None


def test_roblox_bob_variant_and_sources(tmp_path):
    v = roblox_shoot.make_variant(5, "bob_tower", 3)
    assert v["scene"] == "bob_tower" and v["episode"] == 3 and "Bob" in v["title"]
    s, c = roblox_shoot.render_sources(v, tmp_path)
    src = s.read_text()
    assert "episode = 3" in src and f"bobDistance = {v['bobDistance']}" in src and "--@PARAMS" not in src
    old = roblox_shoot.make_variant(5, "tower_blast")
    assert "episode" not in old and "Bob" not in old["title"]


def test_landmark_variant_timeline_and_sources(tmp_path):
    v = roblox_shoot.make_landmark_variant(3, 2, recent=list(roblox_shoot.LANDMARKS)[:5])
    assert v["landmark"] == list(roblox_shoot.LANDMARKS)[5]  # 최근에 쓴 건축물은 피한다
    assert v["episode"] == 2 and v["title"][0].isupper()
    tl = roblox_shoot.landmark_timeline(v)
    total = tl["end"] + (tl["replay"][1] - tl["replay"][0]) * 2  # 다시보기는 0.5배속(2배 길이)
    assert 30 <= total <= 40
    s, c = roblox_shoot.render_sources(v, tmp_path)
    src = s.read_text()
    assert "waveSeconds = { 4, 4, 6 }" in src and f'landmark = "{v["landmark"]}"' in src and "--@PARAMS" not in src
    assert "--@CAMERA" not in c.read_text()
