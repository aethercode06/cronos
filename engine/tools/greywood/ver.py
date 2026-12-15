# Abre el plano con three.js local (la red no llega al CDN) y saca fotos de varias vistas.
import sys, os, time
from playwright.sync_api import sync_playwright
RAIZ = '/tmp/p3d/node_modules/three'
html = sys.argv[1]; sal = sys.argv[2]; vistas = sys.argv[3].split(',')
os.makedirs(sal, exist_ok=True)
def ruta(route):
    url = route.request.url
    if 'cdn.jsdelivr.net/npm/three@0.160.0/' in url:
        rel = url.split('three@0.160.0/')[1]
        route.fulfill(path=os.path.join(RAIZ, rel), content_type='application/javascript')
    else:
        route.continue_()
with sync_playwright() as p:
    b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
    pg = b.new_page(viewport={'width': int(os.environ.get('VW', 412)), 'height': int(os.environ.get('VH', 860))}, device_scale_factor=1.5, is_mobile=True, has_touch=True)
    errores = []
    pg.on('pageerror', lambda e: errores.append(str(e)))
    pg.on('console', lambda m: errores.append('console ' + m.type + ': ' + m.text) if m.type in ('error', 'warning') or 'construida' in m.text else None)
    pg.route('**/*', ruta)
    pg.goto('file://' + html)
    pg.wait_for_function('window.__listo === true || document.getElementById("carga")?.textContent.startsWith("Error")', timeout=120000)
    print('carga:', pg.evaluate('document.getElementById("carga") ? document.getElementById("carga").textContent : "ok"'))
    for v in vistas:
        partes = v.split(':')
        if partes[0] == 'tap':
            pg.evaluate("([k]) => [...document.querySelectorAll('#niveles button')].find(x=>x.dataset.k===k).click()", [partes[1]])
            time.sleep(1.5)
            x, y = [float(q) for q in partes[2].split('/')]
            pg.mouse.click(x, y); time.sleep(0.6)
            pg.screenshot(path=os.path.join(sal, v.replace(':', '_').replace('/', '_') + '.png'))
            continue
        if partes[0] == 'walk':
            pg.evaluate("([k]) => { [...document.querySelectorAll('#niveles button')].find(x=>x.dataset.k===k).click(); [...document.querySelectorAll('#opciones button')].find(x=>x.dataset.k==='caminar').click(); }", [partes[1]])
            time.sleep(1.0)
            if len(partes) > 2:
                pg.keyboard.down(partes[2]); time.sleep(float(partes[3])); pg.keyboard.up(partes[2]); time.sleep(0.5)
            pg.screenshot(path=os.path.join(sal, v.replace(':', '_') + '.png'))
            pg.evaluate("[...document.querySelectorAll('#opciones button')].find(x=>x.dataset.k==='caminar').click()")
            continue
        pg.evaluate("""([k, extra]) => { const b=[...document.querySelectorAll('#niveles button')].find(x=>x.dataset.k===k); if (b) b.click();
            if (extra==='real') [...document.querySelectorAll('#opciones button')].find(x=>x.dataset.k==='estilo').click(); }""", [partes[0], partes[1] if len(partes) > 1 else ''])
        time.sleep(2.0)
        if len(partes) > 2:   # cámara a mano: x,y,z,tx,ty,tz
            pg.evaluate("(c)=>{window.__cam(c)}", [float(x) for x in partes[2].split('/')])
            time.sleep(0.6)
        pg.screenshot(path=os.path.join(sal, v.replace(':', '_').replace('/', '_') + '.png'))
        if len(partes) > 1 and partes[1] == 'real':
            pg.evaluate("[...document.querySelectorAll('#opciones button')].find(x=>x.dataset.k==='estilo').click()")
    print('\n'.join(errores[:20]) or 'sin errores')
    b.close()
