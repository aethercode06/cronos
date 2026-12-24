"""Los créditos que se leen en el juego (greywood/creditos.json): python3 tools/greywood/creditos.py   (desde engine/)"""
import json, re, glob, os
G = ' '.join(open(f, encoding='utf8').read() for f in glob.glob('greywood/*.gd')+glob.glob('greywood/*.json')+glob.glob('greywood/madre/*.gd')+glob.glob('greywood/damian/*.gd')+glob.glob('greywood/evan/*') if f.endswith(('.gd', '.json')) and 'creditos' not in f)
usadas = set(re.findall(r'[A-Za-z0-9_]{4,}', G)); A = {}
for f in ('greywood/objetos/creditos.json', 'zarek/objetos/creditos.json'):
    for q in json.load(open(f)):
        if q.get('licencia') == 'propia' or not q.get('autor'): continue
        if q['clave'] in usadas or f.startswith('greywood'): A.setdefault(q['autor'], set()).add(q['nombre'].strip())
L = ['# GREYWOOD: La cena', 'Un juego de Aether Code.', 'Dirección, historia y diseño: César de los Santos Rivera.', '',
     '# Música', 'Compuesta para el juego e interpretada con VSCO 2 Community Edition, de Versilian Studios (CC0).', '',
     '# Personajes', 'Cuerpos hechos a partir de MakeHuman / MPFB (CC0). Parte del movimiento viene de la base de capturas de Carnegie Mellon University (mocap.cs.cmu.edu), creada con financiación de NSF EIA-0196217, y de Mixamo.', '',
     '# Sonidos', 'Google Sound Library (CC BY 4.0). Freesound: grabaciones CC0. OpenGameArt: Little Robot Sound Factory (CC BY 3.0), Iwan «qubodup» Gabovitch (CC BY 3.0), independent.nu, laleksic, w.forster.1, Cough-E, rubberduck, StarNinjas, yd, Paul Wortmann, congusbongus, Cleyton Kauffman (CC0), Q009 (CC BY-SA 3.0) y varios autores de pasos de Freesound (CC BY 3.0). Todos editados.', '',
     '# Texturas y cielos', 'ambientCG y Poly Haven (CC0).', '', '# Modelos', 'De Sketchfab, a través de Objaverse, con licencia CC BY 4.0 (creativecommons.org/licenses/by/4.0). Adaptados: medidas, texturas y número de caras.']
for a in sorted(A, key=str.lower): L.append(f'{a}: '+', '.join(sorted(A[a])))
L += ['', '# Hecho con', 'Aether Engine, sobre Godot Engine (licencia MIT, godotengine.org/license). Blender.']
json.dump(L, open('greywood/creditos.json', 'w', encoding='utf8'), ensure_ascii=False, indent=0); print(len(A), 'autores', len(L), 'renglones')
