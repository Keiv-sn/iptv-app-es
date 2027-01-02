import 'dart:async';
import 'dart:io';

/// Tiempo de espera por defecto para descargar una guía EPG.
const Duration tiempoEsperaDescargaEpg = Duration(seconds: 15);

/// Error claro de lectura o descarga de una guía EPG.
///
/// Su mensaje es estático y nunca incluye URL, dominio, ruta local,
/// credenciales, cuerpo de respuesta ni la excepción original.
class ErrorEpg implements Exception {
  const ErrorEpg(this.mensaje);

  final String mensaje;

  @override
  String toString() => 'ErrorEpg: $mensaje';
}

/// Descarga una guía EPG por HTTP(S) y entrega su flujo de bytes a [procesar].
///
/// Valida la URL antes de conectarse, no sigue redirecciones automáticas,
/// aplica [tiempoEspera] a toda la operación y cierra el cliente al terminar.
/// Los errores no exponen datos sensibles de la URL ni del cuerpo.
Future<T> descargarEpgUrl<T>(
  Uri url, {
  required Future<T> Function(Stream<List<int>> flujo) procesar,
  Duration tiempoEspera = tiempoEsperaDescargaEpg,
}) async {
  if (url.scheme != 'http' && url.scheme != 'https') {
    throw const ErrorEpg('La URL de la guía EPG debe usar HTTP o HTTPS.');
  }
  if (url.host.isEmpty) {
    throw const ErrorEpg('La URL de la guía EPG no tiene un servidor válido.');
  }
  if (tiempoEspera <= Duration.zero) {
    throw const ErrorEpg(
      'El tiempo de espera de la guía EPG debe ser mayor que cero.',
    );
  }
  final cliente = HttpClient()..connectionTimeout = tiempoEspera;
  try {
    return await _abrirYProcesar(cliente, url, procesar).timeout(tiempoEspera);
  } on ErrorEpg {
    rethrow;
  } on TimeoutException {
    throw const ErrorEpg(
      'La descarga de la guía EPG superó el tiempo de espera.',
    );
  } on IOException {
    throw const ErrorEpg('No se pudo conectar con el servidor de la guía EPG.');
  } on ArgumentError {
    // HttpClient puede lanzar ArgumentError con la URI completa; no se propaga.
    throw const ErrorEpg('La URL de la guía EPG no es válida.');
  } on FormatException {
    throw const ErrorEpg('La guía EPG no tiene un formato válido.');
  } on Exception {
    throw const ErrorEpg('No se pudo descargar la guía EPG.');
  } finally {
    cliente.close(force: true);
  }
}

Future<T> _abrirYProcesar<T>(
  HttpClient cliente,
  Uri url,
  Future<T> Function(Stream<List<int>> flujo) procesar,
) async {
  final solicitud = await cliente.getUrl(url);
  solicitud.followRedirects = false;
  final respuesta = await solicitud.close();
  if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
    throw ErrorEpg('El servidor respondió HTTP ${respuesta.statusCode}.');
  }
  return procesar(respuesta);
}
