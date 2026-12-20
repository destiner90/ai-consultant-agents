// node --test tests/velog_publish.test.mjs
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { parseVelog, post, findLocalImages, pendingPosts } from "../scripts/velog_publish.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const MOCK = pathToFileURL(path.join(HERE, "fixtures/mock_velog_write.html")).href;
const META = `---
title: "MCP 서버 직접 만들기 (2026)"
description: "MCP 서버를 Python으로 만드는 방법을 정리했습니다."
tags: [MCP, Claude, Python]
slug: mcp-server-python
title_en: "Build an MCP server in Python"
sources:
  - https://a.example/1
  - https://a.example/2
  - https://a.example/3
---
`;
const EN = "> **EN summary** — This post explains how to build an MCP server in Python, covering setup, tool definitions, testing with a client, and the common mistakes that break tool calls in production environments.\n\n";
const IMGS = "![구조도 / Architecture](images/a.png)\n![흐름 / Flow](images/b.png)\n";
const GOOD = META + "> **TL;DR** 답입니다.\n\n" + EN + "## 1. 설치\n" + IMGS + "```python\nprint('hi')\n```\n" + "본문 내용입니다. ".repeat(400) +
  "\n## 자주 묻는 질문(FAQ)\n질문\n\n## 참고 자료\n- 링크\n";

const PIXEL = path.join(HERE, "fixtures/pixel.png");
function tmpFile(text, { images = ["a.png", "b.png"] } = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "vp-"));
  const f = path.join(dir, "post.md");
  fs.writeFileSync(f, text);
  fs.mkdirSync(path.join(dir, "images"));
  for (const i of images) fs.copyFileSync(PIXEL, path.join(dir, "images", i));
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

test("post: 로컬 그림을 velog에 올리고 본문 주소를 바꾼다", async () => {
  const { dir, f } = tmpFile(GOOD);
  const logs = [];
  const { page, ctx, result } = await post({ file: f, mode: "draft", profileDir: path.join(dir, "p"), writeUrl: MOCK, headless: true, thumbnail: false, log: (m) => logs.push(m) });
  try {
    const s = await state(page);
    assert.equal(result, "draft");
    assert.ok(s.body.includes("![구조도 / Architecture](https://velog.velcdn.com/images/mock/a.png)"), s.body.slice(0, 400));
    assert.ok(s.body.includes("![흐름 / Flow](https://velog.velcdn.com/images/mock/b.png)"));
    assert.ok(!s.body.includes("](images/"));
    assert.ok(logs.some((l) => l.includes("그림: 2/2개")));
  } finally { await ctx.close(); }
});

test("post: 그림 파일이 없으면 자리 표시를 남기고 임시저장은 계속한다", async () => {
  const { dir, f } = tmpFile(GOOD, { images: ["a.png"] });
  const { page, ctx, result } = await post({ file: f, mode: "draft", profileDir: path.join(dir, "p"), writeUrl: MOCK, headless: true, log: () => {} });
  try {
    const s = await state(page);
    assert.equal(result, "draft");
    assert.ok(s.body.includes("mock/a.png"));
    assert.ok(s.body.includes("그림 자리: 흐름 / Flow (직접 끌어다 넣기: images/b.png)"));
  } finally { await ctx.close(); }
});

test("findLocalImages / pendingPosts", () => {
  const imgs = findLocalImages("![a](images/x.png) ![b](https://x.io/y.png)", "/base");
  assert.equal(imgs.length, 1);
  assert.equal(imgs[0].abs, path.resolve("/base", "images/x.png"));
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "pp-"));
  for (const n of ["2026-12-20_a.md", "2026-12-20_b.md", "2026-12-21_c.md", "notes.md"]) fs.writeFileSync(path.join(dir, n), "x");
  const left = pendingPosts(dir, "2026-12-20 draft outputs/velog/posts/2026-12-20_a.md\r\n").map((p) => path.basename(p));
  assert.deepEqual(left, ["2026-12-20_b.md", "2026-12-21_c.md"]);
});

test("post: 썸네일을 만들어 본문 맨 위 첫 그림으로 올린다", async () => {
  const { dir, f } = tmpFile(GOOD.replace("slug: mcp-server-python\n", "slug: mcp-server-python\nthumb_title: \"MCP 서버 만들기\"\n"));
  const { page, ctx, result } = await post({ file: f, mode: "draft", profileDir: path.join(dir, "p"), writeUrl: MOCK, headless: true, log: () => {} });
  try {
    const s = await state(page);
    assert.equal(result, "draft");
    assert.ok(fs.existsSync(path.join(dir, "images/mcp-server-python/thumb.png")));
    assert.ok(s.body.startsWith("![MCP 서버 직접 만들기 (2026) 썸네일 / Build an MCP server in Python](https://velog.velcdn.com/images/mock/thumb.png)"), s.body.slice(0, 200));
  } finally { await ctx.close(); }
});
