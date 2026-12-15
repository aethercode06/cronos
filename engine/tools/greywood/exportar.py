import os, base64, time
from playwright.sync_api import sync_playwright
RAIZ = '/tmp/p3d/node_modules/three'; SAL = '/tmp/gw/exp/salida'; os.makedirs(SAL, exist_ok=True)
def ruta(route):
    url = route.request.url
    if 'cdn.jsdelivr.net/npm/three@0.160.0/' in url: route.fulfill(path=os.path.join(RAIZ, url.split('three@0.160.0/')[1]), content_type='application/javascript')
    else: route.continue_()
with sync_playwright() as p:
    b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
    pg = b.new_page(viewport={'width': 400, 'height': 300})
    pg.on('console', lambda m: print('console', m.type, m.text[:300]) if m.type in ('error',) else None)
    pg.on('pageerror', lambda e: print('ERROR', e))
    pg.route('**/*', ruta); pg.goto('file:///tmp/gw/exp/exportar.html')
    pg.wait_for_function('window.__listo === true || document.getElementById("carga")?.textContent.startsWith("Error")', timeout=120000)
    out = pg.evaluate('window.__exportar()')
    for k, v in out.items():
        open(os.path.join(SAL, k), 'wb').write(base64.b64decode(v))
        print(k, len(base64.b64decode(v)) // 1024, 'KB')
    b.close()
