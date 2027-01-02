import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../dominio/modelos.dart';

/// Tiempo de espera por defecto para las peticiones a Xtream Codes.
const Duration tiempoEsperaXtream = Duration(seconds: 15);

/// Error claro del cliente Xtream Codes.
///
/// Su mensaje nunca incluye URL, dominio, usuario, clave ni cuerpo de
/// respuesta.
class ErrorXtream implements Exception {
  const ErrorXtream(this.mensaje);

  final String mensaje;

  @override
  String toString() => 'ErrorXtream: $mensaje';
}

/// Categoria en vivo recibida de la API Xtream.
class CategoriaXtream {
  const CategoriaXtream({required this.idOrigen, required this.nombre});

  final String idOrigen;
  final String nombre;
}

/// Canal en vivo recibido de la API Xtream, sin credenciales.
class CanalXtream {
  const CanalXtream({
    required this.idOrigen,
    required this.nombre,
    this.logo,
    this.tvgId,
    this.idCategoria,
  });

  final String idOrigen;
  final String nombre;
  final String? logo;
  final String? tvgId;
  final String? idCategoria;
}

/// Configuracion de conexion a un servidor Xtream Codes.
///
/// Las credenciales quedan solo en memoria y en la base local; nunca se
/// incluyen en errores ni en representaciones de texto.
class ConfigXtream {
  ConfigXtream({
    required String servidor,
    int? puerto,
    required String usuario,
    required String clave,
    String? extension,
    Duration tiempoEspera = tiempoEsperaXtream,
  }) : base = _normalizarBase(servidor, puerto),
       usuario = _validarRequerido(
         usuario,
         'El usuario Xtream no está configurado.',
       ),
       clave = _validarRequerido(clave, 'La clave Xtream no está configurada.'),
       extension = _normalizarExtension(extension),
       tiempoEspera = _validarTiempoEspera(tiempoEspera);

  /// Construye la configuracion leyendo una fuente Xtream ya guardada.
  factory ConfigXtream.desdeFuente(
    Fuente fuente, {
    String? extension,
    Duration tiempoEspera = tiempoEsperaXtream,
  }) {
    if (fuente.tipo != TipoFuente.xtream) {
      throw const ErrorXtream('La fuente indicada no es de tipo Xtream Codes.');
    }
    final servidor = fuente.servidor;
    final usuario = fuente.usuario;
    final clave = fuente.clave;
    if (servidor == null ||
        servidor.trim().isEmpty ||
        usuario == null ||
        usuario.trim().isEmpty ||
        clave == null ||
        clave.trim().isEmpty) {
      throw const ErrorXtream('La fuente Xtream está incompleta.');
    }
    return ConfigXtream(
      servidor: servidor,
      usuario: usuario,
      clave: clave,
      extension: extension,
      tiempoEspera: tiempoEspera,
    );
  }

  /// URL base normalizada (esquema, host y puerto), sin credenciales.
  final Uri base;
  final String usuario;
  final String clave;
  final String? extension;
  final Duration tiempoEspera;
}

Uri _normalizarBase(String servidor, int? puerto) {
  final texto = servidor.trim();
  if (texto.isEmpty) {
    throw const ErrorXtream('El servidor Xtream no está configurado.');
  }
  if (puerto != null && (puerto < 1 || puerto > 65535)) {
    throw const ErrorXtream('El puerto del servidor Xtream no es válido.');
  }
  final conEsquema = texto.contains('://') ? texto : 'http://$texto';
  Uri uri;
  try {
    uri = Uri.parse(conEsquema);
  } on FormatException {
    throw const ErrorXtream('El servidor Xtream no es una URL válida.');
  }
  final esquema = uri.scheme.toLowerCase();
  if (esquema != 'http' && esquema != 'https') {
    throw const ErrorXtream('El servidor Xtream debe usar HTTP o HTTPS.');
  }
  if (uri.host.isEmpty) {
    throw const ErrorXtream('El servidor Xtream no tiene un host válido.');
  }
  if (uri.userInfo.isNotEmpty) {
    throw const ErrorXtream(
      'El servidor Xtream no debe incluir credenciales en la URL.',
    );
  }
  if (uri.hasQuery || uri.hasFragment) {
    throw const ErrorXtream(
      'El servidor Xtream no debe incluir consulta ni fragmento.',
    );
  }
  if (uri.path.isNotEmpty && uri.path != '/') {
    throw const ErrorXtream(
      'El servidor Xtream debe ser una URL base sin ruta.',
    );
  }
  if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) {
    throw const ErrorXtream('El puerto del servidor Xtream no es válido.');
  }
  try {
    var base = uri.replace(
      scheme: esquema,
      path: '',
      query: null,
      fragment: null,
    );
    if (puerto != null) {
      base = base.replace(port: puerto);
    }
    return base;
  } on ArgumentError {
    throw const ErrorXtream('El servidor Xtream no es una URL válida.');
  } on FormatException {
    throw const ErrorXtream('El servidor Xtream no es una URL válida.');
  }
}

String _validarRequerido(String valor, String mensaje) {
  if (valor.trim().isEmpty) {
    throw ErrorXtream(mensaje);
  }
  return valor;
}

Duration _validarTiempoEspera(Duration valor) {
  if (valor <= Duration.zero) {
    throw const ErrorXtream(
      'El tiempo de espera de Xtream debe ser mayor que cero.',
    );
  }
  return valor;
}

String? _normalizarExtension(String? valor) {
  if (valor == null) {
    return null;
  }
  var extension = valor.trim();
  if (extension.isEmpty) {
    return null;
  }
  while (extension.startsWith('.')) {
    extension = extension.substring(1);
  }
  if (extension.isEmpty) {
    return null;
  }
  if (!RegExp(r'^[A-Za-z0-9]+$').hasMatch(extension)) {
    throw const ErrorXtream(
      'La extensión configurada para Xtream no es válida.',
    );
  }
  return extension;
}

String? _textoNoVacio(Object? valor) {
  if (valor is! String) {
    return null;
  }
  final texto = valor.trim();
  return texto.isEmpty ? null : texto;
}

String? _idComoTexto(Object? valor) {
  if (valor is String) {
    final texto = valor.trim();
    return texto.isEmpty ? null : texto;
  }
  if (valor is int) {
    return valor.toString();
  }
  if (valor is num && valor.isFinite && valor == valor.truncateToDouble()) {
    return valor.truncate().toString();
  }
  return null;
}

bool _authVerdadero(Object? valor) {
  if (valor == true || valor == 1) {
    return true;
  }
  if (valor is String) {
    final normalizado = valor.trim().toLowerCase();
    return normalizado == '1' || normalizado == 'true';
  }
  return false;
}

/// Cliente de la API estandar de Xtream Codes para canales en vivo.
///
/// Los errores se informan con [ErrorXtream] y mensajes estaticos; nunca se
/// expone la URL de la peticion, el cuerpo de respuesta ni las credenciales.
/// Las redirecciones HTTP no se siguen para no reenviar credenciales.
class ClienteXtream {
  ClienteXtream(this.config);

  final ConfigXtream config;

  /// Construye la URL de `player_api.php` con las credenciales en la consulta.
  Uri construirUrlApi({String? accion}) {
    final parametros = <String, String>{
      'username': config.usuario,
      'password': config.clave,
      if (accion != null && accion.isNotEmpty) 'action': accion,
    };
    return config.base.replace(
      path: '/player_api.php',
      queryParameters: parametros,
    );
  }

  /// Construye la URL de reproduccion en vivo del canal [idOrigen].
  ///
  /// La URL contiene las credenciales por requisito del reproductor; no debe
  /// mostrarse ni registrarse en errores o logs.
  Uri construirUrlEnVivo(String idOrigen, {String? extension}) {
    final id = idOrigen.trim();
    if (id.isEmpty) {
      throw const ErrorXtream('El identificador del canal no es válido.');
    }
    final extensionEfectiva = extension == null
        ? config.extension
        : _normalizarExtension(extension);
    final sufijo = extensionEfectiva == null ? '' : '.$extensionEfectiva';
    final ruta =
        '/live/${Uri.encodeComponent(config.usuario)}/'
        '${Uri.encodeComponent(config.clave)}/'
        '${Uri.encodeComponent(id)}$sufijo';
    return config.base.replace(path: ruta);
  }

  /// Autentica las credenciales contra `player_api.php`.
  Future<void> autenticar() async {
    final url = construirUrlApi();
    final json = await _obtenerJson(url, 'autenticar');
    if (json == null) {
      throw const ErrorXtream(
        'El servidor Xtream devolvió una respuesta vacía al autenticar.',
      );
    }
    if (json is! Map) {
      throw const ErrorXtream(
        'El servidor Xtream devolvió una respuesta no válida al autenticar.',
      );
    }
    final userInfo = json['user_info'];
    if (userInfo is! Map) {
      throw const ErrorXtream(
        'El servidor Xtream no devolvió datos de usuario al autenticar.',
      );
    }
    if (!_authVerdadero(userInfo['auth'])) {
      throw const ErrorXtream('El servidor Xtream rechazó las credenciales.');
    }
  }

  /// Descarga las categorias de canales en vivo.
  Future<List<CategoriaXtream>> obtenerCategoriasEnVivo() async {
    final url = construirUrlApi(accion: 'get_live_categories');
    final json = await _obtenerJson(url, 'obtener las categorías');
    if (json == null) {
      return const <CategoriaXtream>[];
    }
    if (json is! List) {
      throw const ErrorXtream(
        'El servidor Xtream devolvió una respuesta inesperada al obtener las categorías.',
      );
    }
    final categorias = <CategoriaXtream>[];
    for (final elemento in json) {
      if (elemento is! Map) {
        continue;
      }
      final id = _idComoTexto(elemento['category_id']);
      final nombre = _textoNoVacio(elemento['category_name']);
      if (id == null || nombre == null) {
        continue;
      }
      categorias.add(CategoriaXtream(idOrigen: id, nombre: nombre));
    }
    return categorias;
  }

  /// Descarga los canales en vivo.
  Future<List<CanalXtream>> obtenerCanalesEnVivo() async {
    final url = construirUrlApi(accion: 'get_live_streams');
    final json = await _obtenerJson(url, 'obtener los canales');
    if (json == null) {
      return const <CanalXtream>[];
    }
    if (json is! List) {
      throw const ErrorXtream(
        'El servidor Xtream devolvió una respuesta inesperada al obtener los canales.',
      );
    }
    final canales = <CanalXtream>[];
    for (final elemento in json) {
      if (elemento is! Map) {
        continue;
      }
      final id = _idComoTexto(elemento['stream_id']);
      final nombre = _textoNoVacio(elemento['name']);
      if (id == null || nombre == null) {
        continue;
      }
      canales.add(
        CanalXtream(
          idOrigen: id,
          nombre: nombre,
          logo: _textoNoVacio(elemento['stream_icon']),
          tvgId: _textoNoVacio(elemento['epg_channel_id']),
          idCategoria: _idComoTexto(elemento['category_id']),
        ),
      );
    }
    return canales;
  }

  Future<Object?> _obtenerJson(Uri url, String contexto) async {
    final texto = await _obtenerTexto(url);
    if (texto.trim().isEmpty) {
      return null;
    }
    try {
      return jsonDecode(texto);
    } on FormatException {
      throw ErrorXtream(
        'El servidor Xtream devolvió una respuesta no válida al $contexto.',
      );
    }
  }

  Future<String> _obtenerTexto(Uri url) async {
    final cliente = HttpClient()..connectionTimeout = config.tiempoEspera;
    try {
      final bytes = await _descargarBytes(
        cliente,
        url,
      ).timeout(config.tiempoEspera);
      return _decodificarTexto(bytes);
    } on ErrorXtream {
      rethrow;
    } on TimeoutException {
      throw const ErrorXtream(
        'La solicitud al servidor Xtream superó el tiempo de espera.',
      );
    } on IOException {
      throw const ErrorXtream('No se pudo conectar con el servidor Xtream.');
    } on ArgumentError {
      // HttpClient puede incluir la URI completa (con credenciales) en el
      // error; nunca se propaga.
      throw const ErrorXtream('La URL del servidor Xtream no es válida.');
    } on FormatException {
      throw const ErrorXtream(
        'El servidor Xtream devolvió una respuesta no válida.',
      );
    } on Exception {
      throw const ErrorXtream(
        'No se pudo completar la solicitud al servidor Xtream.',
      );
    } finally {
      cliente.close(force: true);
    }
  }
}

Future<List<int>> _descargarBytes(HttpClient cliente, Uri url) async {
  if ((url.scheme != 'http' && url.scheme != 'https') ||
      url.host.isEmpty ||
      url.userInfo.isNotEmpty) {
    throw const ErrorXtream('La URL del servidor Xtream no es válida.');
  }
  final solicitud = await cliente.getUrl(url);
  solicitud.followRedirects = false;
  final respuesta = await solicitud.close();
  if (respuesta.statusCode != HttpStatus.ok) {
    throw ErrorXtream(
      'El servidor Xtream respondió HTTP ${respuesta.statusCode}.',
    );
  }
  final acumulador = BytesBuilder(copy: false);
  await for (final parte in respuesta) {
    acumulador.add(parte);
  }
  return acumulador.takeBytes();
}

String _decodificarTexto(List<int> bytes) {
  final texto = utf8.decode(bytes, allowMalformed: true);
  if (texto.startsWith('\uFEFF')) {
    return texto.substring(1);
  }
  return texto;
}
