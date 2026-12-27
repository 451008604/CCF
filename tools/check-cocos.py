"""用独立浏览器配置检查 Cocos Web Desktop 调试包，不修改构建产物。"""
import http.server
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading

tools = Path(__file__).resolve().parent
build = Path(sys.argv[1]).resolve()
subprocess.run(['node', tools.parent / 'frontend/check.cjs', build], check=True)
browser = os.environ.get('CHROME_BIN', '/Applications/Chromium.app/Contents/MacOS/Chromium')
done = threading.Event()
results = []


class CheckServer(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(build), **kwargs)

    def log_message(self, *args):
        pass

    def do_GET(self):
        if self.path != '/':
            return super().do_GET()
        script = (tools / 'cocos-smoke.js').read_text()
        html = (build / 'index.html').read_text().replace('</body>', '<script>' + script + '</script></body>')
        self.send_response(200)
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.end_headers()
        self.wfile.write(html.encode())

    def do_POST(self):
        if self.path != '/__result':
            return self.send_error(404)
        results.append(self.rfile.read(min(int(self.headers['Content-Length']), 2048)).decode())
        self.send_response(204)
        self.end_headers()
        done.set()


with tempfile.TemporaryDirectory() as profile, http.server.ThreadingHTTPServer(('127.0.0.1', 0), CheckServer) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    process = subprocess.Popen([browser, '--headless', '--no-first-run', '--disable-background-networking',
                                '--user-data-dir=' + profile, 'http://127.0.0.1:%d/' % server.server_port])
    try:
        if not done.wait(45):
            raise SystemExit('Cocos 页面检查超时')
        if results[0] != 'CCF_COCOS_OK':
            raise SystemExit(results[0])
        print(results[0])
    finally:
        process.terminate()
        process.wait(timeout=10)
        server.shutdown()
