#!/usr/bin/env node
// 쇼츠 대본(JSON)의 장면을 세로 1080x1920 PNG 프레임으로 만든다.
//
//   node scripts/render_short_frames.mjs <대본.json> <출력 폴더>
//
// 장면마다 내레이션(say)을 짧은 자막 조각으로 나눠 조각마다 프레임 1장을 만든다(자막이 말에 맞춰 바뀐다).
// 출력 폴더에 frame_SS_CC.png 와 frames.json(장면·조각·단어 수 목록)을 쓴다.
// 화면 아래쪽 약 400px과 오른쪽 가장자리는 YouTube 버튼이 덮으므로 비워 둔다.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const W = 1080, H = 1920;

const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
const countWords = (s) => (String(s).match(/[A-Za-z0-9][A-Za-z0-9'.,%+-]*/g) || []).length;

// 자막 조각: 문장 단위로 자르고, 9단어가 넘으면 쉼표·단어 수로 더 자른다.
export function chunkCaption(say, maxWords = 9) {
  const sentences = String(say).match(/[^.!?]+[.!?]*\s*/g) || [String(say)];
  const out = [];
  for (const s of sentences.map((x) => x.trim()).filter(Boolean)) {
    const w = s.split(/\s+/);
    if (w.length <= maxWords) { out.push(s); continue; }
    let cur = [];
    for (const word of w) {
      cur.push(word);
      if (cur.length >= maxWords || (cur.length >= 4 && /[,;:]$/.test(word))) { out.push(cur.join(" ")); cur = []; }
    }
    if (cur.length) {
      if (cur.length <= 2 && out.length) out[out.length - 1] += " " + cur.join(" ");
      else out.push(cur.join(" "));
    }
  }
  return out;
}

function dataUrl(p) {
  const ext = path.extname(p).slice(1).toLowerCase() === "jpg" ? "jpeg" : path.extname(p).slice(1).toLowerCase();
  return `data:image/${ext};base64,${fs.readFileSync(p).toString("base64")}`;
}

const CSS = `
* { box-sizing: border-box; margin: 0; padding: 0; }
body { width: ${W}px; height: ${H}px; overflow: hidden; background: #0f1b2d; color: #fff;
  font-family: "Inter", "Segoe UI", "Helvetica Neue", Arial, "Noto Sans", sans-serif; }
.wrap { position: absolute; inset: 0; padding: 150px 90px 0 80px;
  background: radial-gradient(900px 700px at 85% 10%, rgba(37,125,224,.35), transparent 70%); }
.top { display: flex; justify-content: space-between; align-items: center; }
.kicker { font-size: 34px; font-weight: 800; letter-spacing: 3px; color: #7fb6f5; text-transform: uppercase; }
.dots { display: flex; gap: 12px; }
.dots i { width: 22px; height: 22px; border-radius: 50%; background: rgba(255,255,255,.22); display: block; }
.dots i.on { background: #f47230; }
.headline { margin-top: 70px; font-size: 84px; line-height: 1.08; font-weight: 900; letter-spacing: -1.5px; }
.stat { margin-top: 60px; font-size: 210px; line-height: 1; font-weight: 900; color: #f47230; letter-spacing: -4px; }
.figure { margin-top: 56px; background: #fff; border-radius: 28px; padding: 18px; }
.figure img { width: 100%; display: block; border-radius: 14px; }
.rows { margin-top: 56px; display: flex; flex-direction: column; gap: 22px; }
.row { display: grid; grid-template-columns: 300px 1fr; gap: 24px; align-items: center; background: rgba(255,255,255,.07);
  border-radius: 22px; padding: 26px 30px; }
.row b { font-size: 46px; font-weight: 900; color: #7fb6f5; }
.row span { font-size: 50px; font-weight: 800; }
.row.hi { background: rgba(244,114,48,.18); } .row.hi b { color: #f47230; }
.body { margin-top: 44px; font-size: 44px; line-height: 1.3; color: #c9d6e8; font-weight: 600; }
.cap { position: absolute; left: 70px; right: 110px; top: 1180px; min-height: 260px; display: flex; align-items: flex-end; }
.cap span { font-size: 58px; line-height: 1.22; font-weight: 800; background: rgba(0,0,0,.55); padding: 18px 26px;
  border-radius: 18px; box-decoration-break: clone; -webkit-box-decoration-break: clone; }
.foot { position: absolute; left: 80px; top: 1470px; font-size: 28px; color: rgba(255,255,255,.55); }
`;

function html(script, scene, si, caption, kicker) {
  const dots = script.scenes.map((_, i) => `<i class="${i === si ? "on" : ""}"></i>`).join("");
  const fig = scene.figure ? `<div class="figure"><img src="${dataUrl(path.join(ROOT, scene.figure))}"></div>` : "";
  const rows = Array.isArray(scene.rows) ? `<div class="rows">${scene.rows.map(([k, v], i) =>
    `<div class="row${i === (scene.highlight ?? -1) ? " hi" : ""}"><b>${esc(k)}</b><span>${esc(v)}</span></div>`).join("")}</div>` : "";
  const stat = scene.stat && !scene.figure ? `<div class="stat">${esc(scene.stat)}</div>` : "";
  return `<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><style>${CSS}</style></head><body>
<div class="wrap">
  <div class="top"><div class="kicker">${esc(kicker)}</div><div class="dots">${dots}</div></div>
  ${scene.headline ? `<div class="headline">${esc(scene.headline)}</div>` : ""}
  ${stat}${fig}${rows}
  ${scene.body ? `<div class="body">${esc(scene.body)}</div>` : ""}
</div>
<div class="cap"><span>${esc(caption)}</span></div>
<div class="foot">AI voice · sources in description</div>
</body></html>`;
}

export async function renderFrames(scriptPath, outDir, { log = console.log, kicker = "AI tools, measured" } = {}) {
  const script = JSON.parse(fs.readFileSync(scriptPath, "utf8"));
  fs.mkdirSync(outDir, { recursive: true });
  const { chromium } = await import("playwright");
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
  await page.route("**/*", (r) => (r.request().url().startsWith("data:") ? r.continue() : r.abort()));
  const frames = [];
  try {
    for (const [si, scene] of script.scenes.entries()) {
      const chunks = chunkCaption(scene.say);
      for (const [ci, cap] of chunks.entries()) {
        await page.setContent(html(script, scene, si, cap, kicker));
        const png = path.join(outDir, `frame_${String(si + 1).padStart(2, "0")}_${String(ci + 1).padStart(2, "0")}.png`);
        await page.screenshot({ path: png });
        frames.push({ scene: si, chunk: ci, png, words: Math.max(1, countWords(cap)) });
      }
    }
  } finally {
    await browser.close();
  }
  fs.writeFileSync(path.join(outDir, "frames.json"), JSON.stringify(frames, null, 1));
  log(`✓ 프레임 ${frames.length}장 → ${path.relative(ROOT, outDir) || outDir}`);
  return frames;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [script, out] = process.argv.slice(2);
  if (!script || !out) { console.log("사용법: node scripts/render_short_frames.mjs <대본.json> <출력 폴더>"); process.exit(1); }
  renderFrames(script, out).catch((e) => { console.error(`✗ ${e.message}`); process.exit(1); });
}
