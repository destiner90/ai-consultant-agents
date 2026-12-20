// node --test tests/velog_publish.test.mjs
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { parseVelog, post } from "../scripts/velog_publish.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const MOCK = pathToFileURL(path.join(HERE, "fixtures/mock_velog_write.html")).href;
const META = `---
title: "MCP 서버 직접 만들기 (2026)"
description: "MCP 서버를 Python으로 만드는 방법을 정리했습니다."
tags: [MCP, Claude, Python]
slug: mcp-server-python
sources:
  - https://a.example/1
  - https://a.example/2
  - https://a.example/3
---
`;
const GOOD = META + "> **TL;DR** 답입니다.\n\n## 1. 설치\n```python\nprint('hi')\n```\n" + "본문 내용입니다. ".repeat(400) +
  "\n## 자주 묻는 질문(FAQ)\n질문\n\n## 참고 자료\n- 링크\n";

function tmpFile(text) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "vp-"));
  const f = path.join(dir, "post.md");
  fs.writeFileSync(f, text);
  return { dir, f };
}

async function state(page) {
  return page.evaluate(() => ({
    title: document.getElementById("title").value,
    tags: [...document.querySelectorAll(".tag")].map((s) => s.textContent),
    body: document.getElementById("cm").CodeMirror.getValue(),
    desc: document.getElementById("desc").value,
    slug: document.getElementById("slug").value,
    drafted: !!window.drafted, published: !!window.published,
  }));
}

test("parseVelog: 앞머리와 본문을 나눈다", () => {
  const p = parseVelog(GOOD);
  assert.equal(p.title, "MCP 서버 직접 만들기 (2026)");
  assert.deepEqual(p.tags, ["MCP", "Claude", "Python"]);
  assert.equal(p.slug, "mcp-server-python");
  assert.ok(p.body.startsWith("> **TL;DR**"));
  assert.ok(!p.body.includes("sources:"));
});

test("post --publish: 검사 통과 글은 설명·slug까지 넣고 발행", async () => {
  const { dir, f } = tmpFile(GOOD);
  const { page, ctx, result } = await post({ file: f, mode: "publish", profileDir: path.join(dir, "p"), writeUrl: MOCK, headless: true, log: () => {} });
  try {
    const s = await state(page);
    assert.equal(result, "published");
    assert.equal(s.title, "MCP 서버 직접 만들기 (2026)");
    assert.deepEqual(s.tags, ["MCP", "Claude", "Python"]);
    assert.ok(s.body.includes("```python\nprint('hi')\n```"));
    assert.equal(s.desc, "MCP 서버를 Python으로 만드는 방법을 정리했습니다.");
    assert.equal(s.slug, "mcp-server-python");
    assert.equal(s.published, true);
  } finally { await ctx.close(); }
});

test("post --publish: 검사 실패 글은 발행하지 않고 임시저장", async () => {
  const { dir, f } = tmpFile(META + "짧은 본문 [확인 필요]\n");
  const logs = [];
  const { page, ctx, result } = await post({ file: f, mode: "publish", profileDir: path.join(dir, "p"), writeUrl: MOCK, headless: true, log: (m) => logs.push(m) });
  try {
    const s = await state(page);
    assert.equal(result, "draft");
    assert.equal(s.published, false);
    assert.equal(s.drafted, true);
    assert.ok(logs.some((l) => l.includes("품질 검사 실패")));
  } finally { await ctx.close(); }
});
