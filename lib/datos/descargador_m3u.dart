import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Tiempo de espera por defecto para descargar una lista M3U.
const Duration tiempoEsperaDescargaM3u = Duration(seconds: 15);

/// Error claro de lectura o descarga de una lista M3U.
///
/// Su mensaje nunca incluye la URL ni credenciales.
class ErrorM3u implements Exception {
  const ErrorM3u(this.mensaje);

  final String mensaje;

  @override
  String toString() => 'ErrorM3u: $mensaje';
}

/// Decodifica bytes UTF-8 reemplazando secuencias invalidas y quita el BOM.
String decodificarUtf8M3u(List<int> bytes) {
  final texto = utf8.decode(bytes, allowMalformed: true);
  if (texto.startsWith('\uFEFF')) {
    return texto.substring(1);
  }
  return texto;
}

/// Lee una lista M3U desde un archivo local.
Future<String> leerArchivoM3u(String ruta) async {
  try {
    final bytes = await File(ruta).readAsBytes();
    return decodificarUtf8M3u(bytes);
  } on FileSystemException {
    throw const ErrorM3u(
      'No se pudo leer el archivo M3U; verifica que exista y sea legible.',
    );
  }
}

/// Descarga una lista M3U por HTTP(S) con [tiempoEspera] como limite.
///
/// Los errores no exponen la URL ni posibles credenciales de la URL.
Future<String> descargarM3u(
  Uri url, {
  Duration tiempoEspera = tiempoEsperaDescargaM3u,
}) async {
  if (url.scheme != 'http' && url.scheme != 'https') {
    throw const ErrorM3u('La URL de la lista M3U debe usar HTTP o HTTPS.');
  }
  if (url.host.isEmpty) {
    throw const ErrorM3u('La URL de la lista M3U no tiene un servidor válido.');
  }
  final cliente = HttpClient()..connectionTimeout = tiempoEspera;
  try {
    final bytes = await _descargarBytes(cliente, url).timeout(tiempoEspera);
    return decodificarUtf8M3u(bytes);
  } on ErrorM3u {
    rethrow;
  } on TimeoutException {
    throw const ErrorM3u(
      'La descarga de la lista M3U superó el tiempo de espera.',
    );
  } on IOException {
    throw const ErrorM3u(
      'No se pudo conectar con el servidor de la lista M3U.',
    );
  } on ArgumentError {
    // HttpClient lanza ArgumentError con la URI completa; nunca se propaga.
    throw const ErrorM3u('La URL de la lista M3U no es válida.');
  } on Exception {
    // Cualquier otro fallo de red o de la URL se informa sin exponerla.
    throw const ErrorM3u('No se pudo descargar la lista M3U.');
  } finally {
    cliente.close(force: true);
  }
}

Future<List<int>> _descargarBytes(HttpClient cliente, Uri url) async {
  final solicitud = await cliente.getUrl(url);
  final respuesta = await solicitud.close();
  if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
    throw ErrorM3u('El servidor respondió HTTP ${respuesta.statusCode}.');
  }
  final acumulador = BytesBuilder(copy: false);
  await for (final parte in respuesta) {
    acumulador.add(parte);
  }
  return acumulador.takeBytes();
}
