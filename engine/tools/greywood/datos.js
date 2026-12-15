// =====================================================================================================
//  GREYWOOD: THE HOLLOW HOUSE · plano de la mansión y del terreno (según el documento maestro)
//  Todo en metros. x = este, z = sur (la fachada mira al sur, al camino), y = arriba.
//  Primera planta = planta de la calle (como en el documento).
// =====================================================================================================
const MC = (x, z) => [x, z];
const NIVELES = {
  '-2': { y: -8.0, h: 3.6, map: MC, nombre: 'Cámaras subterráneas · el sello' },
  '-1': { y: -2.6, h: 3.2, map: MC, nombre: 'Sótano · taller, instalaciones y contención' },
  '0':  { y: 0.8,  h: 3.6, map: MC, nombre: 'Primera planta · vestíbulo, salón, comedor, cocina, biblioteca y oficina' },
  '1':  { y: 4.4,  h: 3.5, map: MC, nombre: 'Segunda planta · dormitorios, padres, Damian y Maya' },
  '2':  { y: 7.9,  h: 3.0, map: MC, nombre: 'Tercera planta · buhardilla, almacenes y habitaciones cerradas' },
};
const ORDEN = ['-2', '-1', '0', '1', '2'];
const INV = { '-2': MC, '-1': MC, '0': MC, '1': MC, '2': MC, 'ext': MC };
// torre redonda en la esquina sudoeste (estilo Queen Anne): tres plantas y chapitel
const TORRE = { cx: -12.4, cz: 8.4, r: 2.8 };
function arcoTorre() {           // de la fachada sur (x = -9,665) a la oeste (z = 5,665), por fuera
  const out = [], a0 = 12.4, a1 = 257.6, n = 7;
  for (let k = 0; k <= n; k++) { const a = (a0 + (a1 - a0) * k / n) * Math.PI / 180; out.push([TORRE.cx + Math.cos(a) * TORRE.r, TORRE.cz + Math.sin(a) * TORRE.r]); }
  return out;
}
const ARCO = arcoTorre();
const conTorre = (antes, despues) => antes.concat(ARCO, despues);
const BAHIA_COMEDOR = [[11, 9], [10, 11], [6, 11], [5, 9]];
const BAHIA_BIBLIO = [[-13, -4.5], [-14.2, -5.1], [-14.2, -6.9], [-13, -7.5]];

// ---------------------------------------------------------------------------------- salas
// tipo: social, cocina, servicio, dormitorio, bano, escalera, pasillo, porche, secreto, tecnico, almacen, tunel,
// biblioteca, taller, contencion, ritual, sello
const SALAS = [
  // ===== PRIMERA PLANTA =====
  { lv: '0', n: 'Vestíbulo y escalera principal', t: 'pasillo', p: [[-4, -5], [3, -5], [3, 9], [-4, 9]],
    d: ['Entrada principal y escalera de dos tramos a la segunda planta.', 'Armario bajo el rellano de la escalera (escondite).', 'Cap. 2: el primer espacio que Evan explora dentro.'] },
  { lv: '0', n: 'Pasillo trasero', t: 'pasillo', p: [[-4, -9], [3, -9], [3, -5], [-4, -5]],
    d: ['Une el vestíbulo (puerta bajo la escalera) con la biblioteca, la despensa y la puerta trasera.'] },
  { lv: '0', n: 'Salón', s: '(mirador de la torre)', t: 'social', p: conTorre([[-4, 2], [-4, 9], [-9.665, 9]], [[-13, 5.665], [-13, 2]]),
    d: ['Chimenea, piano y el mirador redondo de la torre.', 'Retrato familiar: acertijo ambiental (cap. 2).'] },
  { lv: '0', n: 'Guardarropa', t: 'servicio', p: [[-7, -0.5], [-4, -0.5], [-4, 2], [-7, 2]], d: ['Se entra desde el salón. Armario de abrigos: escondite.'] },
  { lv: '0', n: 'Aseo', t: 'bano', p: [[-7, -3], [-4, -3], [-4, -0.5], [-7, -0.5]], d: ['Aseo de cortesía, al fondo del guardarropa.'] },
  { lv: '0', n: 'Oficina del padre', t: 'secreto', p: [[-13, -3], [-7, -3], [-7, 2], [-13, 2]],
    d: ['Cerrada con llave: dentro están los documentos del padre (cap. 4).', 'Una estantería gira y da a la biblioteca: atajo que se abre desde dentro.'] },
  { lv: '0', n: 'Biblioteca', t: 'biblioteca', p: [[-4, -9], [-4, -3], [-13, -3]].concat(BAHIA_BIBLIO, [[-13, -9]]),
    d: ['Registros antiguos y libros sobre el terreno.', 'Mirador con cortinas: escondite.'] },
  { lv: '0', n: 'Comedor', t: 'social', p: [[3, 2], [13, 2], [13, 9]].concat(BAHIA_COMEDOR, [[3, 9]]),
    d: ['Mesa larga para ocho y mirador a la fachada.', 'Loop: vestíbulo → comedor → antecocina → vestíbulo.'] },
  { lv: '0', n: 'Antecocina', t: 'cocina', p: [[3, -1], [13, -1], [13, 2], [3, 2]],
    d: ['Pasillo de servicio: comedor, cocina, bajada al sótano y salida al porche este.'] },
  { lv: '0', n: 'Cocina', t: 'cocina', p: [[6, -9], [13, -9], [13, -1], [6, -1]], d: ['Cocina económica, fregadero e isla.', 'Da a la despensa y al lavadero.'] },
  { lv: '0', n: 'Despensa', t: 'almacen', p: [[3, -9], [6, -9], [6, -5], [3, -5]], d: ['Alacena: escondite.', 'Une la cocina con el pasillo trasero (loop).'] },
  { lv: '0', n: 'Acceso al sótano', t: 'escalera', p: [[3, -5], [6, -5], [6, -1], [3, -1]], hue: [[3.6, -4.85, 5.4, -1.6]],
    d: ['Escalera de bajada al sótano: taller de Damian y zona de contención.'] },
  { lv: '0', n: 'Lavadero', s: '(entrada de servicio)', t: 'servicio', p: [[6, -15], [12, -15], [12, -9], [6, -9]], d: ['Entrada de servicio por el este y salida al patio trasero.'] },
  { lv: '0', n: 'Porche', s: '(rodea la fachada y el lado este)', t: 'porche', ext: true, p: [[-9.6, 9], [5, 9], [6, 11], [10, 11], [11, 9], [13, 9], [13, -2], [16, -2], [16, 12], [-9.6, 12]],
    d: ['Porche con columnas torneadas que rodea la fachada y el lado este: loop exterior.', 'Escalinata en la entrada y escalones de servicio al este.', 'Bajo el porche, por la celosía rota: escondite.'] },
  { lv: '0', n: 'Porche trasero', t: 'porche', ext: true, p: [[-4, -11.5], [3, -11.5], [3, -9], [-4, -9]], d: ['Salida al patio y al sendero del bosque.'] },
  // ===== SEGUNDA PLANTA =====
  { lv: '1', n: 'Pasillo de la segunda planta', t: 'pasillo', p: [[-4, -9], [3, -9], [3, 9], [-4, 9]], hue: [[-3.9, -4.95, 1.5, 1.8]],
    d: ['Galería sobre el hueco de la escalera, con la araña.', 'Al fondo, la escalera a la tercera planta.'] },
  { lv: '1', n: 'Habitación de los padres', s: '(mirador de la torre)', t: 'dormitorio', p: conTorre([[-4, 2], [-4, 9], [-9.665, 9]], [[-13, 5.665], [-13, 2]]),
    d: ['Cama con dosel y el mirador de la torre.', 'Diario de la madre (cap. 4).', 'Zona de influencia de la madre.'] },
  { lv: '1', n: 'Vestidor', t: 'servicio', p: [[-8, -2], [-4, -2], [-4, 2], [-8, 2]], d: ['Armarios de los padres: escondite.'] },
  { lv: '1', n: 'Baño de los padres', t: 'bano', p: [[-13, -2], [-8, -2], [-8, 2], [-13, 2]], d: ['Bañera de patas y botiquín.'] },
  { lv: '1', n: 'Antigua habitación de Damian', t: 'secreto', p: [[-13, -9], [-6, -9], [-6, -6], [-4, -6], [-4, -2], [-13, -2]],
    d: ['Cerrada con candado.', 'Bocetos y restos de la máscara artesanal (cap. 4).', 'Armario: escondite.'] },
  { lv: '1', n: 'Baño', t: 'bano', p: [[-6, -9], [-4, -9], [-4, -6], [-6, -6]], d: ['Botiquín (curación).'] },
  { lv: '1', n: 'Pasillo este', t: 'pasillo', p: [[3, -1], [13, -1], [13, 2], [3, 2]], d: ['Lleva al cuarto de Maya, al dormitorio y al balcón este.', 'Loop: pasillo → dormitorio → baño principal → pasillo.'] },
  { lv: '1', n: 'Dormitorio de invitados', s: '(Maya, cautiva)', t: 'dormitorio', p: [[3, 2], [13, 2], [13, 9]].concat(BAHIA_COMEDOR, [[3, 9]]),
    d: ['Maya lleva unos tres días encerrada aquí.', 'Puerta reforzada: hace falta la llave o el mecanismo (cap. 5).', 'La ventana del mirador da al tejado del porche: salida peligrosa.'] },
  { lv: '1', n: 'Dormitorio', t: 'dormitorio', p: [[6, -9], [13, -9], [13, -1], [6, -1]], d: ['Antiguo dormitorio de la familia.', 'Bajo la cama: escondite.', 'Puerta al balcón trasero.'] },
  { lv: '1', n: 'Baño principal', t: 'bano', p: [[3, -9], [6, -9], [6, -4], [3, -4]], d: ['Une el pasillo con el dormitorio (loop).'] },
  { lv: '1', n: 'Ropero', t: 'almacen', p: [[3, -4], [6, -4], [6, -1], [3, -1]], d: ['Armario de la ropa blanca: escondite.'] },
  { lv: '1', n: 'Balcón delantero', t: 'porche', ext: true, p: [[-4, 9], [3, 9], [3, 12], [-4, 12]], d: ['Sobre la entrada, encima del porche.'] },
  { lv: '1', n: 'Balcón este', t: 'porche', ext: true, p: [[13, -2], [16, -2], [16, 4], [13, 4]], d: ['Sobre el porche este. Bajar por aquí al jardín es arriesgado.'] },
  { lv: '1', n: 'Balcón trasero', t: 'porche', ext: true, p: [[6, -15], [12, -15], [12, -9], [6, -9]], d: ['Sobre el tejado del lavadero.'] },
  // ===== TERCERA PLANTA =====
  { lv: '2', n: 'Pasillo de la tercera planta', t: 'pasillo', p: [[-4, -9], [3, -9], [3, 2], [-4, 2]], hue: [[-3.45, -8.95, -0.2, -7.45]], d: ['Aquí llega la escalera de la segunda planta.'] },
  { lv: '2', n: 'Buhardilla', t: 'almacen', p: [[-13, -9], [-4, -9], [-4, 2], [-13, 2]], d: ['Muebles tapados, baúles y un maniquí.', 'Baúl: escondite.', 'Manifestaciones de la madre.'] },
  { lv: '2', n: 'Habitación cerrada de la torre', t: 'secreto', p: conTorre([[-4, 2], [-4, 9], [-9.665, 9]], [[-13, 5.665], [-13, 2]]), d: ['Cerrada con llave.', 'Fotografías de las víctimas… y de Maya (cap. 5).'] },
  { lv: '2', n: 'Archivo', s: '(documentos antiguos)', t: 'biblioteca', p: [[-4, 2], [3, 2], [3, 9], [-4, 9]], d: ['Registros de los ritualistas y del sello (cap. 7).', 'Bajo el frontón de la fachada.'] },
  { lv: '2', n: 'Zona de mantenimiento', t: 'tecnico', p: [[3, -2], [8, -2], [8, 9], [3, 9]], d: ['Depósito de agua, conductos y la escala al tejado.'] },
  { lv: '2', n: 'Almacenes', t: 'almacen', p: [[3, -9], [13, -9], [13, -2], [3, -2]], d: ['Cajas y muebles viejos. Escondite tras las cajas.'] },
  { lv: '2', n: 'Habitación cerrada', t: 'secreto', p: [[8, -2], [13, -2], [13, 9], [8, 9]], d: ['Cerrada con llave. Alguien vivió aquí encerrado.'] },
  // ===== SÓTANO =====
  { lv: '-1', n: 'Pasillo del sótano', t: 'tunel', p: [[-4, -9], [6, -9], [6, 1], [3, 1], [3, 9], [-4, 9]], d: ['Aquí baja la escalera.', 'Una estantería esconde el acceso a las cámaras (cap. 7).'] },
  { lv: '-1', n: 'Taller de Damian', t: 'taller', p: [[6, -9], [13, -9], [13, 1], [6, 1]], d: ['Banco de trabajo, sierra, ganchos y las máscaras.', 'Cap. 4: el origen de la rutina de Damian.'] },
  { lv: '-1', n: 'Zona de contención', s: '(la madre encadenada)', t: 'contencion', p: [[3, 1], [13, 1], [13, 9], [3, 9]], d: ['La madre está encadenada aquí.', 'Puerta reforzada. Cap. 6: rompe las cadenas.'] },
  { lv: '-1', n: 'Almacén', t: 'almacen', p: [[-13, -9], [-4, -9], [-4, 1], [-13, 1]], d: ['Estanterías y cajas: escondite.', 'Trampilla al jardín oeste: atajo que se abre desde dentro.'] },
  { lv: '-1', n: 'Instalaciones', t: 'tecnico', p: [[-13, 1], [-4, 1], [-4, 9], [-13, 9]], d: ['Caldera y cuadro eléctrico (acertijo: devolver la luz).', 'Tras la caldera: escondite.'] },
  // ===== CÁMARAS SUBTERRÁNEAS =====
  { lv: '-2', n: 'Escalera antigua', t: 'tunel', p: [[-1.5, -18], [0.5, -18], [0.5, -11.2], [-1.5, -11.2]], sinMuros: true, d: ['Baja desde el sótano: piedra tallada por los ritualistas.'] },
  { lv: '-2', n: 'Antecámara', t: 'ritual', p: [[-4, -22], [3, -22], [3, -18], [-4, -18]], d: ['Símbolos que solo revela la cámara de Maya.'] },
  { lv: '-2', n: 'Galería de los ritualistas', t: 'ritual', p: [[-3, -30], [2, -30], [2, -22], [-3, -22]], d: ['Nichos y columnas. Une las tres cámaras.'] },
  { lv: '-2', n: 'Cámara de las ofrendas', t: 'ritual', p: [[-11, -29], [-3, -29], [-3, -23], [-11, -23]], d: ['Primer elemento del procedimiento del sello.', 'Nicho: escondite.'] },
  { lv: '-2', n: 'Cámara de los nombres', t: 'ritual', p: [[2, -29], [10, -29], [10, -23], [2, -23]], d: ['Segundo elemento: los nombres grabados de los ritualistas.'] },
  { lv: '-2', n: 'Cámara central del sello', t: 'sello', p: (() => { const p = []; for (let k = 0; k < 16; k++) { const a = Math.PI / 2 + Math.PI / 16 + k / 16 * Math.PI * 2; p.push([-0.5 + Math.cos(a) * 6.73, -36.6 + Math.sin(a) * 6.73]); } return p; })(),
    d: ['El sello que contiene al Huésped.', 'Tres mecanismos que se activan en orden durante la manifestación final (cap. 8).'] },
];

// ---------------------------------------------------------------------------------- puertas y huecos [x, z]
// k: puerta, doble, hueco, secreta, blindada (reforzada), cerrada (con llave), principal
const PUERTAS = [
  // primera planta
  ['0', -0.5, 9, 1.8, 'principal'], ['0', -0.5, -9, 1.0, 'puerta'], ['0', -4, 5.5, 2.4, 'hueco'], ['0', -5.5, 2, 0.9, 'puerta'], ['0', -5.5, -0.5, 0.8, 'puerta'],
  ['0', -10, 2, 1.0, 'cerrada'], ['0', -10, -3, 0.9, 'secreta'], ['0', -4, -7, 1.0, 'puerta'], ['0', 1, -5, 1.2, 'puerta'], ['0', 3, -7, 0.9, 'puerta'],
  ['0', 6, -7, 0.9, 'puerta'], ['0', 3, 5.5, 2.4, 'hueco'], ['0', 3, 0.5, 1.0, 'puerta'], ['0', 8, 2, 1.2, 'puerta'], ['0', 9.5, -1, 1.2, 'puerta'],
  ['0', 4.5, -1, 1.0, 'puerta'], ['0', 13, 0.5, 1.0, 'puerta'], ['0', 9, -9, 1.0, 'puerta'], ['0', 12, -12, 1.0, 'puerta'], ['0', 9, -15, 1.0, 'puerta'],
  // segunda planta
  ['1', -0.5, 9, 1.4, 'doble'], ['1', -4, 5.5, 1.0, 'puerta'], ['1', -6, 2, 0.9, 'puerta'], ['1', -8, 0, 0.8, 'puerta'], ['1', -4, -5.5, 0.8, 'cerrada'],
  ['1', -4, -6.6, 0.8, 'puerta'], ['1', 3, 0.5, 1.2, 'puerta'], ['1', 8, 2, 1.1, 'blindada'], ['1', 9.5, -1, 1.0, 'puerta'], ['1', 4.5, -1, 0.8, 'puerta'],
  ['1', 3, -6.5, 0.9, 'puerta'], ['1', 6, -6.5, 0.9, 'puerta'], ['1', 9, -9, 1.4, 'doble'], ['1', 13, 0.5, 1.0, 'puerta'],
  // tercera planta
  ['2', -0.5, 2, 1.0, 'puerta'], ['2', -4, -3.5, 1.0, 'puerta'], ['2', 3, -5.5, 1.0, 'puerta'], ['2', 3, 0, 0.9, 'puerta'], ['2', 8, 4, 0.9, 'cerrada'], ['2', -8.5, 2, 0.9, 'cerrada'],
  // sótano
  ['-1', -4, -4, 1.0, 'puerta'], ['-1', -4, 5, 1.0, 'puerta'], ['-1', 6, -7.6, 1.2, 'puerta'], ['-1', 4.5, 1, 1.2, 'blindada'], ['-1', -8.5, 1, 0.9, 'puerta'],
  ['-1', -0.5, -9, 1.2, 'secreta'], ['-1', -13, -6, 1.2, 'cerrada'],
  // cámaras
  ['-2', -0.5, -18, 1.6, 'hueco'], ['-2', -0.5, -22, 2.0, 'hueco'], ['-2', -3, -26, 1.6, 'hueco'], ['-2', 2, -26, 1.6, 'hueco'], ['-2', -0.5, -30, 2.4, 'blindada'], ['-2', -0.5, -43.2, 2.0, 'hueco'],
].map(([lv, x, z, w, k]) => ({ lv, a: [x, z], w, k }));

// ---------------------------------------------------------------------------------- contornos exteriores
const CONTORNO = {
  '0': [[-13, -9], [6, -9], [6, -15], [12, -15], [12, -9], [13, -9], [13, 9]].concat(BAHIA_COMEDOR, [[-9.665, 9]], ARCO.slice(1, -1), [[-13, 5.665]], BAHIA_BIBLIO),
  '1': [[-13, -9], [13, -9], [13, 9]].concat(BAHIA_COMEDOR, [[-9.665, 9]], ARCO.slice(1, -1), [[-13, 5.665]]),
  '2': [[-13, -9], [13, -9], [13, 9], [-9.665, 9]].concat(ARCO.slice(1, -1), [[-13, 5.665]]),
  '-1': [[-13, -9], [13, -9], [13, 9], [-13, 9]],
};

// ---------------------------------------------------------------------------------- muebles [x0, z0, x1, z1, alto, tipo]
const MUEBLES = {
  '0': [
    [2.3, 7.4, 2.9, 8.6, 2.2, 'armario'], [2.4, 2.3, 2.9, 2.9, 2.1, 'armario'], [-3.6, 7.6, -2.6, 8.6, 0.9, 'mesita'],
    [-9.5, 6.8, -6.5, 7.7, 0.8, 'sofa'], [-10.5, 4.5, -9.6, 5.4, 0.8, 'sillon'], [-6.4, 4.5, -5.5, 5.4, 0.8, 'sillon'], [-8.6, 5.2, -7.4, 6.0, 0.45, 'mesita'],
    [-9.2, 2.3, -6.9, 3.5, 1.0, 'piano'], [-13, 3.8, -12.55, 5.4, 1.2, 'chimenea'], [-13.6, 8.0, -12.8, 8.8, 0.8, 'sillon'], [-12.4, 9.6, -11.8, 10.2, 0.5, 'mesita'],
    [-6.9, -0.4, -6.3, 1.6, 2.0, 'armario'], [-6.8, -2.9, -6.3, -2.4, 0.45, 'inodoro'], [-4.6, -2.9, -4.1, -2.4, 0.85, 'lavabo'],
    [-11.2, -1.4, -9.2, -0.4, 0.76, 'escritorio'], [-10.5, -0.3, -10.0, 0.2, 0.9, 'silla'], [-12.9, -2.9, -12.5, 1.9, 2.2, 'estanteria'], [-7.6, 1.2, -7.1, 1.8, 0.9, 'caja_fuerte'], [-8.4, -2.9, -7.3, -2.5, 1.4, 'armario'],
    [-12.8, -8.9, -4.3, -8.5, 2.6, 'estanteria'], [-4.4, -6.3, -4.1, -3.2, 2.6, 'estanteria'], [-12.8, -3.4, -10.6, -3.1, 2.6, 'estanteria'], [-9.4, -3.4, -7.0, -3.1, 2.6, 'estanteria'],
    [-9.5, -6.8, -7.5, -5.6, 0.76, 'mesa'], [-11.5, -6.2, -10.7, -5.4, 0.8, 'sillon'], [-14.15, -6.8, -13.95, -5.2, 2.6, 'cortina'],
    [5.5, 4.6, 10.5, 6.4, 0.76, 'mesa'], ...[6, 7.5, 9, 10].flatMap(x => [[x - 0.22, 4.0, x + 0.22, 4.45, 0.9, 'silla'], [x - 0.22, 6.55, x + 0.22, 7.0, 0.9, 'silla']]), [4.8, 5.3, 5.25, 5.7, 0.9, 'silla'], [10.75, 5.3, 11.2, 5.7, 0.9, 'silla'],
    [12.5, 3.5, 12.95, 7.5, 1.0, 'encimera'],
    [5.3, -0.95, 8.7, -0.6, 1.9, 'estanteria'], [10.3, -0.95, 12.6, -0.6, 1.9, 'estanteria'],
    [6.1, -8.9, 8.2, -8.25, 0.9, 'cocina_economica'], [10.0, -8.9, 12.9, -8.3, 0.9, 'encimera'], [12.3, -8.2, 12.9, -2.5, 0.9, 'encimera'], [8.0, -6.0, 10.5, -4.5, 0.9, 'isla'],
    [3.1, -8.9, 5.9, -8.5, 2.2, 'estanteria'], [5.5, -8.4, 5.9, -5.2, 2.2, 'estanteria'],
    [6.2, -14.9, 8.0, -14.3, 0.9, 'lavabo'], [10.2, -14.9, 11.9, -14.3, 1.0, 'maquina'],
  ],
  '1': [
    [-11.4, 4.6, -9.2, 6.8, 0.6, 'cama_dosel'], [-11.95, 4.6, -11.5, 5.05, 0.6, 'mesita'], [-9.1, 4.6, -8.65, 5.05, 0.6, 'mesita'], [-6.2, 8.4, -4.7, 8.9, 0.8, 'mesa'], [-4.6, 2.2, -4.1, 4.2, 2.1, 'armario'],
    [-13.6, 8.0, -12.8, 8.8, 0.8, 'sillon'],
    [-7.9, -1.9, -4.1, -1.45, 2.1, 'armario'], [-7.9, 1.45, -6.6, 1.9, 2.1, 'armario'],
    [-12.9, -1.9, -11.1, -1.1, 0.6, 'banera'], [-9.0, 1.4, -8.5, 1.9, 0.85, 'lavabo'], [-12.8, 1.3, -12.3, 1.8, 0.45, 'inodoro'],
    [-12.9, -8.9, -11.9, -6.9, 0.5, 'cama'], [-9.5, -8.9, -7.5, -8.35, 0.76, 'escritorio'], [-12.9, -5.0, -12.5, -2.2, 2.0, 'estanteria'], [-5.9, -5.3, -5.3, -3.6, 2.1, 'armario'], [-9.0, -4.0, -7.2, -3.0, 0.9, 'mascaras'],
    [-5.9, -8.9, -4.2, -8.1, 0.6, 'banera'], [-5.9, -6.5, -5.5, -6.1, 0.85, 'lavabo'],
    [10.8, 2.2, 12.9, 4.0, 0.55, 'cama'], [3.2, 7.0, 3.7, 8.8, 0.9, 'armario'], [8.0, 9.6, 8.5, 10.1, 0.9, 'silla'], [6.8, 9.6, 7.6, 10.4, 0.7, 'mesita'],
    [10.5, -8.9, 12.7, -6.7, 0.6, 'cama'], [6.1, -3.5, 6.7, -1.2, 2.1, 'armario'], [12.4, -5.0, 12.9, -3.0, 0.9, 'armario'],
    [3.1, -8.9, 4.9, -8.1, 0.6, 'banera'], [5.3, -8.9, 5.8, -8.4, 0.45, 'inodoro'], [3.1, -5.0, 3.6, -4.4, 0.85, 'lavabo'],
    [5.5, -3.9, 5.9, -1.2, 2.1, 'estanteria'], [1.8, 7.8, 2.9, 8.6, 0.9, 'mesita'],
  ],
  '2': [
    [-12.6, -8.6, -11.6, -8.0, 0.55, 'baul'], [-9.8, -8.6, -8.8, -8.0, 0.55, 'baul'], [-8.0, -4.0, -6.5, -2.8, 1.0, 'tapado'], [-11.5, -5.5, -9.5, -4.0, 0.9, 'tapado'],
    [-11.0, -1.0, -10.6, -0.6, 1.7, 'maniqui'], [-6.5, -8.5, -4.5, -6.8, 0.5, 'cama'],
    [-3.8, 8.4, 0.0, 8.9, 1.4, 'armario'], [0.8, 8.4, 2.8, 8.9, 1.4, 'armario'], [-2.0, 4.5, 0.5, 5.7, 0.76, 'mesa'], [2.4, 2.2, 2.9, 6.0, 2.2, 'estanteria'],
    [4.0, 4.0, 6.4, 6.4, 1.8, 'deposito'], [6.5, 0.0, 7.6, 1.0, 1.2, 'maquina'],
    [3.4, -8.7, 6.4, -8.2, 2.0, 'estanteria'], [7.5, -7.0, 8.5, -6.0, 0.9, 'caja'], [8.6, -7.2, 9.5, -6.3, 0.9, 'caja'], [8.0, -6.0, 8.8, -5.2, 0.9, 'caja'], [11.0, -8.5, 12.5, -7.0, 1.0, 'tapado'],
    [11.0, 6.5, 12.9, 8.5, 0.5, 'cama'], [10.0, 4.0, 10.5, 4.5, 0.9, 'silla'],
    [-12.8, 8.0, -12.0, 8.8, 0.7, 'mesa_redonda'], [-6.5, 2.2, -5.3, 2.8, 0.55, 'baul'],
  ],
  '-1': [
    [-12.8, -8.8, -5.0, -8.4, 2.2, 'estanteria'], [-12.0, -6.6, -6.0, -6.2, 2.0, 'estanteria'], [-12.0, -3.6, -6.0, -3.2, 2.0, 'estanteria'], [-12.6, -2.4, -11.4, -1.2, 0.9, 'caja'], [-12.6, -0.6, -11.6, 0.4, 0.9, 'caja'],
    [-12.0, 6.0, -10.4, 7.6, 1.8, 'caldera'], [-4.55, 7.5, -4.15, 8.6, 1.6, 'cuadro_electrico'], [-9.0, 7.5, -6.5, 8.8, 1.4, 'deposito'],
    [6.2, -8.9, 9.5, -8.25, 0.95, 'banco'], [10.5, -6.0, 12.0, -5.0, 1.0, 'sierra'], [12.5, -8.8, 12.9, -3.0, 2.2, 'estanteria'], [8.0, -3.0, 10.5, -1.8, 0.9, 'mascaras'], [7.0, -5.5, 7.3, -2.0, 2.3, 'ganchos'],
    [11.0, 7.0, 12.8, 8.8, 0.3, 'camastro'], [12.8, 4.0, 12.95, 6.5, 2.0, 'cadenas'],
    [-1.6, -8.95, 0.6, -8.6, 2.2, 'estanteria'],
  ],
  '-2': [
    [-3.7, -21.7, -3.1, -21.1, 1.0, 'pedestal'], [2.1, -21.7, 2.7, -21.1, 1.0, 'pedestal'],
    [-10.6, -27.0, -9.4, -25.0, 1.0, 'altar'], [8.8, -27.0, 9.8, -25.0, 1.6, 'lapidas'],
  ],
};

// ---------------------------------------------------------------------------------- marcas de juego
// k: esc (escondite), int (punto de interés), blq (puerta cerrada: razón), sec (atajo/pasaje), pat (patrulla de Damian), zona (influencia de la madre)
const MARCAS = [
  // primera planta
  { lv: '0', k: 'esc', a: [-3.1, -3.6], t: 'Armario bajo la escalera' }, { lv: '0', k: 'esc', a: [-6.0, 0.6], t: 'Guardarropa', s: 'armario' },
  { lv: '0', k: 'esc', a: [-13.6, -6.0], t: 'Tras las cortinas', s: 'mirador de la biblioteca' }, { lv: '0', k: 'esc', a: [4.5, -8.3], t: 'Alacena', s: 'despensa' },
  { lv: '0', k: 'int', a: [-4.5, 3.0], t: 'Retrato familiar', s: 'acertijo ambiental · cap. 2' }, { lv: '0', k: 'int', a: [-10.2, -0.9], t: 'Documentos del padre', s: 'cap. 4' },
  { lv: '0', k: 'int', a: [-8.5, -6.2], t: 'Registros antiguos', s: 'el terreno y los ritualistas' }, { lv: '0', k: 'int', a: [2.2, 2.6], t: 'Reloj de pie', s: 'mecanismo' },
  { lv: '0', k: 'blq', a: [-10, 2.6], t: 'Oficina del padre', s: 'llave del padre' },
  { lv: '0', k: 'sec', ruta: [[-10, -2.4], [-10, -3.6]], t: 'Estantería giratoria', s: 'atajo oficina ↔ biblioteca' },
  { lv: '0', k: 'pat', ruta: [[-0.5, 7], [2.2, 5.5], [4.6, 7.6], [10.8, 7.6], [11.5, 3], [8, 2.6], [8, 0.5], [9.5, -1.6], [11, -3.5], [9.5, -7], [4.5, -7], [-2, -7], [-6, -6.4], [-2, -7.4], [1, -5.8], [1, -4.2], [0.5, -2], [0, 2], [-0.5, 7]], t: 'Patrulla de Damian' },
  // segunda planta
  { lv: '1', k: 'esc', a: [-10.3, 5.7], t: 'Bajo la cama', s: 'padres' }, { lv: '1', k: 'esc', a: [-7.2, 1.2], t: 'Armario', s: 'vestidor' },
  { lv: '1', k: 'esc', a: [-5.6, -4.4], t: 'Armario', s: 'Damian' }, { lv: '1', k: 'esc', a: [11.6, -7.8], t: 'Bajo la cama', s: 'dormitorio' }, { lv: '1', k: 'esc', a: [5.2, -2.5], t: 'Ropero' },
  { lv: '1', k: 'int', a: [-8.2, -3.5], t: 'Bocetos de la máscara', s: 'cap. 4' }, { lv: '1', k: 'int', a: [-5.4, 8.0], t: 'Diario de la madre', s: 'cap. 4' },
  { lv: '1', k: 'int', a: [8, 10.2], t: 'Ventana del mirador', s: 'salida peligrosa al tejado del porche' }, { lv: '1', k: 'int', a: [-5.2, -7.3], t: 'Botiquín' },
  { lv: '1', k: 'blq', a: [8, 2.6], t: 'Puerta reforzada de Maya', s: 'llave o mecanismo · cap. 5' }, { lv: '1', k: 'blq', a: [-4.6, -5.5], t: 'Habitación de Damian', s: 'candado' },
  { lv: '1', k: 'zona', a: [-9.6, 6.2], r: 2.6, t: 'Zona de la madre' },
  // tercera planta
  { lv: '2', k: 'esc', a: [-11.1, -7.7], t: 'Baúl', s: 'buhardilla' }, { lv: '2', k: 'esc', a: [8.4, -5.0], t: 'Tras las cajas' },
  { lv: '2', k: 'int', a: [-0.7, 5.1], t: 'Registros del sello', s: 'cap. 7' }, { lv: '2', k: 'int', a: [-12.4, 9.0], t: 'Fotografías', s: 'víctimas y Maya' }, { lv: '2', k: 'int', a: [7.2, 8.2], t: 'Escala al tejado' },
  { lv: '2', k: 'blq', a: [-8.5, 2.6], t: 'Habitación de la torre', s: 'llave' }, { lv: '2', k: 'blq', a: [7.4, 4], t: 'Habitación cerrada', s: 'llave' },
  { lv: '2', k: 'zona', a: [-8.5, -4.5], r: 2.6, t: 'Zona de la madre' },
  // sótano
  { lv: '-1', k: 'esc', a: [-9, -5], t: 'Entre estanterías' }, { lv: '-1', k: 'esc', a: [-12.5, 8.4], t: 'Tras la caldera' },
  { lv: '-1', k: 'int', a: [-4.9, 8.0], t: 'Cuadro eléctrico', s: 'devolver la luz' }, { lv: '-1', k: 'int', a: [9.2, -2.4], t: 'Máscaras de Damian', s: 'cap. 4' }, { lv: '-1', k: 'int', a: [12.2, 5.3], t: 'Cadenas', s: 'cap. 6: rotas' },
  { lv: '-1', k: 'blq', a: [4.5, 0.4], t: 'Zona de contención', s: 'puerta reforzada' }, { lv: '-1', k: 'blq', a: [-12.4, -6], t: 'Trampilla exterior', s: 'se abre desde dentro' },
  { lv: '-1', k: 'sec', ruta: [[-0.5, -8.4], [-0.5, -10.8]], t: 'Estantería que esconde el acceso', s: 'cap. 7' },
  { lv: '-1', k: 'pat', ruta: [[1, 6], [1, -7.6], [9, -7.6], [9.5, -3], [8, -6.2], [1.5, -7.2], [-3, -4], [-5, -4.4], [-5.2, -2], [-8.5, -0.5], [-8.5, 3], [-3, 5], [1, 6]], t: 'Patrulla de Damian' },
  { lv: '-1', k: 'zona', a: [8, 5], r: 3.6, t: 'Zona de la madre' },
  // cámaras
  { lv: '-2', k: 'esc', a: [-10.4, -23.6], t: 'Nicho' }, { lv: '-2', k: 'int', a: [-0.5, -19.5], t: 'Símbolos ocultos', s: 'cámara de Maya' },
  { lv: '-2', k: 'int', a: [-10, -26], t: 'Primer elemento' }, { lv: '-2', k: 'int', a: [9.3, -26], t: 'Segundo elemento' },
  { lv: '-2', k: 'int', a: [-0.5, -36.6], t: 'El sello', s: 'tres mecanismos · cap. 8' }, { lv: '-2', k: 'blq', a: [-0.5, -30.6], t: 'Puerta del sello', s: 'procedimiento' },
  { lv: '-2', k: 'blq', a: [-0.5, -48], t: 'Derrumbe', s: 'antiguo túnel al círculo de piedras' },
  { lv: '-2', k: 'zona', a: [-0.5, -36.6], r: 5.4, t: 'Zona de la madre' }, { lv: '-2', k: 'zona', a: [-7, -26], r: 2.6, t: 'Zona de la madre' },
  // exterior (se ve en «Exterior», «Mapa» y en la primera planta)
  { lv: 'ext', k: 'int', a: [6, 51], t: 'Coche de Evan', s: 'empieza el cap. 1' }, { lv: 'ext', k: 'int', a: [28, 17], t: 'Coche de Maya', s: 'su mochila y la cámara' },
  { lv: 'ext', k: 'int', a: [26.5, -8], t: 'Cobertizo de Damian', s: 'cuerdas y herramientas' }, { lv: 'ext', k: 'int', a: [-4, -78], t: 'Círculo de piedras', s: 'los antiguos rituales' },
  { lv: 'ext', k: 'int', a: [-0.5, 31], t: 'Desde aquí se ve la señal de Maya', s: 'en la ventana de su cuarto' },
  { lv: 'ext', k: 'esc', a: [15.2, 6], t: 'Bajo el porche', s: 'celosía rota' }, { lv: 'ext', k: 'esc', a: [26.5, -9.4], t: 'Dentro del cobertizo' },
  { lv: 'ext', k: 'blq', a: [-16.6, -6], t: 'Trampilla del sótano', s: 'cerrada por dentro' },
  { lv: 'ext', k: 'pat', ruta: [[-6, 10.8], [10, 11.6], [14.6, 9], [14.6, -1], [17.8, 0.5], [24, -2], [24.2, -7], [20, -13], [12.6, -12.6], [9, -16], [-0.5, -13], [-15, -11], [-17, 0], [-15, 11], [-6, 13.6], [-6, 10.8]], t: 'Patrulla de Damian (exterior)' },
];
const LOOPS = {
  '0': [[[1.5, 5.5], [4, 5.5], [4.6, 7.6], [10.8, 7.6], [11.6, 3.4], [8, 2.6], [8, 0.6], [4.2, 0.4], [2.2, 0.5], [1.8, 3.5], [1.5, 5.1]],
        [[1, -6.2], [2.4, -7.1], [4.5, -7.1], [7, -6.8], [7, -3], [9.5, -2], [8.4, 0.2], [4.2, 0.4], [2.2, 0.5], [1.2, -4.2]]],
  '1': [[[2.2, -0.2], [2.6, 0.6], [6.5, 0.6], [9.5, -0.4], [9.6, -4], [6.4, -6.6], [4.5, -6.8], [2.4, -6.6], [2.1, -1.2]]],
  '-1': [[[-2.5, -4.2], [-5, -4.4], [-5.2, -2], [-8.5, -0.5], [-8.6, 2.8], [-6, 5], [-3, 5.2], [-1.5, 2], [-2.2, -3.4]]],
  'ext': [[[-3.5, 10.6], [6, 11.6], [14.6, 10.6], [14.6, 1], [17.8, 0.3], [20, -6], [13, -16.5], [-0.5, -13.2], [-16, -12], [-17.5, 0], [-16, 11], [-11, 13.8], [-5, 13.4]]],
};

// ---------------------------------------------------------------------------------- túneles (pasadizo y derrumbe)
const TUNELES = [];
function polTunel(pts, w) {
  const izq = [], der = [];
  for (let i = 0; i < pts.length; i++) {
    const a = pts[Math.max(0, i - 1)], b = pts[i], c = pts[Math.min(pts.length - 1, i + 1)];
    const d1 = [b[0] - a[0], b[1] - a[1]], d2 = [c[0] - b[0], c[1] - b[1]];
    const l1 = Math.hypot(d1[0], d1[1]) || 1, l2 = Math.hypot(d2[0], d2[1]) || 1;
    const n1 = i === 0 ? [d2[1] / l2, -d2[0] / l2] : [d1[1] / l1, -d1[0] / l1], n2 = i === pts.length - 1 ? n1 : [d2[1] / l2, -d2[0] / l2];
    let n = [n1[0] + n2[0], n1[1] + n2[1]]; const ln = Math.hypot(n[0], n[1]) || 1; n = [n[0] / ln, n[1] / ln];
    const k = (w / 2) / Math.max(0.35, n[0] * n1[0] + n[1] * n1[1]);
    izq.push([b[0] + n[0] * k, b[1] + n[1] * k]); der.push([b[0] - n[0] * k, b[1] - n[1] * k]);
  }
  return [izq, der];
}
function tunel(lv, nombre, sub, pts, w, h, o = {}) {
  const [izq, der] = polTunel(pts, w);
  TUNELES.push({ lv, pts, w, h, izq, der, o });
  if (!o.sinSala) SALAS.push({ lv, n: nombre, s: sub, t: o.t || 'tunel', p: izq.concat(der.slice().reverse()), sinMuros: true, d: o.d || [] });
}
tunel('-1', 'Pasadizo oculto', '(tras la estantería)', [[-0.5, -9.1], [-0.5, -11.2]], 1.8, 2.6, { t: 'secreto', d: ['Detrás de la estantería del sótano.', 'Lleva a la escalera antigua de los ritualistas.'] });
tunel('-2', 'Túnel de los ritualistas', '(derrumbado)', [[-0.5, -43.2], [-0.5, -49]], 2.0, 3.0, { d: ['Salía al círculo de piedras del bosque; ahora está derrumbado.'] });
const POZOS = [];
