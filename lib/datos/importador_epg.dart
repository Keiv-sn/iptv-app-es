import 'dart:async';
import 'dart:isolate';

import '../dominio/modelos.dart';
import '../dominio/repositorios.dart';
import 'descargador_epg.dart';
import 'lector_epg.dart';

/// Resumen de una importación de guía EPG guardada en SQLite.
class ResultadoImportacionEpg {
  const ResultadoImportacionEpg({
    required this.canalesGuardados,
    required this.programasGuardados,
    required this.guiaTruncada,
  });

  /// Elementos de canal procesados y enviados al repositorio por lotes.
  /// Puede incluir actualizaciones sobre un mismo id.
  final int canalesGuardados;

  /// Elementos de programa procesados y enviados al repositorio por lotes.
  /// Puede incluir actualizaciones sobre un mismo `(canal, inicio)`.
  final int programasGuardados;

  /// Verdadero si el XML termino mal formado o incompleto.
  final bool guiaTruncada;
}

/// Lee una guía XMLTV en segundo plano y la guarda por lotes en SQLite.
///
/// Reemplaza la guía anterior: la elimina antes de guardar el primer lote o
/// al completar una guía válida vacía (no truncada). Si la importación falla o
/// queda truncada antes de leer algún elemento completo, la guía anterior se
/// conserva; si falla a mitad, puede quedar una guía parcial.
class ImportadorEpg {
  const ImportadorEpg(this._epg, {this.tamanoLote = 500})
    : assert(tamanoLote > 0);

  final RepositorioEpg _epg;
  final int tamanoLote;

  /// Importa una guía EPG desde un archivo local (XML plano o gzip).
  Future<ResultadoImportacionEpg> importarDesdeArchivo(String ruta) {
    return _importar(<String, Object?>{'tipo': 'archivo', 'ruta': ruta});
  }

  /// Importa una guía EPG desde una URL HTTP(S) (XML plano o gzip).
  Future<ResultadoImportacionEpg> importarDesdeUrl(
    Uri url, {
    Duration tiempoEspera = tiempoEsperaDescargaEpg,
  }) {
    return _importar(<String, Object?>{
      'tipo': 'url',
      'url': url.toString(),
      'tiempoEsperaUs': tiempoEspera.inMicroseconds,
    });
  }

  Future<ResultadoImportacionEpg> _importar(Map<String, Object?> fuente) async {
    final puertoPrincipal = ReceivePort();
    final completer = Completer<ResultadoImportacionEpg>();
    final resultadoFuturo = completer.future;
    unawaited(resultadoFuturo.then<void>((_) {}, onError: (Object _) {}));

    SendPort? puertoAcuse;
    Isolate? isolate;
    var guiaLimpiada = false;
    var canalesGuardados = 0;
    var programasGuardados = 0;

    Future<bool> limpiarGuia() async {
      if (guiaLimpiada) {
        return true;
      }
      try {
        await _epg.eliminarGuiaEpg();
        guiaLimpiada = true;
        return true;
      } on Object {
        if (!completer.isCompleted) {
          completer.completeError(
            const ErrorEpg('No se pudo guardar la guía EPG en la base local.'),
          );
        }
        return false;
      }
    }

    Future<void> guardarLote(Map<Object?, Object?> mensaje) async {
      final List<CanalEpg> canales;
      final List<Programa> programas;
      try {
        canales = _canalesDesdeMensaje(mensaje['canales']);
        programas = _programasDesdeMensaje(mensaje['programas']);
      } on Object {
        if (!completer.isCompleted) {
          completer.completeError(
            const ErrorEpg('No se pudo importar la guía EPG.'),
          );
        }
        return;
      }
      if (!await limpiarGuia()) {
        return;
      }
      try {
        if (canales.isNotEmpty) {
          await _epg.guardarCanalesEpg(canales);
        }
        if (programas.isNotEmpty) {
          await _epg.guardarProgramas(programas);
        }
      } on Object {
        if (!completer.isCompleted) {
          completer.completeError(
            const ErrorEpg('No se pudo guardar la guía EPG en la base local.'),
          );
        }
        return;
      }
      canalesGuardados += canales.length;
      programasGuardados += programas.length;
      puertoAcuse?.send(const <String, Object?>{'tipo': 'acuse'});
    }

    Future<void> manejar(Object? mensaje) async {
      if (completer.isCompleted) {
        return;
      }
      if (mensaje == null || mensaje is List || mensaje is! Map) {
        // Incluye la salida inesperada del isolate o su error no capturado.
        completer.completeError(
          const ErrorEpg('No se pudo importar la guía EPG.'),
        );
        return;
      }
      final tipo = mensaje['tipo'];
      if (tipo == 'canalAcuse') {
        final puerto = mensaje['puerto'];
        if (puerto is SendPort) {
          puertoAcuse = puerto;
        }
        return;
      }
      if (tipo == 'lote') {
        await guardarLote(mensaje);
        return;
      }
      if (tipo == 'listo') {
        final truncada = mensaje['truncada'] == true;
        if (!guiaLimpiada && !truncada) {
          if (!await limpiarGuia()) {
            return;
          }
        }
        if (!completer.isCompleted) {
          completer.complete(
            ResultadoImportacionEpg(
              canalesGuardados: canalesGuardados,
              programasGuardados: programasGuardados,
              guiaTruncada: truncada,
            ),
          );
        }
        return;
      }
      if (tipo == 'error') {
        final texto = mensaje['mensaje'];
        completer.completeError(
          ErrorEpg(
            texto is String && texto.isNotEmpty
                ? texto
                : 'No se pudo importar la guía EPG.',
          ),
        );
        return;
      }
      completer.completeError(
        const ErrorEpg('No se pudo importar la guía EPG.'),
      );
    }

    var cadena = Future<void>.value();
    final suscripcion = puertoPrincipal.listen(
      (mensaje) {
        cadena = cadena.then<void>((_) => manejar(mensaje)).catchError((
          Object error,
          StackTrace pila,
        ) {
          if (!completer.isCompleted) {
            completer.completeError(
              error is ErrorEpg
                  ? error
                  : const ErrorEpg('No se pudo importar la guía EPG.'),
              pila,
            );
          }
        });
      },
      onError: (Object error, StackTrace pila) {
        if (!completer.isCompleted) {
          completer.completeError(
            const ErrorEpg('No se pudo importar la guía EPG.'),
            pila,
          );
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.completeError(
            const ErrorEpg('No se pudo importar la guía EPG.'),
          );
        }
      },
    );

    try {
      isolate = await Isolate.spawn<Map<String, Object?>>(
        _trabajadorEpg,
        <String, Object?>{
          ...fuente,
          'puerto': puertoPrincipal.sendPort,
          'tamanoLote': tamanoLote,
        },
        onExit: puertoPrincipal.sendPort,
        onError: puertoPrincipal.sendPort,
      );
      return await resultadoFuturo;
    } on ErrorEpg {
      rethrow;
    } on Object {
      throw const ErrorEpg('No se pudo importar la guía EPG.');
    } finally {
      await suscripcion.cancel();
      puertoPrincipal.close();
      isolate?.kill(priority: Isolate.immediate);
    }
  }
}

List<CanalEpg> _canalesDesdeMensaje(Object? valor) {
  if (valor is! List) {
    throw const ErrorEpg('No se pudo importar la guía EPG.');
  }
  final canales = <CanalEpg>[];
  for (final elemento in valor) {
    final mapa = Map<String, Object?>.from(elemento as Map);
    canales.add(
      CanalEpg(
        id: mapa['id'] as String,
        nombre: mapa['nombre'] as String,
        icono: mapa['icono'] as String?,
      ),
    );
  }
  return canales;
}

List<Programa> _programasDesdeMensaje(Object? valor) {
  if (valor is! List) {
    throw const ErrorEpg('No se pudo importar la guía EPG.');
  }
  final programas = <Programa>[];
  for (final elemento in valor) {
    final mapa = Map<String, Object?>.from(elemento as Map);
    programas.add(
      Programa(
        canalEpgId: mapa['canal'] as String,
        titulo: mapa['titulo'] as String,
        descripcion: mapa['descripcion'] as String?,
        inicio: DateTime.fromMillisecondsSinceEpoch(
          mapa['inicio'] as int,
          isUtc: true,
        ),
        fin: DateTime.fromMillisecondsSinceEpoch(
          mapa['fin'] as int,
          isUtc: true,
        ),
      ),
    );
  }
  return programas;
}

Future<void> _trabajadorEpg(Map<String, Object?> datos) async {
  final puertoPrincipal = datos['puerto'] as SendPort;
  final puertoAcuse = ReceivePort();
  Completer<void>? acusePendiente;
  final suscripcionAcuse = puertoAcuse.listen((mensaje) {
    if (mensaje is Map && mensaje['tipo'] == 'acuse') {
      final pendiente = acusePendiente;
      acusePendiente = null;
      if (pendiente != null && !pendiente.isCompleted) {
        pendiente.complete();
      }
    }
  });
  puertoPrincipal.send(<String, Object?>{
    'tipo': 'canalAcuse',
    'puerto': puertoAcuse.sendPort,
  });

  try {
    final lector = LectorEpg(tamanoLote: datos['tamanoLote'] as int);

    Future<void> enviarLote(LoteEpg lote) async {
      final acuse = Completer<void>();
      acusePendiente = acuse;
      puertoPrincipal.send(<String, Object?>{
        'tipo': 'lote',
        'canales': <Map<String, Object?>>[
          for (final canal in lote.canales)
            <String, Object?>{
              'id': canal.id,
              'nombre': canal.nombre,
              'icono': canal.icono,
            },
        ],
        'programas': <Map<String, Object?>>[
          for (final programa in lote.programas)
            <String, Object?>{
              'canal': programa.canalEpgId,
              'titulo': programa.titulo,
              'descripcion': programa.descripcion,
              'inicio': programa.inicio.toUtc().millisecondsSinceEpoch,
              'fin': programa.fin.toUtc().millisecondsSinceEpoch,
            },
        ],
      });
      await acuse.future;
    }

    final ResultadoLecturaEpg resultado;
    if (datos['tipo'] == 'archivo') {
      resultado = await lector.leerArchivo(
        datos['ruta'] as String,
        alLote: enviarLote,
      );
    } else {
      final url = Uri.parse(datos['url'] as String);
      final tiempoEspera = Duration(
        microseconds: datos['tiempoEsperaUs'] as int,
      );
      resultado = await descargarEpgUrl<ResultadoLecturaEpg>(
        url,
        tiempoEspera: tiempoEspera,
        procesar: (flujo) => lector.leerFlujo(
          flujo,
          nombreArchivo: url.path,
          alLote: enviarLote,
        ),
      );
    }
    puertoPrincipal.send(<String, Object?>{
      'tipo': 'listo',
      'truncada': resultado.guiaTruncada,
    });
  } on ErrorEpg catch (error) {
    try {
      puertoPrincipal.send(<String, Object?>{
        'tipo': 'error',
        'mensaje': error.mensaje,
      });
    } on Object {
      // El puerto principal ya no esta disponible.
    }
  } on Object {
    try {
      puertoPrincipal.send(const <String, Object?>{
        'tipo': 'error',
        'mensaje': 'No se pudo importar la guía EPG.',
      });
    } on Object {
      // El puerto principal ya no esta disponible.
    }
  } finally {
    await suscripcionAcuse.cancel();
    puertoAcuse.close();
  }
}
