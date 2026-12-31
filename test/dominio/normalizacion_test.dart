import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/dominio/normalizacion.dart';

void main() {
  test('pasa a minusculas, quita tildes y recorta espacios', () {
    expect(normalizarTexto('  Canal ÑANDÚ  Español  '), 'canal nandu espanol');
  });

  test('quita tildes de todas las vocales y de la cedilla', () {
    expect(normalizarTexto('ÁÉÍÓÚÜÇ'), 'aeiouuc');
  });

  test('junta espacios, tabs y saltos de linea en uno solo', () {
    expect(normalizarTexto('Canal\tUno\n  Dos   Tres'), 'canal uno dos tres');
  });

  test('texto vacio o solo espacios queda vacio', () {
    expect(normalizarTexto('   \t\n '), '');
  });
}
