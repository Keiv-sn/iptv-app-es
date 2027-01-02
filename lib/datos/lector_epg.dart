import 'dart:async';
import 'dart:io';

import 'package:xml/xml.dart' show XmlException;
import 'package:xml/xml_events.dart';

import '../dominio/modelos.dart';
import 'descargador_epg.dart';

/// Lote de canales y programas EPG listo para guardarse.
class LoteEpg {
  const LoteEpg({required this.canales, required this.programas});

  final List<CanalEpg> canales;
  final List<Programa> programas;

  int get total => canales.length + programas.length;
}

/// Resultado de leer una guía EPG en streaming.
class ResultadoLecturaEpg {
  const ResultadoLecturaEpg({
    required this.canalesLeidos,
    required this.programasLeidos,
    required this.guiaTruncada,
  });

  final int canalesLeidos;
  final int programasLeidos;

  /// Verdadero si el XML terminó mal formado o incompleto.
  final bool guiaTruncada;
}

/// Recibe cada lote en orden; puede ser sincrónico o asincrónico.
typedef ProcesarLoteEpg = FutureOr<void> Function(LoteEpg lote);

final RegExp _patronFechaEpg = RegExp(
  r'^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})'
  r'(?:\s*(Z|[+-]\d{2}:?\d{2}))?$',
);

/// Convierte una fecha XMLTV `AAAAMMDDhhmmss` a UTC.
///
/// Acepta offset `+HHMM`, `-HHMM`, `+HH:MM`, `-HH:MM` y `Z`. Sin offset se
/// interpreta como hora local del dispositivo. Devuelve nulo si es inválida.
DateTime? parsearFechaEpg(String valor) {
  final coincidencia = _patronFechaEpg.firstMatch(valor.trim());
  if (coincidencia == null) {
    return null;
  }
  final anio = int.parse(coincidencia.group(1)!);
  final mes = int.parse(coincidencia.group(2)!);
  final dia = int.parse(coincidencia.group(3)!);
  final hora = int.parse(coincidencia.group(4)!);
  final minuto = int.parse(coincidencia.group(5)!);
  final segundo = int.parse(coincidencia.group(6)!);
  if (anio < 1) {
    return null;
  }
  final baseUtc = DateTime.utc(anio, mes, dia, hora, minuto, segundo);
  if (baseUtc.year != anio ||
      baseUtc.month != mes ||
      baseUtc.day != dia ||
      baseUtc.hour != hora ||
      baseUtc.minute != minuto ||
      baseUtc.second != segundo) {
    return null;
  }
  final zona = coincidencia.group(7);
  if (zona == null) {
    return DateTime(anio, mes, dia, hora, minuto, segundo).toUtc();
  }
  if (zona == 'Z') {
    return baseUtc;
  }
  final signo = zona.startsWith('-') ? -1 : 1;
  final digitos = zona.substring(1).replaceAll(':', '');
  final horasOffset = int.parse(digitos.substring(0, 2));
  final minutosOffset = int.parse(digitos.substring(2, 4));
  if (horasOffset > 23 || minutosOffset > 59) {
    return null;
  }
  final minutosTotales = signo * (horasOffset * 60 + minutosOffset);
  return baseUtc.subtract(Duration(minutes: minutosTotales));
}

/// Lector streaming de guías XMLTV planas o gzip.
class LectorEpg {
  const LectorEpg({this.tamanoLote = 500}) : assert(tamanoLote > 0);

  final int tamanoLote;

  /// Lee un flujo de bytes XMLTV y entrega lotes a [alLote].
  ///
  /// Detecta gzip por cabecera mágica o extensión `.gz` de [nombreArchivo].
  /// Un XML mal formado o cortado al final se tolera: se entrega lo ya leído
  /// y [ResultadoLecturaEpg.guiaTruncada] queda verdadero.
  Future<ResultadoLecturaEpg> leerFlujo(
    Stream<List<int>> flujo, {
    String? nombreArchivo,
    required ProcesarLoteEpg alLote,
  }) async {
    final extensionGz = (nombreArchivo ?? '').toLowerCase().endsWith('.gz');
    final analizador = _AnalizadorEpg(tamanoLote: tamanoLote, alLote: alLote);
    Stream<List<int>> contenido;
    try {
      contenido = await _prepararFlujo(flujo, extensionGz: extensionGz);
    } on IOException {
      throw const ErrorEpg('No se pudo leer la guía EPG.');
    } on FormatException {
      throw const ErrorEpg('La guía EPG no tiene un formato válido.');
    }
    try {
      final eventos = contenido
          .toXmlEvents(validateNesting: true)
          .normalizeEvents();
      await for (final bloque in eventos) {
        for (final evento in bloque) {
          await analizador.procesar(evento);
        }
      }
    } on XmlException {
      analizador.marcarTruncada();
    } on FormatException {
      throw const ErrorEpg('La guía EPG no tiene un formato válido.');
    } on IOException {
      throw const ErrorEpg('No se pudo leer la guía EPG.');
    }
    if (!analizador.tieneRaizTv) {
      throw const ErrorEpg('La guía EPG no tiene un formato válido.');
    }
    await analizador.vaciar();
    return analizador.resultado;
  }

  /// Lee una guía EPG desde un archivo local.
  Future<ResultadoLecturaEpg> leerArchivo(
    String ruta, {
    required ProcesarLoteEpg alLote,
  }) async {
    final archivo = File(ruta);
    try {
      if (!await archivo.exists()) {
        throw const ErrorEpg(
          'No se pudo leer el archivo de la guía EPG; verifica que exista y '
          'sea legible.',
        );
      }
      return await leerFlujo(
        archivo.openRead(),
        nombreArchivo: ruta,
        alLote: alLote,
      );
    } on ErrorEpg {
      rethrow;
    } on FileSystemException {
      throw const ErrorEpg(
        'No se pudo leer el archivo de la guía EPG; verifica que exista y sea '
        'legible.',
      );
    } on IOException {
      throw const ErrorEpg(
        'No se pudo leer el archivo de la guía EPG; verifica que exista y sea '
        'legible.',
      );
    } on ArgumentError {
      throw const ErrorEpg('La ruta del archivo de la guía EPG no es válida.');
    }
  }
}

Future<Stream<List<int>>> _prepararFlujo(
  Stream<List<int>> entrada, {
  required bool extensionGz,
}) async {
  final iterador = StreamIterator<List<int>>(entrada);
  final inicial = <List<int>>[];
  final primeros = <int>[];
  var agotado = false;
  try {
    while (primeros.length < 2) {
      if (!await iterador.moveNext()) {
        agotado = true;
        break;
      }
      final trozo = iterador.current;
      if (trozo.isEmpty) {
        continue;
      }
      inicial.add(trozo);
      final faltan = 2 - primeros.length;
      if (trozo.length <= faltan) {
        primeros.addAll(trozo);
      } else {
        primeros.addAll(trozo.sublist(0, faltan));
      }
    }
  } on Object {
    await iterador.cancel();
    rethrow;
  }
  final reanudado = _reanudarFlujo(iterador, inicial, agotado);
  final esGzip =
      (primeros.length >= 2 && primeros[0] == 0x1f && primeros[1] == 0x8b) ||
      extensionGz;
  if (esGzip) {
    return reanudado.transform(gzip.decoder);
  }
  return reanudado;
}

Stream<List<int>> _reanudarFlujo(
  StreamIterator<List<int>> iterador,
  List<List<int>> inicial,
  bool agotado,
) async* {
  try {
    for (final trozo in inicial) {
      yield trozo;
    }
    if (!agotado) {
      while (await iterador.moveNext()) {
        yield iterador.current;
      }
    }
  } finally {
    await iterador.cancel();
  }
}

class _CanalEnCurso {
  _CanalEnCurso({required this.id, required this.profundidad});

  final String id;
  final int profundidad;
  String? nombre;
  String? icono;
}

class _ProgramaEnCurso {
  _ProgramaEnCurso({
    required this.canalId,
    required this.inicio,
    required this.fin,
    required this.valido,
  });

  final String canalId;
  final DateTime? inicio;
  final DateTime? fin;
  final bool valido;
  String? titulo;
  String? descripcion;
}

class _AnalizadorEpg {
  _AnalizadorEpg({required this.tamanoLote, required this.alLote});

  final int tamanoLote;
  final ProcesarLoteEpg alLote;

  final List<CanalEpg> _canales = [];
  final List<Programa> _programas = [];
  final Set<String> _canalesDeclarados = {};

  int _profundidad = 0;
  int _canalesLeidos = 0;
  int _programasLeidos = 0;
  bool _truncada = false;
  bool _tieneRaizTv = false;
  bool _enRaizTv = false;

  bool _enCanal = false;
  bool _enPrograma = false;
  int _profundidadElemento = 0;
  _CanalEnCurso? _canal;
  _ProgramaEnCurso? _programa;

  String? _campo;
  int _profundidadCampo = 0;
  final StringBuffer _texto = StringBuffer();

  void marcarTruncada() {
    _truncada = true;
  }

  bool get tieneRaizTv => _tieneRaizTv;

  ResultadoLecturaEpg get resultado => ResultadoLecturaEpg(
    canalesLeidos: _canalesLeidos,
    programasLeidos: _programasLeidos,
    guiaTruncada: _truncada,
  );

  Future<void> procesar(XmlEvent evento) async {
    if (evento is XmlStartElementEvent) {
      final profundidad = _profundidad + 1;
      if (_profundidad == 0) {
        if (evento.name == 'tv' && !_tieneRaizTv) {
          _tieneRaizTv = true;
          _enRaizTv = !evento.isSelfClosing;
        } else {
          _enRaizTv = false;
        }
      }
      if (_enRaizTv &&
          _profundidad == 1 &&
          evento.name == 'channel' &&
          !_enCanal &&
          !_enPrograma) {
        await _iniciarCanal(evento, profundidad);
      } else if (_enRaizTv &&
          _profundidad == 1 &&
          evento.name == 'programme' &&
          !_enCanal &&
          !_enPrograma) {
        await _iniciarPrograma(evento, profundidad);
      } else if (_enCanal) {
        await _procesarHijoDeCanal(evento, profundidad);
      } else if (_enPrograma) {
        _procesarHijoDePrograma(evento, profundidad);
      }
      if (!evento.isSelfClosing) {
        _profundidad++;
      }
      return;
    }
    if (evento is XmlEndElementEvent) {
      final profundidad = _profundidad;
      if (_campo != null &&
          profundidad == _profundidadCampo &&
          evento.name == _campo) {
        _cerrarCampo();
      } else if (_enCanal &&
          profundidad == _profundidadElemento &&
          evento.name == 'channel') {
        await _cerrarCanal();
      } else if (_enPrograma &&
          profundidad == _profundidadElemento &&
          evento.name == 'programme') {
        await _cerrarPrograma();
      }
      if (_profundidad == 1 && evento.name == 'tv') {
        _enRaizTv = false;
      }
      if (_profundidad > 0) {
        _profundidad--;
      }
      return;
    }
    if (evento is XmlTextEvent) {
      if (_campo != null) {
        _texto.write(evento.value);
      }
    } else if (evento is XmlCDATAEvent) {
      if (_campo != null) {
        _texto.write(evento.value);
      }
    }
  }

  Future<void> _iniciarCanal(
    XmlStartElementEvent evento,
    int profundidad,
  ) async {
    final id = evento.getAttribute('id')?.trim() ?? '';
    if (evento.isSelfClosing) {
      if (id.isNotEmpty) {
        await _emitirCanal(CanalEpg(id: id, nombre: id));
      }
      return;
    }
    _enCanal = true;
    _profundidadElemento = profundidad;
    _canal = _CanalEnCurso(id: id, profundidad: profundidad);
  }

  Future<void> _procesarHijoDeCanal(
    XmlStartElementEvent evento,
    int profundidad,
  ) async {
    if (profundidad != _profundidadElemento + 1) {
      return;
    }
    if (_campo != null) {
      return;
    }
    if (evento.name == 'display-name') {
      _iniciarCampo(evento, profundidad);
    } else if (evento.name == 'icon') {
      final src = evento.getAttribute('src')?.trim();
      if (src != null && src.isNotEmpty) {
        _canal?.icono ??= src;
      }
    }
  }

  void _iniciarCampo(XmlStartElementEvent evento, int profundidad) {
    if (evento.isSelfClosing) {
      return;
    }
    _campo = evento.name;
    _profundidadCampo = profundidad;
    _texto.clear();
  }

  void _procesarHijoDePrograma(XmlStartElementEvent evento, int profundidad) {
    if (profundidad != _profundidadElemento + 1) {
      return;
    }
    if (_campo != null) {
      return;
    }
    if (evento.name == 'title' || evento.name == 'desc') {
      _iniciarCampo(evento, profundidad);
    }
  }

  void _cerrarCampo() {
    final campo = _campo!;
    final texto = _texto.toString().trim();
    _campo = null;
    _texto.clear();
    if (texto.isEmpty) {
      return;
    }
    if (_enCanal && campo == 'display-name') {
      _canal?.nombre ??= texto;
    } else if (_enPrograma) {
      if (campo == 'title') {
        _programa?.titulo ??= texto;
      } else if (campo == 'desc') {
        _programa?.descripcion ??= texto;
      }
    }
  }

  Future<void> _cerrarCanal() async {
    final canal = _canal;
    _enCanal = false;
    _canal = null;
    _campo = null;
    _texto.clear();
    if (canal == null || canal.id.isEmpty) {
      return;
    }
    await _emitirCanal(
      CanalEpg(
        id: canal.id,
        nombre: canal.nombre ?? canal.id,
        icono: canal.icono,
      ),
    );
  }

  Future<void> _iniciarPrograma(
    XmlStartElementEvent evento,
    int profundidad,
  ) async {
    final canalId = evento.getAttribute('channel')?.trim() ?? '';
    final inicio = parsearFechaEpg(evento.getAttribute('start') ?? '');
    final fin = parsearFechaEpg(evento.getAttribute('stop') ?? '');
    final valido =
        canalId.isNotEmpty &&
        inicio != null &&
        fin != null &&
        fin.isAfter(inicio);
    if (evento.isSelfClosing) {
      if (valido) {
        await _asegurarCanal(canalId);
        await _emitirPrograma(
          Programa(canalEpgId: canalId, titulo: '', inicio: inicio, fin: fin),
        );
      }
      return;
    }
    _enPrograma = true;
    _profundidadElemento = profundidad;
    _programa = _ProgramaEnCurso(
      canalId: canalId,
      inicio: inicio,
      fin: fin,
      valido: valido,
    );
  }

  Future<void> _cerrarPrograma() async {
    final programa = _programa;
    _enPrograma = false;
    _programa = null;
    _campo = null;
    _texto.clear();
    if (programa == null || !programa.valido) {
      return;
    }
    await _asegurarCanal(programa.canalId);
    await _emitirPrograma(
      Programa(
        canalEpgId: programa.canalId,
        titulo: programa.titulo ?? '',
        descripcion: programa.descripcion,
        inicio: programa.inicio!,
        fin: programa.fin!,
      ),
    );
  }

  Future<void> _asegurarCanal(String id) async {
    if (_canalesDeclarados.add(id)) {
      await _agregarCanal(CanalEpg(id: id, nombre: id));
    }
  }

  Future<void> _emitirCanal(CanalEpg canal) async {
    await _agregarCanal(canal);
  }

  Future<void> _agregarCanal(CanalEpg canal) async {
    _canalesDeclarados.add(canal.id);
    _canales.add(canal);
    _canalesLeidos++;
    if (_canales.length + _programas.length >= tamanoLote) {
      await vaciar();
    }
  }

  Future<void> _emitirPrograma(Programa programa) async {
    _programas.add(programa);
    _programasLeidos++;
    if (_canales.length + _programas.length >= tamanoLote) {
      await vaciar();
    }
  }

  Future<void> vaciar() async {
    if (_canales.isEmpty && _programas.isEmpty) {
      return;
    }
    final canales = List<CanalEpg>.unmodifiable(_canales);
    final programas = List<Programa>.unmodifiable(_programas);
    _canales.clear();
    _programas.clear();
    await alLote(LoteEpg(canales: canales, programas: programas));
  }
}
