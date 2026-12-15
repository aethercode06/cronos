      case 'piano': lote.caja('lienzo', cx, y + h / 2, cz, sx, h, sz); lote.caja('balaustre', cx, y + 0.75, cz + sz / 2 - 0.12, sx - 0.2, 0.04, 0.2); for (const i of [-1, 1]) lote.caja('lienzo', cx + i * (sx / 2 - 0.1), y + 0.25, cz + sz / 2 - 0.15, 0.08, 0.5, 0.08); break;
      case 'cortina': lote.caja('tela', cx, y + h / 2, cz, sx, h, sz); break;
      case 'cama_dosel':
        lote.caja('mueble', cx, y + 0.22, cz, sx, 0.44, sz); lote.caja('tela', cx, y + 0.52, cz, sx - 0.05, 0.18, sz - 0.05);
        for (const [i, j] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) lote.caja('mueble', cx + i * (sx / 2 - 0.05), y + 1.1, cz + j * (sz / 2 - 0.05), 0.09, 2.2, 0.09);
        lote.caja('tela', cx, y + 2.2, cz, sx, 0.25, sz); break;
      case 'caja_fuerte': lote.caja('metal', cx, y + h / 2, cz, sx, h, sz); lote.cil('oro', cx, y + h * 0.55, cz + sz / 2, 0.08, 0.03, 12); break;
      case 'mascaras':
        lote.caja('mueble', cx, y + h - 0.03, cz, sx, 0.06, sz); for (const [i, j] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) lote.caja('mueble', cx + i * (sx / 2 - 0.05), y + (h - 0.06) / 2, cz + j * (sz / 2 - 0.05), 0.06, h - 0.06, 0.06);
        for (let k = 0; k < 4; k++) { const g = new THREE.SphereGeometry(0.13, 10, 8, 0, Math.PI); g.scale(1, 1.3, 0.6); g.rotateX(-Math.PI / 2); g.translate(cx - sx / 2 + 0.3 + k * (sx - 0.6) / 3, y + h + 0.05, cz); lote.geo('hueso', g); }
        break;
      case 'deposito': lote.cil('metal', cx, y, cz, Math.min(sx, sz) / 2, h, 16); break;
      case 'tapado': lote.caja('hueso', cx, y + h / 2, cz, sx, h, sz); break;
      case 'maniqui': lote.cil('mueble', cx, y, cz, 0.04, h * 0.45, 6); lote.cil('tela', cx, y + h * 0.45, cz, 0.16, h * 0.45, 10, 0.2); { const g = new THREE.SphereGeometry(0.11, 10, 8); g.translate(cx, y + h * 0.95, cz); lote.geo('hueso', g); } break;
      case 'cuadro_electrico': lote.caja('metal', cx, y + 1.3, cz, sx, 0.7, sz); lote.caja('oro', cx, y + 1.3, cz + 0.06, 0.05, 0.25, 0.06); break;
      case 'sierra': lote.caja('metal', cx, y + h / 2, cz, sx, h, sz); { const g = new THREE.CylinderGeometry(0.3, 0.3, 0.01, 24); g.rotateX(Math.PI / 2); g.translate(cx, y + h + 0.1, cz); lote.geo('metal', g); } break;
      case 'ganchos': lote.caja('metal', cx, y + h, cz, sx, 0.05, sz); for (let k = 0; k < 5; k++) { const zz = cz - sz / 2 + (k + 0.5) * sz / 5; lote.caja('metal', cx, y + h - 0.2, zz, 0.02, 0.4, 0.02); lote.caja('metal', cx + 0.05, y + h - 0.4, zz, 0.1, 0.02, 0.02); } break;
      case 'camastro': lote.caja('tela', cx, y + h / 2, cz, sx, h, sz); break;
      case 'cadenas': for (let k = 0; k < 4; k++) { const zz = cz - sz / 2 + (k + 0.5) * sz / 4; for (let j = 0; j < 9; j++) lote.caja('metal', cx, y + h - 0.1 - j * 0.12, zz, 0.03, 0.09, j % 2 ? 0.03 : 0.07); } lote.caja('metal', cx, y + h, cz, 0.1, 0.1, sz); break;
      case 'pedestal': pedestal(lote, cx, y, cz, h, Math.min(sx, sz)); break;
      case 'altar': lote.caja('piedra', cx, y + h / 2, cz, sx, h, sz); lote.caja('sangre', cx, y + h + 0.005, cz, sx * 0.6, 0.01, sz * 0.5); break;
      case 'lapidas': for (let k = 0; k < 3; k++) lote.caja('roca', cx, y + h / 2, cz - sz / 2 + (k + 0.5) * sz / 3, sx * 0.3, h, sz / 3 - 0.15); break;
