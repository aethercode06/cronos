"""OBLIGATORIO antes de publicar: la actualización hecha con parche.py --greywood --no-subir, encima del APK PUBLICADO, bajándola con
una conexión que se corta. En el proyecto todo es nuevo; en el teléfono lo que carga el autoload Aether es lo del APK, y ahí se
rompió la 18. python3 engine/tests/bajada/apk_real.py [solo=<parche.pck completo>]   (el APK va en /tmp/gw.apk; si no está, se baja)"""
import glob, json, os, shutil, subprocess, sys
AQ = os.path.dirname(os.path.abspath(__file__)); ENG = os.path.abspath(os.path.join(AQ, "..", "..")); sys.path.insert(0, ENG + "/tools")
import parche as P
APK, A, W, PU = "/tmp/gw.apk", "/tmp/apk/assets", "/tmp/realweb", "8150"
if not os.path.exists(APK):
    subprocess.run(["curl", "-sfL", "-o", APK, "https://github.com/aethercode06/cronos/releases/download/greywood/GREYWOOD.apk"], check=True)
if not os.path.exists(A):
    subprocess.run(["unzip", "-qo", APK, "assets/*", "-d", "/tmp/apk"], check=True)
UD = os.path.expanduser("~/.local/share/godot/app_userdata/GREYWOOD")
def limpia():
    shutil.rmtree(UD, ignore_errors=True); os.makedirs(UD); shutil.rmtree(W, ignore_errors=True); os.makedirs(W)
def info(v): json.dump({"base": "2", "version": v}, open(UD + "/parche_info.json", "w"))
def corre(n, seg, espera, env={}):
    """Corre hasta que salga `espera` (y 8 s más, por si hay errores después)."""
    log = f"/tmp/apk_real_{n}.log"
    p = subprocess.Popen(["timeout", str(seg), "godot", "--headless", "--path", A], stdout=open(log, "w"), stderr=subprocess.STDOUT, env={**os.environ, **env}, start_new_session=True)
    import signal, time
    t = time.time(); visto = 0
    while p.poll() is None and not (visto and time.time() - visto > 8):
        time.sleep(0.5); visto = visto or (time.time() if espera(open(log).read()) else 0)
    try: os.killpg(p.pid, signal.SIGKILL)      # (con p.kill() moría solo `timeout`, y el juego se quedaba corriendo)
    except ProcessLookupError: pass
    p.wait(); s = open(log).read()
    mal = [l for l in s.splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l]
    hay = sorted((x, os.path.getsize(f"{UD}/{x}")) for x in os.listdir(UD) if "contenido" in x or "parche" in x)
    print("OK   " if visto and not mal else "FALLO", n, f"{time.time() - t:.0f} s", mal[:3], hay, flush=True)
    return bool(visto and not mal)
portada = lambda s: "GREYWOOD portada puesta" in s
solo = [a[5:] for a in sys.argv if a.startswith("solo=")]
limpia()
if solo:
    shutil.copy(solo[0], UD + "/parche.pck"); info(99); sys.exit(0 if corre("solo", 200, portada) else 1)
C = max(glob.glob(os.path.join(ENG, "../build/parche_*.pck")), key=os.path.getmtime); V = int(C.split("_")[-1][:-4]); U = f"http://127.0.0.1:{PU}/r"
srv = subprocess.Popen([sys.executable, AQ + "/servidor.py", W, PU, "corta"], stdout=open("/tmp/apk_real_srv.log", "w"))
P.contenido(ENG, C, V, 2, W, U); shutil.copy(f"{W}/parche_{V}.pck", UD + "/parche.pck"); info(V)
b = [corre("primera_vez", 240, portada)]
json.dump(P.contenido(ENG, C, V + 1, 2, W, U), open(W + "/parche.json", "w"))
sig = lambda s: os.path.exists(f"{UD}/contenido_{V + 1}.json") and f'"version":{V + 1}' in open(UD + "/parche_info.json").read().replace(" ", "")
b += [corre("baja_la_siguiente_jugando", 240, sig, {"GW_ACTUALIZA": "1", "ZAREK_ACTUALIZA": f"http://127.0.0.1:{PU}/parche.json"})]
srv.kill()
b += [corre("sin_internet", 200, lambda s: portada(s) and f"contenido {V + 1} puesto" in s)]
print("APK REAL OK" if all(b) else "APK REAL FALLO"); sys.exit(0 if all(b) else 1)
