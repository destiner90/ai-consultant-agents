#!/usr/bin/env node
// velog 업로드 자동화
//
//   node scripts/velog_publish.mjs login                        # 처음 한 번: 전용 프로필에 직접 로그인 (GitHub/이메일 로그인 권장)
//   node scripts/velog_publish.mjs post <글.md> --dry-run       # 무엇을 넣을지 출력만
//   node scripts/velog_publish.mjs post <글.md> --draft         # 임시저장
//   node scripts/velog_publish.mjs post <글.md> --publish       # 공개 발행 (velog_gate.py 통과한 글만)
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
  return { title: meta.title, description: meta.description || "", tags: Array.isArray(meta.tags) ? meta.tags : [], slug: meta.slug || "", body: body.trimEnd() + "\n" };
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

export async function post({ file, mode = "draft", profileDir, writeUrl = "https://velog.io/write", headless = false, keepOpen = true, log = console.log }) {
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
    const viaApi = await page.evaluate((body) => {
      const el = document.querySelector(".CodeMirror");
      if (el && el.CodeMirror) { el.CodeMirror.setValue(body); return true; }
      return false;
    }, p.body);
    if (!viaApi) { await page.locator(SEL.editor).first().click(); await page.keyboard.insertText(p.body); }
    log(`· 본문: ${p.body.length}자 (${viaApi ? "에디터 API" : "키보드 입력"})`);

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
  if (cmd !== "post" || !file) {
    console.log("사용법: node scripts/velog_publish.mjs login | post <글.md> [--dry-run|--draft|--publish]");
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
  });
  console.log(`RESULT=${result}`);
  if (result === "failed") process.exitCode = 2;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().catch((e) => { console.error(e.message); process.exit(1); });
}
