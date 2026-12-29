// lo escribe tools/greywood/luz/guarda.py
// (Funciones y no tablas: una tabla constante que se mira con un índice que cambia en cada punto, las gráficas Adreno la copian entera a memoria
// para cada punto de la pantalla.)
vec4 gi_o(int k) { return k < 2 ? (k == 0 ? vec4(-11.600, -8.050, -32.200, 0.4812) : vec4(-13.600, -2.650, -11.800, 0.4087)) : (k == 2 ? vec4(-15.600, 0.750, -11.800, 0.4588) : (k == 3 ? vec4(-15.600, 4.350, -9.600, 0.4462) : vec4(-15.600, 7.850, -9.600, 0.4500))); }      // x, y, z del origen y alto de celda
vec4 gi_n(int k) { return k < 2 ? (k == 0 ? vec4(111.0, 75.0, 0.0, 8.0) : vec4(137.0, 107.0, 76.0, 8.0)) : (k == 2 ? vec4(147.0, 118.0, 184.0, 8.0) : (k == 3 ? vec4(147.0, 107.0, 303.0, 8.0) : vec4(147.0, 107.0, 411.0, 8.0))); }      // celdas en x, celdas en z, fila donde empieza, celdas de alto
const float GI_PASO = 0.2000;
const vec2 GI_TAM = vec2(1176.0, 1038.0);
