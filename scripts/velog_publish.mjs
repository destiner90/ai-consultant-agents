#!/usr/bin/env node
// velog 업로드 자동화
//
//   node scripts/velog_publish.mjs login                        # 처음 한 번: 전용 프로필에 직접 로그인 (GitHub/이메일 로그인 권장)
//   node scripts/velog_publish.mjs post <글.md> --dry-run       # 무엇을 넣을지 출력만
//   node scripts/velog_publish.mjs post <글.md> --draft         # 임시저장
//   node scripts/velog_publish.mjs post <글.md> --publish       # 공개 발행 (velog_gate.py 통과한 글만)
//   node scripts/velog_publish.mjs drafts [--dry-run]           # 아직 안 올린 글을 모두 임시저장 (그림 포함)
//
// 비밀번호를 저장하거나 입력하지 않는다. 로그인 상태는 ~/.ai-consultant-agents/velog-profile 에만 남는다.
// velog 화면 구조가 바뀌면 SEL만 고치면 된다.
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");

export const SEL = {
  title: 'textarea[placeholder*="제목"]',
  tagInput: 'input[placeholder*="태그"]',
  editor: ".CodeMirror",
  draftButton: "임시저장",
  publishButton: "출간하기",
  description: 'textarea[placeholder*="소개"]',
  slugInput: 'input[placeholder*="URL"], .url-input input',
};

// ---------- 앞머리 + 본문 ----------
export function parseVelog(md) {
  const text = md.replace(/\r/g, "");
  const meta = {};
  let body = text;
  if (text.startsWith("---\n")) {
    const end = text.indexOf("\n---", 4);
    if (end !== -1) {
      let key = null;
      for (const raw of text.slice(4, end).split("\n")) {
        const line = raw.replace(/\s+#.*$/, "");
        const m = line.match(/^([A-Za-z_]+):\s*(.*)$/);
        if (m) {
          key = m[1];
          const v = m[2].trim();
          if (v.startsWith("[") && v.endsWith("]")) meta[key] = v.slice(1, -1).split(",").map((s) => s.trim().replace(/^["']|["']$/g, "")).filter(Boolean);
          else meta[key] = v ? v.replace(/^["']|["']$/g, "") : [];
        } else if (key && /^\s*-\s/.test(line)) {
          if (!Array.isArray(meta[key])) meta[key] = [];
          meta[key].push(line.replace(/^\s*-\s/, "").trim().replace(/^["']|["']$/g, ""));
        }
      }
      body = text.slice(end + 4).replace(/^\n+/, "");
    }
  }
  if (!meta.title) throw new Error("앞머리에 title이 없습니다.");
  return { title: meta.title, description: meta.description || "", tags: Array.isArray(meta.tags) ? meta.tags : [], slug: meta.slug || "", meta, body: body.trimEnd() + "\n" };
}

export function gatePasses(file) {
  const r = spawnSync(process.env.PYTHON || (process.platform === "win32" ? "python" : "python3"), [path.join(ROOT, "scripts/velog_gate.py"), file], { encoding: "utf8" });
  return { ok: r.status === 0, output: (r.stdout || "") + (r.stderr || "") };
}

function parseArgs(argv) {
  const args = { _: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a.startsWith("--")) {
      const [k, v] = a.slice(2).split("=");
      if (v !== undefined) args[k] = v;
      else if (argv[i + 1] && !argv[i + 1].startsWith("--")) args[k] = argv[++i];
      else args[k] = true;
    } else args._.push(a);
  }
  return args;
}

async function launch(profileDir, headless) {
  const { chromium } = await import("playwright");
  fs.mkdirSync(profileDir, { recursive: true });
  // Google 로그인은 "자동화된 브라우저"를 막는다. 설치된 Chrome이 있으면 그걸 쓰고 자동화 표시를 끈다.
  // Chrome 프로필은 Playwright Chromium과 버전이 달라 섞이지 않게 "-chrome" 폴더를 따로 쓴다.
  const opts = {
    headless,
    viewport: { width: 1280, height: 900 },
    ignoreDefaultArgs: ["--enable-automation"],
    args: ["--disable-blink-features=AutomationControlled"],
  };
  const channel = process.env.VELOG_CHANNEL ?? "chrome"; // VELOG_CHANNEL= (빈 값)이면 내장 Chromium만 쓴다
  if (channel) {
    const dir = `${profileDir}-${channel}`;
    fs.mkdirSync(dir, { recursive: true });
    try {
      return await chromium.launchPersistentContext(dir, { ...opts, channel });
    } catch (e) {
      if (!/channel|executable|not found|install|distribution/i.test(String(e.message))) throw e;
    }
  }
  return chromium.launchPersistentContext(profileDir, opts);
}

const button = (page, name) => page.locator("button", { hasText: name });

// ---------- 그림 ----------
// 본문의 로컬 그림 ![alt](images/x.png)을 찾는다. http(s) 주소는 그대로 둔다.
export function findLocalImages(body, baseDir) {
  const out = [];
  for (const m of body.matchAll(/!\[([^\]]*)\]\(([^)\s]+)\)/g)) {
    const src = m[2];
    if (/^(https?:|data:)/i.test(src)) continue;
    out.push({ md: m[0], alt: m[1], src, abs: path.resolve(baseDir, src) });
  }
  return out;
}

const MIME = { ".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".gif": "image/gif", ".webp": "image/webp", ".svg": "image/svg+xml" };

async function editorValue(page) {
  return page.evaluate(() => {
    const el = document.querySelector(".CodeMirror");
    if (el && el.CodeMirror) return el.CodeMirror.getValue();
    return (el && el.innerText) || "";
  });
}

// velog 에디터는 그림을 붙여넣기(paste)·끌어놓기(drop)하면 velog 서버에 올리고 ![](주소)를 본문에 넣는다.
// 그 동작을 그대로 흉내 내고, 새로 생긴 주소를 읽어 온다. 실패하면 null.
export async function uploadImage(page, absPath, { timeout = 20000 } = {}) {
  const before = new Set([...(await editorValue(page)).matchAll(/\]\((https?:[^)\s]+)\)/g)].map((m) => m[1]));
  const payload = { b64: fs.readFileSync(absPath).toString("base64"), name: path.basename(absPath), mime: MIME[path.extname(absPath).toLowerCase()] || "application/octet-stream" };
  for (const how of ["paste", "drop"]) {
    await page.evaluate(({ b64, name, mime, how }) => {
      const bin = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
      const dt = new DataTransfer();
      dt.items.add(new File([bin], name, { type: mime }));
      const target = document.querySelector(".CodeMirror textarea") || document.querySelector(".CodeMirror") || document.body;
      if (target.focus) target.focus();
      if (how === "paste") target.dispatchEvent(new ClipboardEvent("paste", { clipboardData: dt, bubbles: true, cancelable: true }));
      else for (const type of ["dragenter", "dragover", "drop"]) target.dispatchEvent(new DragEvent(type, { dataTransfer: dt, bubbles: true, cancelable: true }));
    }, { ...payload, how });
    const end = Date.now() + timeout / 2;
    while (Date.now() < end) {
      await page.waitForTimeout(500);
      const urls = [...(await editorValue(page)).matchAll(/\]\((https?:[^)\s]+)\)/g)].map((m) => m[1]).filter((u) => !before.has(u));
      if (urls.length) return urls[urls.length - 1];
    }
  }
  return null;
}

export async function post({ file, mode = "draft", profileDir, writeUrl = "https://velog.io/write", headless = false, keepOpen = true, thumbnail = true, log = console.log }) {
  const p = parseVelog(fs.readFileSync(file, "utf8"));
  if (mode === "publish") {
    const g = gatePasses(file);
    if (!g.ok) {
      log("! 품질 검사 실패: 공개 발행 대신 임시저장합니다.\n" + g.output.trim());
      mode = "draft";
    }
  }
  const ctx = await launch(profileDir, headless);
  const page = ctx.pages()[0] || (await ctx.newPage());
  let result = "failed";
  try {
    await page.goto(writeUrl, { waitUntil: "domcontentloaded" });
    const title = page.locator(SEL.title).first();
    try { await title.waitFor({ state: "visible", timeout: 20000 }); }
    catch { throw new Error("글쓰기 화면이 열리지 않았습니다. 로그인이 풀렸으면 `node scripts/velog_publish.mjs login`을 다시 실행하세요."); }

    await title.fill(p.title);
    log(`· 제목: ${p.title}`);
    const tag = page.locator(SEL.tagInput).first();
    for (const t of p.tags) { await tag.click(); await tag.fill(t); await tag.press("Enter"); }
    log(`· 태그: ${p.tags.join(", ")}`);

    // CodeMirror 5는 래퍼 요소에 인스턴스를 붙여 둔다. 없으면 키보드로 붙여 넣는다.
    await page.locator(SEL.editor).first().waitFor({ state: "attached", timeout: 10000 });

    // 썸네일: 본문 맨 위 첫 그림으로 넣는다. velog는 본문 첫 그림을 대표 이미지(썸네일)로 쓴다.
    // 없으면 앞머리(thumb_title 등)로 만든다. --no-thumbnail이면 넣지 않는다.
    let body = p.body;
    if (thumbnail) {
      try {
        const { thumbnailPath, makeThumbnail } = await import("./make_thumbnail.mjs");
        const t = thumbnailPath(file, p);
        if (!fs.existsSync(t.abs)) await makeThumbnail(file, { log: () => {} });
        if (!body.includes(`](${t.rel})`)) body = `![${p.title} 썸네일${p.meta.title_en ? ` / ${p.meta.title_en}` : " / thumbnail"}](${t.rel})\n\n` + body;
      } catch (e) { log(`! 썸네일을 만들지 못했습니다: ${e.message}`); }
    }

    // 그림을 먼저 velog에 올리고, 본문의 로컬 경로를 velog 주소로 바꾼다.
    const images = findLocalImages(body, path.dirname(path.resolve(file)));
    const failedImages = [];
    for (const img of images) {
      const url = fs.existsSync(img.abs) ? await uploadImage(page, img.abs) : null;
      if (url) body = body.split(`](${img.src})`).join(`](${url})`);
      else { failedImages.push(img.src); body = body.split(img.md).join(`> 🖼 그림 자리: ${img.alt || img.src} (직접 끌어다 넣기: ${img.src})`); }
    }
    if (images.length) log(`· 그림: ${images.length - failedImages.length}/${images.length}개 업로드${failedImages.length ? ` (실패: ${failedImages.join(", ")})` : ""}`);

    const viaApi = await page.evaluate((body) => {
      const el = document.querySelector(".CodeMirror");
      if (el && el.CodeMirror) { el.CodeMirror.setValue(body); return true; }
      return false;
    }, body);
    if (!viaApi) {
      await page.locator(SEL.editor).first().click();
      await page.keyboard.press(process.platform === "darwin" ? "Meta+A" : "Control+A");
      await page.keyboard.insertText(body);
    }
    log(`· 본문: ${body.length}자 (${viaApi ? "에디터 API" : "키보드 입력"})`);

    if (mode === "draft") {
      await button(page, SEL.draftButton).first().click();
      await page.waitForTimeout(1500);
      result = "draft";
      log("✓ 임시저장 완료 (공개 안 됨)");
    } else {
      await button(page, SEL.publishButton).first().click();
      const desc = page.locator(SEL.description).first();
      await desc.waitFor({ state: "visible", timeout: 10000 });
      if (p.description) await desc.fill(p.description.slice(0, 150));
      if (p.slug) {
        const slug = page.locator(SEL.slugInput).first();
        if (await slug.count()) { await slug.fill(p.slug).catch(() => {}); }
      }
      await button(page, SEL.publishButton).last().click();
      await page.waitForTimeout(3000);
      result = "published";
      log(`✓ 발행 완료: ${page.url()}`);
    }
  } catch (e) {
    log(`✗ 업로드 중 멈춤: ${e.message}`);
    log("  브라우저를 열어 둡니다. --dry-run 출력을 보고 남은 부분을 직접 넣으세요.");
    if (!keepOpen) throw e;
  } finally {
    if (!keepOpen) await ctx.close();
  }
  return { post: p, result, ctx, page };
}

// 아직 올리지 않은 글(logs/velog_published.txt에 없는 글)을 모두 임시저장한다.
//   node scripts/velog_publish.mjs drafts [폴더] [--limit=10] [--dry-run]
export function pendingPosts(dir, doneText) {
  const done = new Set(doneText.split(/\r?\n/).map((l) => path.basename(l.trim().split(/\s+/).pop() || "")).filter(Boolean));
  return fs.readdirSync(dir).filter((f) => /^\d{4}-\d{2}-\d{2}_.+\.md$/.test(f) && !done.has(f)).sort().map((f) => path.join(dir, f));
}

async function drafts(dir, profileDir, args) {
  const doneFile = path.join(ROOT, "logs/velog_published.txt");
  const doneText = fs.existsSync(doneFile) ? fs.readFileSync(doneFile, "utf8") : "";
  // --again: 이미 올린 글도 다시 올린다(새 임시 글이 생기므로 velog에서 예전 임시 글은 지운다). --only=slug1,slug2로 골라 올린다.
  let list = pendingPosts(dir, args.again ? "" : doneText);
  if (args.only) { const want = String(args.only).split(","); list = list.filter((f) => want.some((w) => path.basename(f).includes(w))); }
  list = list.slice(0, Number(args.limit || 20));
  if (!list.length) { console.log("올릴 글이 없습니다. (모두 logs/velog_published.txt에 기록됨)"); return; }
  console.log(`임시저장할 글 ${list.length}편:\n` + list.map((f) => `  - ${path.basename(f)}`).join("\n"));
  if (args["dry-run"]) return;
  fs.mkdirSync(path.dirname(doneFile), { recursive: true });
  let ok = 0;
  for (const f of list) {
    console.log(`\n▶ ${path.basename(f)}`);
    const { result } = await post({ file: f, profileDir, mode: "draft", headless: Boolean(args.headless), keepOpen: false, thumbnail: !args["no-thumbnail"] }).catch((e) => ({ result: "failed", e }));
    console.log(`RESULT=${result}`);
    if (result === "draft") {
      ok++;
      const today = new Date().toLocaleDateString("sv-SE"); // YYYY-MM-DD (로컬 날짜)
      fs.appendFileSync(doneFile, `${today} draft ${path.relative(ROOT, f).split(path.sep).join("/")}\n`);
    }
  }
  console.log(`\n완료: ${ok}/${list.length}편 임시저장`);
  if (ok < list.length) process.exitCode = 2;
}

async function login(profileDir) {
  const ctx = await launch(profileDir, false);
  const page = ctx.pages()[0] || (await ctx.newPage());
  await page.goto("https://velog.io/");
  console.log("velog 오른쪽 위 '로그인'에서 직접 로그인한 뒤 창을 닫으세요. (GitHub 또는 이메일 로그인을 권장합니다)");
  await new Promise((r) => ctx.on("close", r));
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  const [cmd, file] = args._;
  const profileDir = args.profile || path.join(os.homedir(), ".ai-consultant-agents", "velog-profile");
  if (cmd === "login") return login(profileDir);
  if (cmd === "drafts") return drafts(file || "outputs/velog/posts", profileDir, args);
  if (cmd !== "post" || !file) {
    console.log("사용법: node scripts/velog_publish.mjs login | post <글.md> [--dry-run|--draft|--publish] | drafts [폴더] [--dry-run] [--limit=N] [--again] [--only=slug,...]");
    process.exit(1);
  }
  if (args["dry-run"]) {
    const p = parseVelog(fs.readFileSync(file, "utf8"));
    const g = gatePasses(file);
    console.log(`제목: ${p.title}\n설명: ${p.description}\n태그: ${p.tags.join(", ")}\nslug: ${p.slug}\n본문: ${p.body.length}자\n검사: ${g.ok ? "통과" : "실패"}`);
    if (!g.ok) console.log(g.output.trim());
    return;
  }
  const { result } = await post({
    file, profileDir,
    mode: args.publish ? "publish" : "draft",
    writeUrl: args["write-url"] || "https://velog.io/write",
    headless: Boolean(args.headless),
    keepOpen: args["keep-open"] !== "false",
    thumbnail: !args["no-thumbnail"],
  });
  console.log(`RESULT=${result}`);
  if (result === "failed") process.exitCode = 2;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().catch((e) => { console.error(e.message); process.exit(1); });
}
