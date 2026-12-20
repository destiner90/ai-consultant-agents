#!/usr/bin/env node
// 그림 HTML 조각을 PNG로 만든다. velog 글 그림용.
//
//   node scripts/render_figure.mjs outputs/velog/posts/images/<slug>/fig1.html [fig2.html ...]
//
// 각 HTML 파일은 <div class="fig">...</div> 하나만 담는다(scripts/figure_kit/theme.css 클래스 사용).
// 같은 이름의 .png가 옆에 생긴다(가로 1920px, 2배 해상도). 외부 이미지·스크립트는 불러오지 않는다.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const CSS = fs.readFileSync(path.join(ROOT, "scripts/figure_kit/theme.css"), "utf8");

export async function render(files, { log = console.log } = {}) {
  const { chromium } = await import("playwright");
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1300, height: 800 }, deviceScaleFactor: 2 });
  // 그림 안에서 네트워크로 아무것도 불러오지 않는다.
  await page.route("**/*", (r) => (r.request().url().startsWith("data:") ? r.continue() : r.abort()));
  const out = [];
  try {
    for (const f of files) {
      const frag = fs.readFileSync(f, "utf8").replace(/<script[\s\S]*?<\/script>/gi, "");
      await page.setContent(`<!DOCTYPE html><html lang="ko"><head><meta charset="utf-8"><style>${CSS}</style></head><body>${frag}</body></html>`);
      const fig = page.locator(".fig, .thumb").first();
      if (!(await fig.count())) throw new Error(`${f}: <div class="fig"> 또는 <div class="thumb">가 없습니다`);
      const png = f.replace(/\.html?$/i, ".png");
      await fig.screenshot({ path: png });
      out.push(png);
      log(`✓ ${path.relative(ROOT, png)}`);
    }
  } finally {
    await browser.close();
  }
  return out;
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const files = process.argv.slice(2);
  if (!files.length) { console.log("사용법: node scripts/render_figure.mjs <그림.html> [...]"); process.exit(1); }
  render(files).catch((e) => { console.error(`✗ ${e.message}`); process.exit(1); });
}
