#!/usr/bin/env python3
"""YouTube에 쇼츠를 "비공개"로 올린다. 공개 전환은 사람이 YouTube Studio에서 한다.

  python scripts/youtube_upload.py auth                 # 처음 한 번: 브라우저에서 Google 로그인·허용
  python scripts/youtube_upload.py upload <slug>        # outputs/shorts/videos/<slug>.mp4 + .json
  python scripts/youtube_upload.py upload <slug> --dry-run
  python scripts/youtube_upload.py status               # 로그인 정보가 준비됐는지

준비물 (사람이 직접, 채팅에 붙여 넣지 않는다):
  1) Google Cloud 콘솔에서 프로젝트 만들기 → YouTube Data API v3 사용 설정
  2) OAuth 동의 화면 설정(외부, 테스트 사용자에 내 Google 계정 추가)
  3) 사용자 인증 정보 → OAuth 클라이언트 ID → "데스크톱 앱" → JSON 다운로드
  4) 그 파일을 ~/.ai-consultant-agents/youtube-client.json 으로 저장
토큰은 ~/.ai-consultant-agents/youtube-token.json 에만 저장된다(저장소 밖). 표준 라이브러리만 쓴다.
"""
import base64
import hashlib
import http.server
import json
import os
import secrets
import sys
import threading
import urllib.error
import urllib.parse
import urllib.request
import webbrowser
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HOME = Path(os.environ.get("AICA_HOME", Path.home() / ".ai-consultant-agents"))
CLIENT = HOME / "youtube-client.json"
TOKEN = HOME / "youtube-token.json"
SCOPE = "https://www.googleapis.com/auth/youtube.upload"
UPLOAD_URL = os.environ.get("YT_UPLOAD_URL", "https://www.googleapis.com/upload/youtube/v3/videos")
LOG = ROOT / "outputs/shorts/uploads.jsonl"


def load_client():
    if not CLIENT.is_file():
        sys.exit(f"OAuth 클라이언트 파일이 없습니다: {CLIENT}\n  사용법은 `python scripts/youtube_upload.py` 도움말을 보세요.")
    c = json.loads(CLIENT.read_text(encoding="utf-8"))
    c = c.get("installed") or c.get("web") or c
    for k in ("client_id", "client_secret"):
        if not c.get(k):
            sys.exit(f"클라이언트 파일에 {k}가 없습니다. '데스크톱 앱' 유형으로 만든 JSON인지 확인하세요.")
    c.setdefault("auth_uri", "https://accounts.google.com/o/oauth2/auth")
    c.setdefault("token_uri", "https://oauth2.googleapis.com/token")
    return c


def post_form(url, data):
    req = urllib.request.Request(url, data=urllib.parse.urlencode(data).encode(), method="POST",
                                 headers={"Content-Type": "application/x-www-form-urlencoded"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        sys.exit(f"토큰 요청 실패 HTTP {e.code}: {e.read().decode(errors='replace')[:300]}")


def save_token(tok):
    HOME.mkdir(parents=True, exist_ok=True)
    TOKEN.write_text(json.dumps(tok), encoding="utf-8")
    try:
        os.chmod(TOKEN, 0o600)
    except OSError:
        pass


def auth(open_browser=True):
    """설치형 앱 OAuth(루프백 + PKCE). 브라우저에서 허용하면 refresh token을 저장한다."""
    c = load_client()
    verifier = secrets.token_urlsafe(64)
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()
    state = secrets.token_urlsafe(16)
    got = {}

    class H(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            if q.get("state", [""])[0] != state:
                self.send_response(400); self.end_headers(); return
            got.update({k: v[0] for k, v in q.items()})
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.end_headers()
            self.wfile.write("<h2>완료. 이 창을 닫고 터미널로 돌아가세요.</h2>".encode())

        def log_message(self, *a):
            pass

    srv = http.server.HTTPServer(("127.0.0.1", 0), H)
    redirect = f"http://127.0.0.1:{srv.server_port}"
    url = c["auth_uri"] + "?" + urllib.parse.urlencode({
        "client_id": c["client_id"], "redirect_uri": redirect, "response_type": "code", "scope": SCOPE,
        "access_type": "offline", "prompt": "consent", "state": state,
        "code_challenge": challenge, "code_challenge_method": "S256",
    })
    print("브라우저에서 채널 주인 Google 계정으로 로그인하고 '허용'을 누르세요.\n(창이 안 뜨면 아래 주소를 직접 여세요)\n" + url)
    if open_browser:
        webbrowser.open(url)
    t = threading.Thread(target=lambda: [srv.handle_request() for _ in range(5) if not got], daemon=True)
    t.start()
    t.join(timeout=300)
    srv.server_close()
    if "code" not in got:
        sys.exit(f"승인을 받지 못했습니다: {got.get('error', '시간 초과')}")
    tok = post_form(c["token_uri"], {"code": got["code"], "client_id": c["client_id"], "client_secret": c["client_secret"],
                                      "redirect_uri": redirect, "grant_type": "authorization_code", "code_verifier": verifier})
    if not tok.get("refresh_token"):
        sys.exit("refresh token을 받지 못했습니다. 다시 실행하세요.")
    save_token({"refresh_token": tok["refresh_token"], "scope": tok.get("scope", SCOPE)})
    print(f"✓ 로그인 정보 저장: {TOKEN}")


def access_token():
    if not TOKEN.is_file():
        sys.exit("로그인 정보가 없습니다. 먼저 `python scripts/youtube_upload.py auth` 를 실행하세요.")
    c = load_client()
    rt = json.loads(TOKEN.read_text(encoding="utf-8"))["refresh_token"]
    tok = post_form(c["token_uri"], {"refresh_token": rt, "client_id": c["client_id"], "client_secret": c["client_secret"],
                                      "grant_type": "refresh_token"})
    return tok["access_token"]


def body_from_meta(meta):
    return {
        "snippet": {
            "title": meta["title"][:100],
            "description": meta["description"][:5000],
            "tags": meta.get("tags", [])[:15],
            "categoryId": str(meta.get("category_id", "28")),
            "defaultLanguage": meta.get("language", "en"),
            "defaultAudioLanguage": meta.get("language", "en"),
        },
        "status": {
            # 안전장치: 이 스크립트는 공개(public)로 올리지 않는다.
            "privacyStatus": "unlisted" if meta.get("privacy") == "unlisted" else "private",
            "selfDeclaredMadeForKids": bool(meta.get("made_for_kids", False)),
            "containsSyntheticMedia": bool(meta.get("synthetic_media", False)),
        },
    }


def upload(slug, dry_run=False):
    vids = ROOT / "outputs/shorts/videos"
    video, meta_p = vids / f"{slug}.mp4", vids / f"{slug}.json"
    if not (video.is_file() and meta_p.is_file()):
        sys.exit(f"영상 또는 메타데이터가 없습니다: {video}, {meta_p}")
    meta = json.loads(meta_p.read_text(encoding="utf-8"))
    body = body_from_meta(meta)
    if dry_run:
        print(json.dumps(body, ensure_ascii=False, indent=1))
        print(f"(dry-run) {video.name} {video.stat().st_size / 1e6:.1f}MB — 실제로 올리지 않았습니다")
        return None
    token = access_token()
    size = video.stat().st_size
    req = urllib.request.Request(UPLOAD_URL + "?uploadType=resumable&part=snippet,status", method="POST",
                                 data=json.dumps(body).encode(),
                                 headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json; charset=UTF-8",
                                          "X-Upload-Content-Type": "video/mp4", "X-Upload-Content-Length": str(size)})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            location = r.headers["Location"]
        with open(video, "rb") as f:
            put = urllib.request.Request(location, data=f.read(), method="PUT",
                                         headers={"Authorization": f"Bearer {token}", "Content-Type": "video/mp4"})
        with urllib.request.urlopen(put, timeout=600) as r:
            res = json.loads(r.read())
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")[:500]
        hint = " (하루 업로드 한도 초과일 수 있습니다)" if "quota" in msg.lower() else ""
        sys.exit(f"업로드 실패 HTTP {e.code}{hint}: {msg}")
    vid = res.get("id")
    status = res.get("status", {}).get("privacyStatus")
    LOG.parent.mkdir(parents=True, exist_ok=True)
    import datetime
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(json.dumps({"ts": datetime.datetime.now().isoformat(timespec="seconds"), "slug": slug, "video_id": vid,
                            "privacy": status, "title": meta["title"]}, ensure_ascii=False) + "\n")
    print(f"✓ 업로드 완료({status}): https://studio.youtube.com/video/{vid}/edit")
    print(f"RESULT=uploaded {vid}")
    return vid


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    cmd = argv[0]
    if cmd == "auth":
        auth(open_browser="--no-browser" not in argv)
    elif cmd == "status":
        print(f"클라이언트 파일: {'있음' if CLIENT.is_file() else '없음'} ({CLIENT})")
        print(f"로그인 정보:     {'있음' if TOKEN.is_file() else '없음'} ({TOKEN})")
    elif cmd == "upload" and len(argv) >= 2:
        upload(argv[1], dry_run="--dry-run" in argv)
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
