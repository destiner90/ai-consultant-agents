// node --test tests/naver_draft.test.mjs
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { parsePost, draft } from "../scripts/naver_blog_draft.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const SAMPLE = `# 사내 문서 AI 검색 PoC, 10주 동안 하는 일

도입 문단입니다.
두 줄로 이어집니다.

## 1주차: 데이터부터 봅니다
본문 1

![구성도](tests/fixtures/pixel.png)

## 5주차: 권한 테스트
본문 2

## 10주차: 확산 판단
본문 3

#RAG #제조AI #PoC

<!-- 점검: 고객명 없음 -->
`;

test("parsePost: 제목, 소제목, 사진, 태그를 나눈다", () => {
  const p = parsePost(SAMPLE);
  assert.equal(p.title, "사내 문서 AI 검색 PoC, 10주 동안 하는 일");
  assert.deepEqual(p.blocks.map((b) => b.type), ["para", "heading", "para", "image", "heading", "para", "heading", "para"]);
  assert.equal(p.blocks[0].text, "도입 문단입니다. 두 줄로 이어집니다.");
  assert.deepEqual(p.tags, ["RAG", "제조AI", "PoC"]);
  assert.ok(!JSON.stringify(p).includes("점검"));
});

test("parsePost: 제목이 없으면 에러", () => {
  assert.throws(() => parsePost("본문만 있음"), /제목/);
});

test("draft: 가짜 에디터에서 입력하고 저장만 누른다(발행 안 함)", async () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "nbd-"));
  const md = path.join(tmp, "post.md");
  fs.writeFileSync(md, SAMPLE);
  const logs = [];
  const { page, ctx } = await draft({
    file: md,
    profileDir: path.join(tmp, "profile"),
    writeUrl: pathToFileURL(path.join(HERE, "fixtures/mock_naver_editor.html")).href,
    headless: true,
    keepOpen: true,
    log: (m) => logs.push(m),
  });
  try {
    const state = await page.evaluate(() => ({
      title: document.getElementById("title").innerText,
      body: document.getElementById("body").innerText,
      saved: !!window.saved, published: !!window.published,
      popupCanceled: !!window.popupCanceled, images: window.imageCount || 0,
    }));
    assert.equal(state.title, "사내 문서 AI 검색 PoC, 10주 동안 하는 일");
    for (const s of ["1주차: 데이터부터 봅니다", "본문 2", "10주차: 확산 판단", "#RAG #제조AI #PoC"]) assert.ok(state.body.includes(s), s);
    assert.equal(state.saved, true);
    assert.equal(state.published, false);
    assert.equal(state.popupCanceled, true);
    assert.equal(state.images, 1);
    assert.ok(logs.some((l) => l.startsWith("✓")), logs.join("\n"));
  } finally {
    await ctx.close();
  }
});
