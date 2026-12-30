# Medir la casa en una gráfica de verdad

Aquí no hay gráfica: los tiempos del dibujo por software no dicen nada del teléfono. Las máquinas Mac de GitHub sí la tienen (Apple M1, dibuja por
baldosas como la del S23) y son gratis en repositorios públicos. No es el teléfono, pero dice qué pesa y cuánto se gana con cada arreglo.

1. Rama `mac-sonda` (vacía salvo esto): `corre.sh`, `sube.sh`, `abre.py`, `tareas.sh`, `mac.yml` en `.github/workflows/`, y en `tests/` los de aquí más
   los del juego de los que heredan: `gw_relato.gd/.tscn`, `atr_nodo.gd`, `atraviesa.gd`, `nat_nodo.gd`, `dedo.gd`. Cada push la lanza.
2. La versión que se mide es el APK publicado con un contenido encima (`c.gwz`, el publicado; `c21.gwz`, el nuevo). El nuevo se sube a la rama
   `mac-sonda-datos`: `python3 engine/tools/parche.py --greywood --no-subir` y copiar `build/gw/contenido_N.gwz`.
3. Lo que mide se va subiendo cada minuto a la rama `gw-mac-log-macos-15` (`grep MACG`), con fotos.

`mac_gpu4`: milisegundos por fotograma a 0,36 / 0,6 / 1 de la pantalla del S23, sin capas, sin sombras, y (con `MAC_CLASES`) cuánto pesa cada sombreado y
cada luz. `mac_gpu5`: lo mismo con la linterna moviéndose, lo que no depende de la resolución y qué se gana con cada variante del sombreado.

## Lo que hay que saber

- **Mirar siempre la foto antes de creerse un número.** La gráfica virtual del Mac admite 16 lectores de textura y el del filtro anisótropo es el 17: los
  sombreados que lo usan (paredes, suelos, muebles: la casa entera) no compilaban, no se dibujaba nada de eso y todo parecía ir a 100 FPS. `mac.gd` les
  quita ese filtro antes de cargar; en el registro no tiene que haber ningún «Error compiling shader».
- macos-15 es la única que vale: en la 26 el motor se queda parado al cargar y la 14 no lo admite. Hacen falta ocho hilos (`override.cfg` en `tareas.sh`).
- A veces no hay máquina libre y la ejecución falla a los quince minutos sin haber empezado: `gh run rerun`.
- Se dibuja con `RenderingServer.force_draw(false)`: así no se espera a la pantalla.
- El motor guarda la sombra de una luz mientras no se mueva nada: con la escena quieta, la linterna no la rehace y sale más barata que jugando.
