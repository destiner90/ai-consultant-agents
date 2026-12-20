#!/usr/bin/env node
// 네이버 블로그 임시저장 자동화 (발행은 하지 않는다)
//
//   node scripts/naver_blog_draft.mjs login                      # 처음 한 번: 전용 프로필에 직접 로그인
//   node scripts/naver_blog_draft.mjs draft <글.md> --dry-run    # 입력 순서만 출력
//   node scripts/naver_blog_draft.mjs draft <글.md>              # 임시저장
//
// 옵션: --blog-id <ID>  (기본: skills/naver-blog-post/references/profile.md의 블로그 ID)
//       --profile <DIR> (기본: ~/.ai-consultant-agents/naver-profile)
//       --write-url <URL> --headless --keep-open=false   (테스트용)
//
// 내 크롬의 쿠키 파일·키체인은 읽지 않는다. 이 스크립트 전용 브라우저 프로필만 쓴다.
// 네이버 화면 구조(클래스명)가 바뀌면 SEL만 고치면 된다.
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");

export const SEL = {
  editorFrame: "iframe#mainFrame",
  draftPopupCancel: ".se-popup-button-cancel",
  helpPanelClose: ".se-help-panel-close-button",
  title: ".se-documentTitle .se-text-paragraph, .se-title-text",
  body: ".se-component.se-text .se-text-paragraph",
  imageButton: "button.se-image-toolbar-button",
  saveButton: 'button:has-text("저장")',
};

// ---------- 마크다운 → 입력 블록 ----------
export function parsePost(md) {
  const lines = md.replace(/\r/g, "").replace(/<!--[\s\S]*?-->/g, "").split("\n");
  let title = null;
  const blocks = [];
  let tags = [];
  let para = [];
  const flush = () => {
    if (para.length) blocks.push({ type: "para", text: para.join(" ").trim() });
    para = [];
  };
  for (const raw of lines) {
    const line = raw.trim();
    if (!line) { flush(); continue; }
    if (line.startsWith("# ") && title === null) { flush(); title = line.slice(2).trim(); continue; }
    if (line.startsWith("## ")) { flush(); blocks.push({ type: "heading", text: line.slice(3).trim() }); continue; }
    const img = line.match(/^!\[([^\]]*)\]\(([^)]+)\)$/);
    if (img) { flush(); blocks.push({ type: "image", alt: img[1], path: img[2] }); continue; }
    if (/^(#[^\s#]+\s*)+$/.test(line)) { flush(); tags = line.split(/\s+/).map((t) => t.slice(1)); continue; }
    para.push(line);
  }
  flush();
  if (!title) throw new Error("제목(# 으로 시작하는 줄)이 없습니다.");
  return { title, blocks, tags };
}

function readBlogId() {
  const p = path.join(ROOT, ".claude/skills/naver-blog-post/references/profile.md");
  const m = fs.existsSync(p) && fs.readFileSync(p, "utf8").match(/블로그 ID[^:]*:\s*([A-Za-z0-9_-]+)/);
  return m ? m[1] : null;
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
  return chromium.launchPersistentContext(profileDir, { headless, viewport: { width: 1280, height: 900 } });
}

async function editorFrame(page) {
  const iframe = await page.$(SEL.editorFrame);
  return iframe ? await iframe.contentFrame() : page.mainFrame();
}

async function clickIfVisible(frame, selector, timeout = 3000) {
  try {
    const el = frame.locator(selector).first();
    await el.waitFor({ state: "visible", timeout });
    await el.click();
    return true;
  } catch { return false; }
}

// 발행 방지: 클릭 직전에 버튼 글자를 확인한다
async function safeClick(locator) {
  const text = (await locator.innerText()).trim();
  if (text.includes("발행")) throw new Error(`발행 버튼은 누르지 않습니다: "${text}"`);
  await locator.click();
}

export async function draft({ file, blogId, profileDir, writeUrl, headless = false, keepOpen = true, log = console.log }) {
  const post = parsePost(fs.readFileSync(file, "utf8"));
  const url = writeUrl || `https://blog.naver.com/PostWriteForm.naver?blogId=${blogId}`;
  const ctx = await launch(profileDir, headless);
  const page = ctx.pages()[0] || (await ctx.newPage());
  const mod = process.platform === "darwin" ? "Meta" : "Control";
  try {
    await page.goto(url, { waitUntil: "domcontentloaded" });
    if (/nid\.naver\.com/.test(page.url())) throw new Error("로그인이 필요합니다. 먼저 `node scripts/naver_blog_draft.mjs login`을 실행하세요.");
    const f = await editorFrame(page);
    await f.locator(SEL.title).first().waitFor({ state: "visible", timeout: 20000 });
    if (await clickIfVisible(f, SEL.draftPopupCancel)) log("· 이전 작성 글 팝업: 새 글로 시작");
    await clickIfVisible(f, SEL.helpPanelClose, 1500);

    await f.locator(SEL.title).first().click();
    await page.keyboard.type(post.title);
    log(`· 제목: ${post.title}`);

    await f.locator(SEL.body).last().click();
    for (const b of post.blocks) {
      if (b.type === "image") {
        const p = path.resolve(ROOT, b.path);
        if (!fs.existsSync(p)) { log(`! 사진 없음, 건너뜀: ${b.path}`); continue; }
        const [chooser] = await Promise.all([page.waitForEvent("filechooser"), f.locator(SEL.imageButton).first().click()]);
        await chooser.setFiles(p);
        await page.waitForTimeout(2500);
        await f.locator(SEL.body).last().click();
        await page.keyboard.press("End");
        log(`· 사진: ${b.path}`);
        continue;
      }
      if (b.type === "heading") {
        await page.keyboard.type(b.text);
        await page.keyboard.press("Shift+Home");
        await page.keyboard.press(`${mod}+b`);
        await page.keyboard.press("End");
        await page.keyboard.press(`${mod}+b`);
        await page.keyboard.press("Enter");
        log(`· 소제목: ${b.text}`);
        continue;
      }
      await page.keyboard.type(b.text);
      await page.keyboard.press("Enter");
      await page.keyboard.press("Enter");
    }
    if (post.tags.length) {
      await page.keyboard.type(post.tags.map((t) => `#${t}`).join(" "));
      log(`· 태그(본문 마지막 줄, 발행할 때 태그 칸에 옮기세요): ${post.tags.join(", ")}`);
    }

    await safeClick(f.locator(SEL.saveButton).first());
    await page.waitForTimeout(1500);
    log("✓ 임시저장 완료. 발행은 하지 않았습니다. 브라우저에서 확인 후 직접 발행하세요.");
  } catch (e) {
    log(`✗ 자동 입력 중 멈춤: ${e.message}`);
    log("  브라우저를 열어 둡니다. --dry-run 출력을 보고 남은 부분을 직접 붙여 넣으세요.");
    if (!keepOpen) throw e;
  } finally {
    if (!keepOpen) await ctx.close();
  }
  return { post, ctx, page };
}

async function login(profileDir) {
  const ctx = await launch(profileDir, false);
  const page = ctx.pages()[0] || (await ctx.newPage());
  await page.goto("https://nid.naver.com/nidlogin.login");
  console.log("브라우저에서 네이버에 직접 로그인한 뒤, 창을 닫으세요. (로그인 상태는 전용 프로필에만 저장됩니다)");
  await new Promise((r) => ctx.on("close", r));
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  const [cmd, file] = args._;
  const profileDir = args.profile || path.join(os.homedir(), ".ai-consultant-agents", "naver-profile");
  if (cmd === "login") return login(profileDir);
  if (cmd !== "draft" || !file) {
    console.log("사용법: node scripts/naver_blog_draft.mjs login | draft <글.md> [--dry-run]");
    process.exit(1);
  }
  if (args["dry-run"]) {
    const post = parsePost(fs.readFileSync(file, "utf8"));
    console.log(`제목: ${post.title}`);
    for (const b of post.blocks) console.log(b.type === "image" ? `[사진] ${b.path}` : b.type === "heading" ? `\n[소제목] ${b.text}` : b.text);
    if (post.tags.length) console.log(`\n[태그] ${post.tags.join(", ")}`);
    return;
  }
  const blogId = args["blog-id"] || readBlogId();
  if (!blogId && !args["write-url"]) {
    console.log("블로그 ID가 없습니다. profile.md의 '블로그 ID'를 채우거나 --blog-id를 주세요.");
    process.exit(1);
  }
  await draft({
    file, blogId, profileDir,
    writeUrl: args["write-url"],
    headless: Boolean(args.headless),
    keepOpen: args["keep-open"] !== "false",
  });
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().catch((e) => { console.error(e.message); process.exit(1); });
}
