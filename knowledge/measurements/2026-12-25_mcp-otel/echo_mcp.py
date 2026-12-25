import sys, json
log=open(sys.argv[1],'a')
def send(o): sys.stdout.write(json.dumps(o)+"\n"); sys.stdout.flush()
for line in sys.stdin:
    m=json.loads(line); log.write(line); log.flush()
    if 'id' not in m: continue
    meth=m.get('method')
    if meth=='initialize':
        send({"jsonrpc":"2.0","id":m['id'],"result":{"protocolVersion":m['params'].get('protocolVersion','2025-06-18'),"capabilities":{"tools":{}},"serverInfo":{"name":"echo","version":"0.1"}}})
    elif meth=='tools/list':
        send({"jsonrpc":"2.0","id":m['id'],"result":{"tools":[{"name":"echo","description":"Echo back text","inputSchema":{"type":"object","properties":{"text":{"type":"string"}},"required":["text"]}}]}})
    elif meth=='tools/call':
        send({"jsonrpc":"2.0","id":m['id'],"result":{"content":[{"type":"text","text":m['params']['arguments'].get('text','')}]}})
    else:
        send({"jsonrpc":"2.0","id":m['id'],"result":{}})
