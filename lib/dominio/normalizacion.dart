/// Utilidades de texto del dominio, sin dependencias externas.
library;

const Map<String, String> _sinTilde = {
  'á': 'a',
  'à': 'a',
  'ä': 'a',
  'â': 'a',
  'ã': 'a',
  'é': 'e',
  'è': 'e',
  'ë': 'e',
  'ê': 'e',
  'í': 'i',
  'ì': 'i',
  'ï': 'i',
  'î': 'i',
  'ó': 'o',
  'ò': 'o',
  'ö': 'o',
  'ô': 'o',
  'õ': 'o',
  'ú': 'u',
  'ù': 'u',
  'ü': 'u',
  'û': 'u',
  'ñ': 'n',
  'ç': 'c',
};

final RegExp _espacios = RegExp(r'\s+');

/// Normaliza un texto para búsquedas: minúsculas, sin tildes y con los
/// espacios colapsados en uno solo.
String normalizarTexto(String texto) {
  final minusculas = texto.toLowerCase();
  final sinTildes = StringBuffer();
  for (final rune in minusculas.runes) {
    final caracter = String.fromCharCode(rune);
    sinTildes.write(_sinTilde[caracter] ?? caracter);
  }
  return sinTildes.toString().replaceAll(_espacios, ' ').trim();
}
