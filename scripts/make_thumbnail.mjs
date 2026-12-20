#!/usr/bin/env node
// velog 글 앞머리로 썸네일(1200×630 PNG)을 만든다. AI 호출 없음.
//
//   node scripts/make_thumbnail.mjs outputs/velog/posts/<글>.md [...]
//
// 앞머리에서 읽는 값 (없으면 괄호 안 값으로 대신한다)
//   thumb_title  카드에서 읽힐 짧은 제목, 20자 안팎 (title의 ':' 앞부분)
//   thumb_sub    한 줄 부제 (title의 ':' 뒷부분)
//   title_en     영어 제목 한 줄 (없으면 생략)
//   thumb_points 핵심어 2~4개 (tags 앞 4개)
//   series       맨 위 작은 머리말 (없으면 "AI Engineering Notes")
// 결과: 글 옆 images/<slug>/thumb.html, thumb.png
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { parseVelog } from "./velog_publish.mjs";
import { render } from "./render_figure.mjs";

const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);

export function thumbnailHtml(p) {
  const m = p.meta || {};
  // 제목을 "짧은 제목 + 부제"로 나눈다: ':' 앞뒤, 없으면 '?' 뒤에서 자른다. 끝의 "(2026)" 같은 연도는 부제로 보낸다.
  const t = p.title.replace(/\s*\((\d{4})\)\s*$/, "");
  const year = (p.title.match(/\((\d{4})\)\s*$/) || [])[1];
  let head = t, rest = "";
  const colon = t.match(/^(.+?)\s*[:：]\s*(.+)$/);
  const q = t.match(/^(.+?[?？])\s*(.+)$/);
  if (colon) [, head, rest] = colon;
  else if (q) [, head, rest] = q;
  const title = m.thumb_title || head;
  const sub = m.thumb_sub || [rest, year].filter(Boolean).join(" · ");
  const size = title.length > 24 ? 56 : title.length > 16 ? 66 : 76;
  const points = (Array.isArray(m.thumb_points) && m.thumb_points.length ? m.thumb_points : p.tags).slice(0, 4);
  return `<div class="thumb">
  <div class="kicker">${esc(m.series || "AI Engineering Notes")}</div>
  <h1 style="font-size:${size}px">${esc(title)}</h1>
  ${sub ? `<div class="sub">${esc(sub)}</div>` : ""}
  ${m.title_en ? `<div class="en">${esc(m.title_en)}</div>` : ""}
  <div class="points">${points.map((t) => `<span>${esc(t)}</span>`).join("")}</div>
</div>
`;
}

export function thumbnailPath(postFile, p) {
  const rel = (p.meta && typeof p.meta.thumbnail === "string" && p.meta.thumbnail) || `images/${p.slug}/thumb.png`;
  return { rel, abs: path.resolve(path.dirname(path.resolve(postFile)), rel) };
}

export async function makeThumbnail(postFile, { log = console.log } = {}) {
  const p = parseVelog(fs.readFileSync(postFile, "utf8"));
  if (!p.slug) throw new Error(`${postFile}: slug가 없습니다`);
  const { abs } = thumbnailPath(postFile, p);
  fs.mkdirSync(path.dirname(abs), { recursive: true });
  const html = abs.replace(/\.png$/i, ".html");
  fs.writeFileSync(html, thumbnailHtml(p));
  await render([html], { log });
  return abs;
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const files = process.argv.slice(2);
  if (!files.length) { console.log("사용법: node scripts/make_thumbnail.mjs <글.md> [...]"); process.exit(1); }
  for (const f of files) await makeThumbnail(f).catch((e) => { console.error(`✗ ${f}: ${e.message}`); process.exitCode = 1; });
}
