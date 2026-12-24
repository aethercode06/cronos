"""python3 tools/greywood/apk.py <n>: prepara el proyecto para exportar GREYWOOD como aplicación propia (com.aethercode.greywood). Lo usa
.github/workflows/greywood_apk.yml. No se guarda en el repositorio: project.godot y export_presets.cfg en main son los de Zarek y los demás."""
import sys, re, os
n = sys.argv[1]; E = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'); p = E+'/export_presets.cfg'; s = open(p).read()
i = s.index('[preset.1]'); j = s.find('[preset.2]', i); seg = s[i:j if j > 0 else len(s)]
JS = ','.join(['idiomas/*']+[f'{d}/*.json' for d in ('greywood', 'greywood/evan', 'greywood/objetos', 'greywood/madre', 'greywood/damian', 'greywood/amigos', 'greywood/hogar', 'zarek/modelos', 'zarek/plano', 'zarek/objetos', 'zarek/muebles', 'zarek/pinturas', 'zarek/arboles', 'zarek/armas')])
for a, b in (('[preset.1', '[preset.9'), ('name="Android Zarek"', 'name="Android Greywood"'), ('custom_features="zarek"', 'custom_features="greywood"'), ('com.aethercode.zarek', 'com.aethercode.greywood'), ('package/name="La Sombra de Zarek"', 'package/name="GREYWOOD"'), ('LaSombraDeZarek.apk', 'GREYWOOD.apk'),
             ('res://zarek/icono/icono_192.png', 'res://greywood/icono/icono_192.png'), ('res://zarek/icono/icono_432.png', 'res://greywood/icono/icono_432.png'), ('res://zarek/icono/fondo_432.png', 'res://greywood/icono/fondo_432.png')):
    assert a in seg, a; seg = seg.replace(a, b)
seg = re.sub(r'include_filter=".*"', f'include_filter="{JS}"', seg, count=1); seg = re.sub(r'exclude_filter=".*"', 'exclude_filter="tests/*,chronos/*,demo/*,assets/chronos/*,tools/*,plantillas/*,editor/*"', seg, count=1)
seg = re.sub(r'version/code=\d+', f'version/code={n}', seg); seg = re.sub(r'version/name=".*"', f'version/name="1.0.{n}"', seg); seg = seg.replace('permissions/vibrate=true', 'permissions/vibrate=true\npermissions/access_network_state=true\npermissions/post_notifications=true')
s = s[:i]+s[i:j if j > 0 else len(s)].rstrip()+'\n\n'+seg+('' if j < 0 else s[j:]); s = s.replace('[preset.9', '[preset.%d' % len(set(re.findall(r'\[preset\.(\d+)\]', s.replace('[preset.9', '[preset_')))))
open(p, 'w').write(s); p = E+'/project.godot'; s = open(p).read()
s = s.replace('config/name.zarek=', 'config/name.greywood="GREYWOOD"\nrun/main_scene.greywood="res://greywood/arranque.tscn"\nconfig/name.zarek=', 1); s = s.replace('[application]\n', f'[application]\n\nconfig/version="{n}"', 1) if 'config/version' not in s else re.sub(r'config/version=".*"', f'config/version="{n}"', s)
open(p, 'w').write(s); print('listo', n, re.findall(r'\[preset\.\d+\]', open(E+'/export_presets.cfg').read()))
