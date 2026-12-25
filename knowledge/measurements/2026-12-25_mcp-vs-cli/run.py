#!/usr/bin/env python3
"""MCP 서버 개수에 따른 Claude Code 컨텍스트(입력 토큰) 비용과, 같은 일을 CLI vs MCP로 할 때의 토큰을 잰다.

  python3 knowledge/measurements/2026-12-25_mcp-vs-cli/run.py <MCP 서버 node_modules 경로>

- claude -p (헤드리스) --output-format json 결과의 usage를 그대로 기록한다 (raw.jsonl).
- --strict-mcp-config로 지정한 서버만 붙인다. 각 조건을 연달아 2번 돌려 두 번째에 캐시 읽기가 생기는지 본다.
- ENABLE_TOOL_SEARCH 환경변수를 true/false로 바꿔 MCP 도구 지연 로드(tool search)의 영향도 본다.
"""
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
NM = Path(sys.argv[1]).resolve()
MODEL = "sonnet"
SERVERS = {
    "fs": ["mcp-server-filesystem/dist/index.js", str(HERE)],
    "memory": ["mcp-server-memory/dist/index.js"],
    "everything": ["mcp-server-everything/dist/index.js"],
    "thinking": ["mcp-server-sequential-thinking/dist/index.js"],
}
PKG = {"fs": "server-filesystem", "memory": "server-memory", "everything": "server-everything", "thinking": "server-sequential-thinking"}


def cfg(names):
    servers = {}
    for n in names:
        entry, *args = SERVERS[n]
        script = NM / "@modelcontextprotocol" / PKG[n] / "dist" / entry.split("/dist/")[1]
        servers[n] = {"command": "node", "args": [str(script), *args]}
    f = tempfile.NamedTemporaryFile("w", suffix=".json", delete=False)
    json.dump({"mcpServers": servers}, f)
    f.close()
    return f.name


def run(label, names, prompt, allowed, disallowed=None, tool_search=None):
    env = dict(os.environ)
    env.pop("ENABLE_TOOL_SEARCH", None)
    if tool_search is not None:
        env["ENABLE_TOOL_SEARCH"] = tool_search
    cmd = ["claude", "-p", prompt, "--model", MODEL, "--output-format", "json", "--max-budget-usd", "0.5",
           "--strict-mcp-config", "--mcp-config", cfg(names), "--permission-mode", "acceptEdits",
           "--allowedTools", allowed]
    if disallowed:
        cmd += ["--disallowedTools", disallowed]
    t = time.time()
    out = subprocess.run(cmd, capture_output=True, text=True, cwd=HERE, env=env, timeout=300)
    try:
        r = json.loads(out.stdout)
    except json.JSONDecodeError:
        r = {"error": out.stdout[-500:] + out.stderr[-500:]}
    row = {
        "label": label, "servers": names, "tool_search": tool_search, "model": MODEL,
        "seconds": round(time.time() - t, 1),
        "result": (r.get("result") or "")[:200], "num_turns": r.get("num_turns"),
        "total_cost_usd": r.get("total_cost_usd"), "usage": r.get("usage"), "modelUsage": r.get("modelUsage"),
        "error": r.get("error"),
    }
    with open(HERE / "raw.jsonl", "a", encoding="utf-8") as f:
        f.write(json.dumps(row, ensure_ascii=False) + "\n")
    u = r.get("usage") or {}
    print(f"{label:38s} in={u.get('input_tokens')} cw={u.get('cache_creation_input_tokens')} cr={u.get('cache_read_input_tokens')} out={u.get('output_tokens')} ${r.get('total_cost_usd')} turns={r.get('num_turns')} -> {row['result'][:40]!r}", flush=True)


def main():
    (HERE / "raw.jsonl").unlink(missing_ok=True)
    (HERE / "data.txt").write_text("".join(f"line {i}\n" for i in range(1, 501)))
    ok = "Reply with exactly: OK"
    sets = {"0": [], "1": ["fs"], "2": ["fs", "memory"], "4": ["fs", "memory", "everything", "thinking"]}
    # 1) 서버 개수별 고정 비용 (도구를 쓰지 않는 질문), tool search 기본값 / 끔
    for ts in (None, "false"):
        for k, names in sets.items():
            for rep in (1, 2):
                run(f"overhead servers={k} ts={ts or 'default'} #{rep}", names, ok, "Read", tool_search=ts)
    # 2) 같은 일: 파일 줄 수 세기. CLI(Bash wc) vs MCP(filesystem) vs MCP 4개
    task = f"How many lines does the file data.txt in the current directory have? Use a tool, then answer with the number only."
    for rep in (1, 2):
        run(f"task CLI wc #{rep}", [], task, "Bash(wc *)", disallowed="Read Grep Glob")
        run(f"task MCP fs #{rep}", ["fs"], task, "mcp__fs__*", disallowed="Bash Read Grep Glob")
        run(f"task MCP fs (+3 servers) #{rep}", sets["4"], task, "mcp__fs__*", disallowed="Bash Read Grep Glob")


if __name__ == "__main__":
    main()
