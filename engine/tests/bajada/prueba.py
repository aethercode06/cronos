"""Prueba entera de la bajada de GREYWOOD con un juego de mentira y un servidor que corta (python3 engine/tests/bajada/prueba.py):
arranque (como el del APK) -> puente -> contenido -> juego."""
import json, os, shutil, subprocess, sys, time
AQ = os.path.dirname(os.path.abspath(__file__)); ENG = os.path.abspath(os.path.join(AQ, "..", ".."))
sys.path.insert(0, os.path.join(ENG, "tools"))
import parche as P
T = "/tmp/bajada_prueba"; shutil.rmtree(T, ignore_errors=True); W = T + "/web"; os.makedirs(W)
PRE = '[preset.0]\n\nname="L"\nplatform="Linux"\nrunnable=true\nexport_filter="all_resources"\ninclude_filter="*.bin"\nexclude_filter=""\nexport_path=""\nscript_export_mode=2\n\n[preset.0.options]\n\ntexture_format/s3tc_bptc=true\ntexture_format/etc2_astc=true\n'
def proyecto(v):
    d = f"{T}/p{v}"; os.makedirs(d + "/greywood")
    open(d + "/project.godot", "w").write('config_version=5\n[application]\nconfig/name="prueba_bajada"\nconfig/version="2"\nrun/main_scene="res://arranque.tscn"\n')
    open(d + "/export_presets.cfg", "w").write(PRE)
    open(d + "/arranque.tscn", "w").write('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://arranque.gd" id="1"]\n[node name="A" type="Node"]\nscript = ExtResource("1")\n')
    open(d + "/arranque.gd", "w").write('extends Node\nfunc _ready():\n\tif FileAccess.file_exists("user://parche.pck"): print("ARRANQUE parche ", ProjectSettings.load_resource_pack("user://parche.pck", true))\n\tget_tree().change_scene_to_file.call_deferred("res://greywood/greywood.tscn")\n')
    open(d + "/greywood/greywood.tscn", "w").write('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://greywood/greywood.gd" id="1"]\n[node name="G" type="Node3D"]\nscript = ExtResource("1")\n')
    open(d + "/greywood/greywood.gd", "w").write(f'extends Node3D\nstatic var veces := 0\nfunc _ready():\n\tveces += 1\n\tprint("JUEGO v{v} meta ", Engine.get_meta("gw_contenido", 0), " sigue ", Engine.has_meta("gw_bajada"))\n\tif veces == 1: get_tree().reload_current_scene.call_deferred()\n\telse: get_tree().quit()\n')
    if v: open(d + "/greywood/grande.bin", "wb").write(os.urandom(28_000_000) + b"casa " * 4_000_000)
    r = subprocess.run(["godot", "--headless", "--path", d, "--import"], capture_output=True, text=True)
    r = subprocess.run(["godot", "--headless", "--path", d, "--export-pack", "L", f"{T}/v{v}.pck"], capture_output=True, text=True)
    assert os.path.exists(f"{T}/v{v}.pck"), r.stdout + r.stderr
proyecto(0); proyecto(19); proyecto(20)
UD = os.path.expanduser("~/.local/share/godot/app_userdata/prueba_bajada")
def corre(seg=120, mata=None):
    p = subprocess.Popen(["godot", "--headless", "--main-pack", f"{T}/v0.pck"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, cwd=T)
    try: s = p.communicate(timeout=mata or seg)[0]
    except subprocess.TimeoutExpired: p.kill(); s = p.communicate()[0]; s += "" if mata else "\nTIEMPO AGOTADO"
    return "\n".join(l for l in s.splitlines() if any(k in l for k in ("ARRANQUE", "JUEGO", "contenido", "ERROR", "TIEMPO", "rror")))
def prepara(v, puerto): 
    j = P.contenido(ENG, f"{T}/v{v}.pck", v, 2, W, f"http://127.0.0.1:{puerto}/r"); shutil.copy(f"{W}/parche_{v}.pck", UD + "/parche.pck"); return j
def ficheros(): return sorted((n, os.path.getsize(UD + "/" + n)) for n in os.listdir(UD) if "contenido" in n or "nuevo" in n)
bien = True
for k, modo in enumerate(sys.argv[1:] or ["bien", "corta", "mudo", "sinrango", "roto", "matar"]):
    puerto = 8101 + k; shutil.rmtree(UD, ignore_errors=True); os.makedirs(UD)
    s = subprocess.Popen([sys.executable, AQ + "/servidor.py", W, str(puerto), "corta" if modo == "matar" else modo], stdout=open(f"{T}/{modo}.log", "w"))
    j = prepara(19, puerto); t = time.time()
    if modo == "matar":                  # se cierra el juego de golpe tres veces a media bajada
        for m in (1.5, 1.5, 1.5): corre(mata=m); print("   matado:", ficheros())
    out = corre(); seg = time.time() - t; s.kill(); s.wait()
    ult = open(f"{T}/{modo}.log").read().strip().splitlines()
    ok = out.count("JUEGO v19 meta 19") == 2 and [n for n, _ in ficheros()] == ["contenido_19.json", "contenido_19.pck"]
    out2 = corre()                       # sin servidor (sin internet): se abre igual
    ok = ok and out2.count("JUEGO v19 meta 19") == 2
    bien = bien and ok
    print(modo, "OK" if ok else "FALLO", f"{seg:.1f} s · pesa {j['contenido']['tam']/1e6:.1f} MB ·", ult[-1] if ult else "", "" if ok else out + "\n--\n" + out2 + str(ficheros()), flush=True)
print("BAJADA OK" if bien else "BAJADA FALLO")
