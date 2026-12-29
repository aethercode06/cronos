"""Servidor malo para probar la bajada: python3 servidor.py <carpeta> <puerto> <modo>
 modo: bien | corta (corta cada 0,3-6 MB) | mudo (a veces deja de mandar sin cortar) | sinrango (ignora Range y corta las 2 primeras) | roto (cambia bytes la 1.ª vez)
 Las rutas /r/… redirigen (como GitHub)."""
import http.server, os, random, socketserver, sys, time
D, P, M = sys.argv[1], int(sys.argv[2]), sys.argv[3]
random.seed(4); n = 0; mandado = 0
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass
    def do_GET(self):
        global n, mandado
        r = self.path.split("?")[0]
        if r.startswith("/r/"):
            self.send_response(302); self.send_header("Location", f"http://127.0.0.1:{P}/{r[3:]}"); self.send_header("Content-Length", "0"); self.end_headers(); return
        f = os.path.join(D, os.path.basename(r))
        if not os.path.exists(f): self.send_error(404); return
        b = open(f, "rb").read(); a = 0; rg = self.headers.get("Range"); gwz = f.endswith(".gwz")
        if gwz: n += 1
        if rg and M != "sinrango": a = int(rg.split("=")[1].split("-")[0])
        self.send_response(206 if rg and M != "sinrango" else 200)
        if rg and M != "sinrango": self.send_header("Content-Range", f"bytes {a}-{len(b)-1}/{len(b)}")
        self.send_header("Content-Length", str(len(b) - a)); self.end_headers()
        if gwz and M == "roto" and n == 1: b = bytearray(b); b[len(b)//2] ^= 255
        tope = len(b)
        if gwz and (M in ("corta", "mudo") or M == "sinrango" and n < 3): tope = min(len(b), a + random.randint(300_000, 6_000_000))
        try:
            while a < tope:
                self.wfile.write(b[a:min(a+65536, tope)]); mandado += min(a+65536, tope) - a if gwz else 0; a += 65536
                if gwz: time.sleep(0.001)
            self.wfile.flush()
            if gwz: print(f"conexion {n} mandado {mandado/1e6:.1f} MB", flush=True)
            if tope < len(b):
                if M == "mudo" and n % 4 == 0: time.sleep(25)
                self.close_connection = True; self.connection.close()
        except OSError: pass
class S(socketserver.ThreadingMixIn, http.server.HTTPServer): daemon_threads = True; allow_reuse_address = True
S(("127.0.0.1", P), H).serve_forever()
