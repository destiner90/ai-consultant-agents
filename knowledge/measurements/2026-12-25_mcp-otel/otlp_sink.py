import http.server, json, sys
log=open(sys.argv[1],'a')
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        b=self.rfile.read(int(self.headers.get('content-length',0)))
        log.write(json.dumps({"path":self.path,"ctype":self.headers.get('content-type'),"bytes":len(b),"body":b.decode('utf-8','replace')})+"\n"); log.flush()
        self.send_response(200); self.send_header('content-type','application/json'); self.end_headers(); self.wfile.write(b'{}')
    def log_message(self,*a): pass
http.server.HTTPServer(('127.0.0.1',4318),H).serve_forever()
