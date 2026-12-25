import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { chunkCaption, renderFrames } from "../scripts/render_short_frames.mjs";

test("chunkCaption splits sentences and long runs, keeps every word", () => {
  const say = "Then I counted lines both ways. MCP took three turns, because it first had to load the tool schema, and cost about three times more.";
  const c = chunkCaption(say);
  assert.ok(c.length >= 3);
  for (const x of c) assert.ok(x.split(/\s+/).length <= 11, x);
  assert.equal(c.join(" ").split(/\s+/).length, say.split(/\s+/).length);
});

test("renderFrames writes 1080x1920 frames and a manifest", async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "shorts-"));
  const script = path.join(dir, "s.json");
  fs.writeFileSync(script, JSON.stringify({ scenes: [
    { say: "One short line.", headline: "Hook", stat: "+42" },
    { say: "Two lines here. And another one.", headline: "Rows", rows: [["A", "1"], ["B", "2"]], highlight: 1 },
  ] }));
  const frames = await renderFrames(script, path.join(dir, "out"), { log: () => {} });
  assert.equal(frames.length, 3);
  const png = fs.readFileSync(frames[0].png);
  assert.equal(png.readUInt32BE(16), 1080);
  assert.equal(png.readUInt32BE(20), 1920);
  assert.ok(fs.existsSync(path.join(dir, "out", "frames.json")));
});
