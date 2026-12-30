# Copias ligeras de los modelos (GREYWOOD)

Los modelos que más pesan (228 mallas) llevan una copia hecha aquí, en `greywood/ligeros/NNN.res`, con sus versiones de lejos y una malla aparte para la
sombra. Al cargar, `greywood/ligero.gd` (`GwLigero`) las pone en lugar de las importadas; `GW_SIN=ligeros` lo quita.

¿Por qué? Las versiones ligeras que hace el importador de Godot no pueden tocar los bordes abiertos ni las costuras de la textura: un armario de tablas
sueltas seguía con sus ocho mil triángulos a diez metros. `ligeros.cpp` usa meshoptimizer 1.x (github.com/zeux/meshoptimizer, MIT) y mide el error como
se ve: lo que se mueve la superficie, lo que resbala la textura y lo que cambia la luz, todo en metros.

## Rehacerlas (si cambia un modelo de la lista o entra uno nuevo que pese)

1. `GW_SIN=ligero ZAREK_MOVIL=1 godot --headless --path . --fixed-fps 60 res://tests/gw_ligeros_saca.tscn` → `/tmp/lig/NNNN.bin` y `lista.json`
   (qué mallas hay en la casa, dónde, a qué escala y cuántas veces).
2. Compilar y pasar `ligeros.cpp` (la orden está en su cabecera): `./ligeros /tmp/lig` → `/tmp/lig/NNNN.lod`.
3. `python3 tools/greywood/ligeros/elige.py /tmp/lig 0.95` → `/tmp/lig/van.json`: las que merece la pena bajar (lo que ahorran por cada KB).
4. `godot --headless --path . res://tests/gw_ligeros_mete.tscn` → `greywood/ligeros/*.res` y `lista.json`.
5. Comprobar: `tests/gw_ligeros_ve.tscn` (la de antes y la nueva, al lado) y `tests/gw_cuadra.tscn` (ninguna se sale de su sitio).

La clave de cada malla es su archivo, su nombre y su número de vértices: si el modelo cambia, la copia vieja deja de usarse sola y vuelve la importada.
