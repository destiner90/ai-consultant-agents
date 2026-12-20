#!/usr/bin/env python3
"""지식그래프(graph/) 검사·통계·시각화 도구. 외부 패키지 없이 동작한다.

  python3 scripts/graph_tool.py check   # 끊어진 링크, 출처 없는 노트, 고립 노트, 목차 누락 검사
  python3 scripts/graph_tool.py stats   # 종류별 노트 수, 연결이 많은 노트
  python3 scripts/graph_tool.py html    # graph/graph.html 생성 (브라우저로 열면 그래프가 보인다)
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GRAPH = ROOT / "graph"
INDEX = "_index"
LINK_RE = re.compile(r"\[\[([^\]|#]+)(?:#[^\]|]*)?(?:\|[^\]]*)?\]\]")
TYPE_COLORS = {"기술": "#2f6fdf", "산업": "#1a9e5f", "프로젝트": "#d9822b", "규제": "#c23b4b",
               "논문": "#7a4fd1", "학습": "#2a9bb0"}


def parse_frontmatter(text):
    """YAML 앞머리의 단순한 부분(키: 값, 목록, [a, b])만 읽는다."""
    meta, body = {}, text
    if text.startswith("---\n"):
        end = text.find("\n---", 4)
        if end != -1:
            block, body = text[4:end], text[end + 4:]
            key = None
            for raw in block.splitlines():
                line = raw.split(" #")[0].rstrip()
                if not line.strip():
                    continue
                m = re.match(r"^([A-Za-z_]+):\s*(.*)$", line)
                if m:
                    key, val = m.group(1), m.group(2).strip()
                    if val.startswith("[") and val.endswith("]"):
                        meta[key] = [v.strip().strip("'\"") for v in val[1:-1].split(",") if v.strip()]
                    elif val:
                        meta[key] = val.strip("'\"")
                    else:
                        meta[key] = []
                elif key and line.strip().startswith("- "):
                    if not isinstance(meta.get(key), list):
                        meta[key] = []
                    meta[key].append(line.strip()[2:].strip().strip("'\""))
    return meta, body


def load_notes(graph_dir=GRAPH):
    notes = {}
    for p in sorted(Path(graph_dir).rglob("*.md")):
        meta, body = parse_frontmatter(p.read_text(encoding="utf-8"))
        aliases = meta.get("aliases") or []
        sources = meta.get("sources") or []
        scalar = lambda k: meta.get(k) if isinstance(meta.get(k), str) else ""
        notes[p.stem] = {
            "path": p, "type": scalar("type"), "status": scalar("status"),
            "aliases": aliases if isinstance(aliases, list) else [aliases],
            "sources": sources if isinstance(sources, list) else [sources],
            "links": [m.strip() for m in LINK_RE.findall(body)],
        }
    return notes


def resolver(notes):
    table = {}
    for name, n in notes.items():
        table[name.casefold()] = name
        for a in n["aliases"]:
            table.setdefault(a.casefold(), name)
    return lambda target: table.get(target.casefold())


def edges(notes):
    resolve = resolver(notes)
    out = set()
    for name, n in notes.items():
        if name == INDEX:
            continue
        for t in n["links"]:
            r = resolve(t)
            if r and r != name and r != INDEX:
                out.add(tuple(sorted((name, r))))
    return sorted(out)


def check(notes, root=ROOT):
    issues = []
    resolve = resolver(notes)
    linked = {x for e in edges(notes) for x in e}
    index_links = {resolve(t) for t in notes.get(INDEX, {}).get("links", [])}
    for name, n in notes.items():
        rel = n["path"].relative_to(root) if n["path"].is_relative_to(root) else n["path"]
        for t in n["links"]:
            if not resolve(t):
                issues.append(f"끊어진 링크: {rel} → [[{t}]]")
        if name == INDEX:
            continue
        if n["type"] not in TYPE_COLORS:
            issues.append(f"type 없음/잘못됨: {rel} (type: {n['type'] or '-'})")
        if not n["sources"]:
            issues.append(f"출처 없음: {rel}")
        for s in n["sources"]:
            if not (root / s).exists():
                issues.append(f"출처 파일 없음: {rel} → {s}")
        if name not in linked:
            issues.append(f"고립 노트(연결 없음): {rel}")
        if INDEX in notes and name not in index_links:
            issues.append(f"목차 누락: {rel}")
    if notes and INDEX not in notes:
        issues.append("graph/_index.md 없음")
    return issues


def stats(notes):
    es = edges(notes)
    deg = {}
    for a, b in es:
        deg[a] = deg.get(a, 0) + 1
        deg[b] = deg.get(b, 0) + 1
    by_type = {}
    for name, n in notes.items():
        if name != INDEX:
            by_type[n["type"] or "-"] = by_type.get(n["type"] or "-", 0) + 1
    top = sorted(deg.items(), key=lambda x: -x[1])[:10]
    return {"notes": sum(by_type.values()), "edges": len(es), "by_type": by_type, "top": top}


def to_graph_json(notes, root=ROOT):
    es = edges(notes)
    deg = {}
    for a, b in es:
        deg[a] = deg.get(a, 0) + 1
        deg[b] = deg.get(b, 0) + 1
    nodes = [{"id": name, "type": n["type"], "status": n["status"], "degree": deg.get(name, 0),
              "color": TYPE_COLORS.get(n["type"], "#888888"),
              "path": str(n["path"].relative_to(root)) if n["path"].is_relative_to(root) else str(n["path"]),
              "sources": n["sources"]}
             for name, n in notes.items() if name != INDEX]
    return {"nodes": nodes, "edges": [{"source": a, "target": b} for a, b in es], "colors": TYPE_COLORS}


HTML = """<!DOCTYPE html>
<html lang="ko"><head><meta charset="utf-8"><title>나의 지식그래프</title>
<style>
 body{margin:0;font-family:-apple-system,"Apple SD Gothic Neo","Malgun Gothic",sans-serif;background:#fafafa;color:#222}
 header{padding:10px 16px;border-bottom:1px solid #e3e3e3;background:#fff;display:flex;gap:16px;align-items:center;flex-wrap:wrap}
 header h1{font-size:16px;margin:0} .lg{display:flex;gap:12px;font-size:13px;flex-wrap:wrap}
 .lg span{display:inline-flex;align-items:center;gap:4px;cursor:pointer} .lg i{width:10px;height:10px;border-radius:50%;display:inline-block}
 .lg span.off{opacity:.3} input{padding:4px 8px;border:1px solid #ccc;border-radius:4px}
 #wrap{display:flex;height:calc(100vh - 50px)} #cw{flex:1;min-width:0;position:relative} canvas{position:absolute;inset:0;width:100%;height:100%;display:block} #info{width:300px;padding:14px;border-left:1px solid #e3e3e3;background:#fff;font-size:13px;overflow:auto}
 #info h2{font-size:15px;margin:0 0 6px} #info code{font-size:12px;background:#f2f2f2;padding:1px 4px;border-radius:3px;word-break:break-all}
</style></head><body>
<header><h1>나의 지식그래프</h1><div class="lg" id="lg"></div><input id="q" placeholder="노트 찾기"><span id="cnt" style="font-size:12px;color:#666"></span></header>
<div id="wrap"><div id="cw"><canvas id="c"></canvas></div><div id="info">노드를 누르면 연결과 출처가 보입니다. 드래그로 옮기고, 휠로 확대합니다.</div></div>
<script>
const G = __DATA__;
const cv=document.getElementById('c'), ctx=cv.getContext('2d'), info=document.getElementById('info');
let W,H,scale=1,ox=0,oy=0; const hidden=new Set();
function size(){W=cv.width=cv.clientWidth*devicePixelRatio;H=cv.height=cv.clientHeight*devicePixelRatio}
size(); addEventListener('resize',size);
const N=G.nodes.map((n,i)=>({...n,x:W/2+Math.cos(i)*W/4*Math.random(),y:H/2+Math.sin(i)*H/4*Math.random(),vx:0,vy:0}));
const byId=Object.fromEntries(N.map(n=>[n.id,n]));
const E=G.edges.map(e=>({s:byId[e.source],t:byId[e.target]}));
document.getElementById('cnt').textContent=`노트 ${N.length} · 연결 ${E.length}`;
const lg=document.getElementById('lg');
for(const [t,c] of Object.entries(G.colors)){const s=document.createElement('span');s.innerHTML=`<i style="background:${c}"></i>${t}`;
 s.onclick=()=>{hidden.has(t)?hidden.delete(t):hidden.add(t);s.classList.toggle('off')};lg.appendChild(s)}
let sel=null, q='', drag=null, pan=null;
document.getElementById('q').oninput=e=>{q=e.target.value.trim().toLowerCase()};
const vis=n=>!hidden.has(n.type);
function step(){
 for(const a of N){if(!vis(a))continue;for(const b of N){if(a===b||!vis(b))continue;let dx=a.x-b.x,dy=a.y-b.y,d=Math.hypot(dx,dy)||1;const f=40000*devicePixelRatio/(d*d);a.vx+=dx/d*f;a.vy+=dy/d*f}}
 for(const e of E){if(!vis(e.s)||!vis(e.t))continue;let dx=e.t.x-e.s.x,dy=e.t.y-e.s.y,d=Math.hypot(dx,dy)||1;const f=(d-170*devicePixelRatio)*0.01;e.s.vx+=dx/d*f;e.s.vy+=dy/d*f;e.t.vx-=dx/d*f;e.t.vy-=dy/d*f}
 for(const n of N){n.vx+=(W/2-n.x)*0.0008;n.vy+=(H/2-n.y)*0.0008;if(n!==drag){n.x+=n.vx;n.y+=n.vy}n.vx*=0.85;n.vy*=0.85}
}
function draw(){
 ctx.setTransform(scale,0,0,scale,ox,oy);ctx.clearRect(-ox/scale,-oy/scale,W/scale,H/scale);
 const nb=sel?new Set(E.filter(e=>e.s===sel||e.t===sel).flatMap(e=>[e.s,e.t])):null;
 for(const e of E){if(!vis(e.s)||!vis(e.t))continue;const on=nb&&(e.s===sel||e.t===sel);ctx.strokeStyle=on?'#333':'rgba(0,0,0,.12)';ctx.lineWidth=on?2:1;ctx.beginPath();ctx.moveTo(e.s.x,e.s.y);ctx.lineTo(e.t.x,e.t.y);ctx.stroke()}
 for(const n of N){if(!vis(n))continue;const r=7+Math.sqrt(n.degree)*4, dim=(nb&&!nb.has(n))||(q&&!n.id.toLowerCase().includes(q));
  ctx.globalAlpha=dim?.2:1;ctx.fillStyle=n.color;ctx.beginPath();ctx.arc(n.x,n.y,r,0,7);ctx.fill();
  if(n===sel){ctx.strokeStyle='#000';ctx.lineWidth=2;ctx.stroke()}
  ctx.fillStyle='#222';ctx.font=`${12*devicePixelRatio/Math.min(scale,1)}px sans-serif`;ctx.fillText(n.id,n.x+r+3,n.y+4);ctx.globalAlpha=1}
}
let frame=0, userMoved=false;
function fit(){const v=N.filter(vis);if(!v.length)return;const pad=120*devicePixelRatio;
 const xs=v.map(n=>n.x),ys=v.map(n=>n.y),x0=Math.min(...xs),x1=Math.max(...xs),y0=Math.min(...ys),y1=Math.max(...ys);
 scale=Math.min(W/(x1-x0+2*pad),H/(y1-y0+2*pad),1.5);ox=W/2-(x0+x1)/2*scale;oy=H/2-(y0+y1)/2*scale}
(function loop(){step();if(!userMoved&&frame++<400)fit();draw();requestAnimationFrame(loop)})();
const pt=e=>{const b=cv.getBoundingClientRect();return{x:((e.clientX-b.left)*devicePixelRatio-ox)/scale,y:((e.clientY-b.top)*devicePixelRatio-oy)/scale}};
const hit=p=>N.find(n=>vis(n)&&Math.hypot(n.x-p.x,n.y-p.y)<10+Math.sqrt(n.degree)*4);
cv.onmousedown=e=>{userMoved=true;const p=pt(e),n=hit(p);if(n){drag=n;select(n)}else pan={x:e.clientX,y:e.clientY,ox,oy}};
onmousemove=e=>{if(drag){const p=pt(e);drag.x=p.x;drag.y=p.y}else if(pan){ox=pan.ox+(e.clientX-pan.x)*devicePixelRatio;oy=pan.oy+(e.clientY-pan.y)*devicePixelRatio}};
onmouseup=()=>{drag=null;pan=null};
cv.onwheel=e=>{e.preventDefault();userMoved=true;const k=e.deltaY<0?1.1:0.9;scale*=k};
function esc(s){return String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]))}
function select(n){sel=n;const nb=E.filter(e=>e.s===n||e.t===n).map(e=>e.s===n?e.t:e.s);
 info.innerHTML=`<h2>${esc(n.id)}</h2><div>${esc(n.type)}${n.status?' · '+esc(n.status):''} · 연결 ${nb.length}</div>
 <p>노트: <code>${esc(n.path)}</code></p><b>연결</b><ul>${nb.map(x=>`<li>${esc(x.id)} <small>(${esc(x.type)})</small></li>`).join('')}</ul>
 <b>출처</b><ul>${n.sources.map(s=>`<li><code>${esc(s)}</code></li>`).join('')}</ul>`}
</script></body></html>
"""


def write_html(notes, out=None):
    out = Path(out or GRAPH / "graph.html")
    data = json.dumps(to_graph_json(notes), ensure_ascii=False).replace("</", "<\\/")
    out.write_text(HTML.replace("__DATA__", data), encoding="utf-8")
    return out


def main(argv):
    cmd = argv[1] if len(argv) > 1 else "check"
    notes = load_notes()
    if cmd == "check":
        issues = check(notes)
        for i in issues:
            print("- " + i)
        print(f"\n노트 {len(notes) - (INDEX in notes)}개, 문제 {len(issues)}개")
        return 1 if issues else 0
    if cmd == "stats":
        s = stats(notes)
        print(f"노트 {s['notes']}개, 연결 {s['edges']}개")
        print("종류별:", ", ".join(f"{k} {v}" for k, v in sorted(s["by_type"].items())))
        print("연결 많은 노트:", ", ".join(f"{k}({v})" for k, v in s["top"]))
        return 0
    if cmd == "html":
        print(f"생성: {write_html(notes).relative_to(ROOT)}")
        return 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
