# Medir la casa en una gráfica de verdad

Aquí no hay gráfica: los tiempos del dibujo por software no dicen nada del teléfono. Las máquinas Mac de GitHub sí la tienen (Apple M1, dibuja por
baldosas como la del S23) y son gratis en repositorios públicos. No es el teléfono, pero dice qué pesa y cuánto se gana con cada arreglo.

1. Rama `mac-sonda` (vacía salvo esto): `corre.sh`, `sube.sh`, `abre.py`, `tareas.sh`, `mac.yml` en `.github/workflows/`, y en `tests/` los de aquí más
   los del juego de los que heredan: `gw_relato.gd/.tscn`, `atr_nodo.gd`, `atraviesa.gd`, `nat_nodo.gd`, `dedo.gd`. Cada push la lanza.
2. La versión que se mide es el APK publicado con un contenido encima (`c.gwz`, el publicado; `c21.gwz`, el nuevo). El nuevo se sube a la rama
   `mac-sonda-datos`: `python3 engine/tools/parche.py --greywood --no-subir` y copiar `build/gw/contenido_N.gwz`.
3. Lo que mide se va subiendo cada minuto a la rama `gw-mac-log-macos-15` (`grep MACG`), con fotos.

`mac_gpu4`: milisegundos por fotograma a 0,36 / 0,6 / 1 de la pantalla del S23, sin capas, sin sombras, y (con `MAC_CLASES`) cuánto pesa cada sombreado y
cada luz. `mac_gpu5`: lo mismo con la linterna moviéndose, lo que no depende de la resolución y qué se gana con cada variante del sombreado. `mac_gpu6`: lo que
cuesta fijo por fotograma (cielo, oclusión, partículas, personajes, capas…), separando lo que tarda el procesador en pedirlo, y una muestra de `sample`.

`mac_carga`: tres vueltas a la casa recién actualizado (cuántos sombreados se preparan jugando y cuánto tarda cada fotograma). `mac_persona`: juega como
una persona unos minutos. `mac_tiron`: lo mismo, y cada fotograma por dentro a un CSV (`cada_<nombre>.csv`: física, juego, pedir el dibujo, gráfica, qué se
dibujó, qué se acababa de hacer) que se lee con `analisis/analiza.py`. Para probar lo que se va a mandar sin gastar una máquina: el APK abierto en una
carpeta (`assets/`), estos `tests/` encima y `MAC_PCK=… godot --headless --path assets res://tests/mac.tscn`.

## Lo que hay que saber

- **Mirar siempre la foto antes de creerse un número.** La gráfica virtual del Mac admite 16 lectores de textura y el del filtro anisótropo es el 17: los
  sombreados que lo usan (paredes, suelos, muebles: la casa entera) no compilaban, no se dibujaba nada de eso y todo parecía ir a 100 FPS. `mac.gd` les
  quita ese filtro antes de cargar; en el registro no tiene que haber ningún «Error compiling shader».
- macos-15 es la única que vale: en la 26 el motor se queda parado al cargar y la 14 no lo admite. Hacen falta ocho hilos (`override.cfg` en `tareas.sh`).
- A veces no hay máquina libre y la ejecución falla a los quince minutos sin haber empezado: `gh run rerun`.
- Se dibuja con `RenderingServer.force_draw(false)`: así no se espera a la pantalla.
- El motor guarda la sombra de una luz mientras no se mueva nada: con la escena quieta, la linterna no la rehace y sale más barata que jugando.
- Al quitar una luz hay que mirar que el juego no la vuelva a poner en el fotograma siguiente (la de rebote y los focos los enciende él): «no se gana
  nada» puede ser que nunca se quitó.
- Metal guarda por su cuenta lo que compila (`getconf DARWIN_USER_CACHE_DIR`, carpetas `*metal*`): para que una segunda ejecución sea de verdad «recién
  actualizado» hay que borrarlo además de `vulkan/` y `shader_cache/` (`limpia` en `tareas.sh`). Sin borrarlo, la segunda se quedaba parada.
- Los FPS de dos versiones no se comparan si una lleva `Engine.max_fps = 60`: al dormir, macOS se pasa 20 o 25 ms y salen tirones que no son del juego.
  Para comparar, `Engine.max_fps = 0`. Por eso mismo no vale medir los parones de la máquina con un reloj (`jitter.py`): macOS junta los avisos.
- Un tercio de lo que tarda el procesador allí es el envío a una gráfica virtual (`iokit_user_client_trap`): el teléfono no lo paga.

## Lo medido el 30 de diciembre de 2026 (ms por fotograma, 4,4 millones de puntos, nivel 1; la publicada → la nueva)

cocina 20,1 → 8,5 · vestíbulo 19,2 → 12,1 · fuera 24,7 → 14,1 · segunda planta 18,5 → 11,4. Triángulos por fotograma, con sombras: cocina 2.634.000 → 225.000,
vestíbulo 1.812.000 → 251.000, fuera 1.982.000 → 682.000, segunda planta 1.851.000 → 303.000. De lo que queda a poca resolución (4-7 ms), 2,4 los cuesta
una escena vacía; el cielo, la oclusión, las partículas y la tabla de color no pesan. El procesador tarda 2,3-3,5 ms en pedir cada fotograma, y la lógica
del juego otros 3,5-4 en un Xeon a 2,1 GHz (`tests/gw_fotograma.tscn`, `gw_ticks`): para ir a 120 habría que recortar también ahí.

Jugando como una persona, recién actualizado (`mac_persona`, unos cuatro minutos; la publicada → la nueva): sombreados preparados jugando 815 → 2;
fotogramas de más de 50 ms 242 → 83, de más de 100 ms 127 → 41 (los que quedan son casi todos esperas de la gráfica virtual); triángulos de un fotograma
normal 433.000 + 314.000 de sombras → 215.000 + 28.000; memoria 1,76 → 0,87 GB.
