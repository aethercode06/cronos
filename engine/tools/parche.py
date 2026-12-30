#!/usr/bin/env python3
"""Parche de La Sombra de Zarek: empaqueta TODO lo que ha cambiado desde el último APK publicado (código, escenas,
sonidos, modelos…) en un .pck pequeño y lo sube a la release «zarek-parche». El juego (zarek/arranque.gd) lo descarga
al abrirse y lo aplica: no hace falta instalar un APK nuevo para cada cambio.

Uso (desde la raíz del repo, con el proyecto ya importado y los cambios hechos):
    python3 engine/tools/parche.py            # crea y sube el parche
    python3 engine/tools/parche.py --solo-ver # solo dice qué entraría
    python3 engine/tools/parche.py --greywood --no-subir # lo deja hecho en build/gw sin publicar nada

Los parches son acumulativos (cada uno lleva todo lo cambiado desde el APK). Lo que un parche NO puede cambiar
(project.godot, export_presets.cfg, el propio arranque) necesita un APK nuevo: el script avisa.
"""
import hashlib, json, os, re, struct, subprocess, sys, tempfile, urllib.request

REPO = "aethercode06/cronos"
GW = "--greywood" in sys.argv      # para la aplicación de GREYWOOD (release greywood); sin eso, la de Zarek
APP = "greywood" if GW else "zarek"
RAIZ = subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip()
ENG = os.path.join(RAIZ, "engine")
NO_VAN = ("tests/", "tools/", "chronos/", "demo/", "assets/chronos/", "keys/", "branding/", ".godot/", "plantillas/",
          "publicar/", "idiomas_src/",
          # (los brazos con manos no se usan desde que el juego va sin manos: el arranque del APK corta las
          # descargas a los 120 s, así que el parche tiene que ser pequeño)
          "zarek/objetos/agarres_ref/", "zarek/modelos/brazos_", "zarek/modelos/sofia_brazos", "zarek/modelos/agarres_ref")
NECESITAN_APK = ("project.godot", "export_presets.cfg", f"{APP}/arranque.gd", f"{APP}/arranque.tscn")


def sh(*a, **k):
    return subprocess.run(a, check=True, text=True, capture_output=True, **k).stdout


def gh_asset(tag, nombre):
    try:
        ids = sh("gh", "api", f"repos/{REPO}/releases/tags/{tag}", "--jq", f'.assets[]|select(.name=="{nombre}")|.id').split()
    except subprocess.CalledProcessError:
        return None
    if not ids:
        return None
    return subprocess.run(["gh", "api", "-H", "Accept: application/octet-stream", f"repos/{REPO}/releases/assets/{ids[0]}"],
                          check=True, capture_output=True).stdout


# GREYWOOD (29 dic 2026): el arranque del APK baja de un tirón y, si se corta, vuelve a empezar. Por eso parche_N.pck es ahora «el
# puente» (unos KB: greywood/puente/) y lo grande va aparte, contenido_N.gwz: comprimido y bajado por piezas que se continúan.
PUENTE = 1      # subirlo SOLO si cambia algo de greywood/puente/ que tenga que llegar por el arranque


def sha(r):
    h = hashlib.sha256()
    with open(r, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def comprime(pck, sale):
    import zstandard      # pip install --break-system-packages zstandard
    c = zstandard.ZstdCompressor(level=19)
    with open(pck, "rb") as f, open(sale, "wb") as g:
        g.write(b"GWZ1")
        for b in iter(lambda: f.read(1 << 20), b""):
            z = c.compress(b)
            g.write(struct.pack("<II", len(b), len(z)) + z)


def puente(eng, sale, ficha):
    """El parche que baja el arranque: solo greywood/puente/ y el .remap que pone esa escena en el sitio de greywood.tscn."""
    with tempfile.TemporaryDirectory() as t:
        json.dump(ficha, open(os.path.join(t, "ficha.json"), "w"))
        open(os.path.join(t, "remap"), "w").write('[remap]\n\npath="res://greywood/puente/puente.tscn"\n')
        P = "res://greywood/puente/"
        van = [["res://greywood/greywood.tscn.remap", os.path.join(t, "remap")], [P + "ficha.json", os.path.join(t, "ficha.json")],
               [P + "letra.ttf", os.path.join(ENG, "greywood/arte/IMFeENrm28P.ttf")]]
        van += [[P + n, os.path.join(ENG, "greywood/puente", n)] for n in ("puente.tscn", "puente.gd", "bajada.gd")]
        json.dump({"sale": sale, "van": van}, open(os.path.join(t, "pedido.json"), "w"))
        open(os.path.join(t, "project.godot"), "w").write("config_version=5\n")
        subprocess.run(["godot", "--headless", "--path", t, "-s", os.path.join(ENG, "tools/greywood/puente_pck.gd"), "--",
                        os.path.join(t, "pedido.json")], check=True, capture_output=True, timeout=120)
    assert os.path.getsize(sale) > 1000


def contenido(eng, pck, v, base, carpeta, raiz_url):
    """Del .pck completo saca contenido_v.gwz + parche_v.pck (el puente) y devuelve parche.json."""
    gwz = os.path.join(carpeta, f"contenido_{v}.gwz")
    comprime(pck, gwz)
    ficha = {"version": v, "url": f"{raiz_url}/contenido_{v}.gwz", "tam": os.path.getsize(gwz), "sha": sha(gwz),
             "tam_pck": os.path.getsize(pck), "sha_pck": sha(pck), "puente": PUENTE}
    p = os.path.join(carpeta, f"parche_{v}.pck")
    puente(eng, p, ficha)
    return {"base": str(base), "version": v, "url": f"{raiz_url}/parche_{v}.pck", "tam": os.path.getsize(p), "puente": PUENTE,
            "contenido": ficha}


def main():
    solo_ver = "--solo-ver" in sys.argv
    b = gh_asset(APP, "base.json")
    if not b:
        sys.exit("No encuentro base.json en la release «zarek»: hace falta un APK nuevo con el sistema de parches.")
    base = json.loads(b)
    commit = base["commit"]
    # cambiado desde el commit del APK (incluye lo que aún no está en un commit) + archivos nuevos sin seguimiento
    # (diff-index y no diff: en un clon parcial git diff se caía)
    subprocess.run(["git", "update-index", "-q", "--refresh"], cwd=RAIZ, capture_output=True)
    cambios = sh("git", "diff-index", "--name-only", commit, "--", "engine/", cwd=RAIZ).split()
    sueltos = sh("git", "ls-files", "--others", "--exclude-standard", "engine/", cwd=RAIZ).split()
    # las texturas que el importador saca de los modelos no están en el repositorio: si su modelo no ha cambiado, ya van (iguales) en el
    # APK y solo engordaban la descarga (7 MB)
    def modelo(c):
        d, n = os.path.split(c)
        l = [g for g in os.listdir(os.path.join(RAIZ, d)) if g.endswith(".glb") and n.startswith(g[:-4] + "_")]
        return os.path.join(d, max(l, key=len)) if l else ""
    ya = set(cambios) | set(sueltos)
    fuera = [c for c in sueltos if c.endswith((".jpg", ".png", ".webp", ".import")) and modelo(c) and modelo(c) not in ya]
    cambios += [c for c in sueltos if c not in fuera]
    if fuera:
        print(len(fuera), "texturas de modelos que no han cambiado, fuera")
    archivos, avisos = set(), []
    for c in cambios:
        rel = c[len("engine/"):]
        if rel in NECESITAN_APK:
            avisos.append(rel)
            continue
        if rel.startswith(NO_VAN) or rel.endswith((".md", ".py", ".blend", ".txt")) and not rel.startswith("zarek/sonidos"):
            continue
        if rel.endswith(".import"):
            rel = rel[:-len(".import")]
        if rel.endswith(".uid"):
            rel = rel[:-len(".uid")]
        if not os.path.exists(os.path.join(ENG, rel)):
            continue  # borrado: un parche no puede borrar (no pasa nada si queda el viejo)
        archivos.add("res://" + rel)
    if GW:
        archivos.add("res://greywood/greywood.tscn")      # siempre: el puente ocupa su sitio y el contenido tiene que devolverlo
    archivos = sorted(archivos)
    print(f"APK base n.º {base['base']} (commit {commit[:8]}) · {len(archivos)} archivos cambiados")
    for a in archivos:
        print("  ", a)
    if avisos:
        print("AVISO: estos cambios necesitan un APK nuevo (el parche no los lleva):", ", ".join(avisos))
    if solo_ver or not archivos:
        return
    # versión del parche: siempre más alta que cualquiera anterior, aunque cambie el APK. El arranque de los APK hasta
    # el 135 guarda en user://parche_info.json la versión del último parche y, al cambiar de APK, no la pone a cero:
    # quien pasó del 134 (actualización 18) al 135 nunca recibía las actualizaciones 1, 2… del 135 (2 > 18 es falso).
    # Por eso se numera seguido desde el 19 (VERSION_MIN) y nunca se vuelve a empezar.
    VERSION_MIN = 1 if GW else 19
    v = VERSION_MIN
    pj = gh_asset(APP + "-parche", "parche.json")
    if pj:
        viejo = json.loads(pj)
        v = max(int(viejo.get("version", 0)) + 1, VERSION_MIN)
    # preset temporal «Parche Zarek» copiado del de Android (mismas texturas, mismas opciones) con solo esos archivos
    ep = os.path.join(ENG, "export_presets.cfg")
    original = open(ep).read()
    try:
        i = original.index('name="Android Zarek"')
        ini = original.rfind("[preset.", 0, i)
        fin = original.find("[preset.", original.index("[preset.", i) + 1)  # salta el bloque .options
        seg = original[ini:fin if fin > 0 else len(original)]
        n = max(int(x) for x in re.findall(r"\[preset\.(\d+)\]", original)) + 1
        seg = re.sub(r"\[preset\.\d+\]", f"[preset.{n}]", seg, count=1)
        seg = re.sub(r"\[preset\.\d+\.options\]", f"[preset.{n}.options]", seg, count=1)
        seg = seg.replace('name="Android Zarek"', 'name="Parche Zarek"')
        lista = ", ".join(f'"{a}"' for a in archivos)
        seg = re.sub(r'export_filter="[^"]*"', f'export_filter="resources"\nexport_files=PackedStringArray({lista})', seg, count=1)
        seg = re.sub(r'include_filter="[^"]*"', 'include_filter=""', seg, count=1)
        open(ep, "w").write(original + "\n" + seg)
        os.makedirs(os.path.join(RAIZ, "build"), exist_ok=True)
        salida = os.path.join(RAIZ, "build", f"parche_{v}.pck")
        if os.path.exists(salida):
            os.remove(salida)
        r = subprocess.run(["godot", "--headless", "--path", ENG, "--export-pack", "Parche Zarek", salida],
                           capture_output=True, text=True, timeout=1200)
        if not os.path.exists(salida):
            print(r.stdout[-3000:], r.stderr[-2000:])
            sys.exit("No se pudo exportar el parche.")
    finally:
        open(ep, "w").write(original)
    tam = os.path.getsize(salida)
    print(f"Parche {v}: {tam / 1e6:.1f} MB")
    url = f"https://github.com/{REPO}/releases/download/{APP}-parche/parche_{v}.pck"
    info = {"base": str(base["base"]), "version": v, "url": url, "tam": tam, "commit": sh("git", "rev-parse", "HEAD", cwd=RAIZ).strip()}
    if GW:
        cont = os.path.join(RAIZ, "build", "gw")
        os.makedirs(cont, exist_ok=True)
        info = dict(contenido(ENG, salida, v, base["base"], cont, os.path.dirname(url)), commit=info["commit"])
        print(f"Puente {info['tam'] / 1e3:.0f} KB · contenido {info['contenido']['tam'] / 1e6:.1f} MB (de {tam / 1e6:.1f})")
    if "--no-subir" in sys.argv:
        json.dump(info, open(os.path.join(RAIZ, "build", "gw" if GW else ".", "parche.json"), "w"))
        return
    pj_path = os.path.join(RAIZ, "build", "parche.json")
    json.dump(info, open(pj_path, "w"))
    # la sesión no puede publicar releases: sube el parche troceado (<95 MB por archivo, límite de git) a la rama
    # zarek-parche-datos y el flujo zarek_parche.yml lo junta y lo publica en la release zarek-parche
    with tempfile.TemporaryDirectory() as tmp:
        os.makedirs(os.path.join(tmp, "partes"))
        os.makedirs(os.path.join(tmp, ".github", "workflows"))
        if GW:
            import shutil
            shutil.copy(os.path.join(cont, f"parche_{v}.pck"), tmp)
        with open(os.path.join(cont, f"contenido_{v}.gwz") if GW else salida, "rb") as f:
            k2 = 0
            while True:
                trozo = f.read(95 * 1024 * 1024)
                if not trozo:
                    break
                open(os.path.join(tmp, "partes", f"{k2:03d}"), "wb").write(trozo)
                k2 += 1
        json.dump(info, open(os.path.join(tmp, "parche.json"), "w"))
        flujo = os.path.join(RAIZ, ".github", "workflows", APP + "_parche.yml")
        open(os.path.join(tmp, ".github", "workflows", APP + "_parche.yml"), "w").write(open(flujo).read())
        url_remoto = sh("git", "remote", "get-url", "origin", cwd=RAIZ).strip()
        for c in (["git", "init", "-q"], ["git", "checkout", "-q", "-b", APP + "-parche-datos"],
                  ["git", "-c", "user.name=aether", "-c", "user.email=aether@local", "add", "-A"],
                  ["git", "-c", "user.name=aether", "-c", "user.email=aether@local", "commit", "-qm", f"Actualización {v} para el APK {base['base']}"],
                  ["git", "push", "-qf", url_remoto, APP + "-parche-datos"]):
            subprocess.run(c, cwd=tmp, check=True)
    print(f"Subido: parche {v} para el APK {base['base']}. En ~1 min GitHub lo publica; luego basta con cerrar y abrir el juego.")


if __name__ == "__main__":
    main()
