import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/cliente_xtream.dart';

const String usuarioFicticio = 'usuario-ficticio';
const String claveFicticia = 'clave-ficticia';
const String dominioFicticio = 'servidor.ejemplo.invalid';

ConfigXtream _configuracion({
  String servidor = 'http://$dominioFicticio',
  int? puerto,
  String? extension,
  Duration tiempoEspera = const Duration(seconds: 2),
}) {
  return ConfigXtream(
    servidor: servidor,
    puerto: puerto,
    usuario: usuarioFicticio,
    clave: claveFicticia,
    extension: extension,
    tiempoEspera: tiempoEspera,
  );
}

ConfigXtream _configuracionLocal(
  HttpServer servidor, {
  String? extension,
  Duration tiempoEspera = const Duration(seconds: 2),
}) {
  final base = Uri(
    scheme: 'http',
    host: servidor.address.address,
    port: servidor.port,
  ).toString();
  return _configuracion(
    servidor: base,
    extension: extension,
    tiempoEspera: tiempoEspera,
  );
}

Future<HttpServer> _servidorSimulado(
  FutureOr<void> Function(HttpRequest solicitud) atender,
) async {
  final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => servidor.close(force: true));
  servidor.listen((solicitud) async {
    await atender(solicitud);
  });
  return servidor;
}

Future<void> _escribirRespuesta(
  HttpRequest solicitud,
  String cuerpo, {
  int statusCode = HttpStatus.ok,
}) async {
  solicitud.response.statusCode = statusCode;
  solicitud.response.headers.contentType = ContentType.json;
  solicitud.response.write(cuerpo);
  await solicitud.response.close();
}

Future<void> _responderJson(
  HttpRequest solicitud,
  Object? cuerpo, {
  int statusCode = HttpStatus.ok,
}) {
  return _escribirRespuesta(
    solicitud,
    jsonEncode(cuerpo),
    statusCode: statusCode,
  );
}

Future<Object?> _capturar(Future<void> Function() accion) async {
  try {
    await accion();
  } catch (error) {
    return error;
  }
  return null;
}

Object? _capturarSync(void Function() accion) {
  try {
    accion();
  } catch (error) {
    return error;
  }
  return null;
}

void _esperarErrorSanitizado(Object? error, {List<String> extras = const []}) {
  expect(error, isA<ErrorXtream>());
  final mensaje = error.toString();
  for (final prohibido in <String>[
    usuarioFicticio,
    claveFicticia,
    dominioFicticio,
    'player_api',
    '/live',
    '://',
    ...extras,
  ]) {
    expect(
      mensaje,
      isNot(contains(prohibido)),
      reason: 'El error no debe exponer "$prohibido": $mensaje',
    );
  }
  expect((error as ErrorXtream).mensaje, isNotEmpty);
}

void main() {
  test('construye URLs de player_api.php con host, puerto y accion', () {
    final cliente = ClienteXtream(
      _configuracion(servidor: 'http://$dominioFicticio/', puerto: 8080),
    );

    final autenticacion = cliente.construirUrlApi();

    expect(autenticacion.scheme, 'http');
    expect(autenticacion.host, dominioFicticio);
    expect(autenticacion.port, 8080);
    expect(autenticacion.path, '/player_api.php');
    expect(autenticacion.queryParameters, {
      'username': usuarioFicticio,
      'password': claveFicticia,
    });

    final categorias = cliente.construirUrlApi(accion: 'get_live_categories');
    expect(categorias.path, '/player_api.php');
    expect(categorias.queryParameters, {
      'username': usuarioFicticio,
      'password': claveFicticia,
      'action': 'get_live_categories',
    });

    final canales = cliente.construirUrlApi(accion: 'get_live_streams');
    expect(canales.queryParameters['action'], 'get_live_streams');
  });

  test('acepta servidor sin esquema y HTTPS con puerto', () {
    final sinEsquema = ClienteXtream(
      _configuracion(servidor: dominioFicticio, puerto: 8080),
    );
    final urlSinEsquema = sinEsquema.construirUrlApi();
    expect(urlSinEsquema.scheme, 'http');
    expect(urlSinEsquema.host, dominioFicticio);
    expect(urlSinEsquema.port, 8080);

    final https = ClienteXtream(
      _configuracion(servidor: 'https://$dominioFicticio', puerto: 8443),
    );
    final urlHttps = https.construirUrlApi(accion: 'get_live_streams');
    expect(urlHttps.scheme, 'https');
    expect(urlHttps.port, 8443);
    expect(urlHttps.path, '/player_api.php');
  });

  test('construye URL de reproduccion sin extension por defecto', () {
    final cliente = ClienteXtream(
      _configuracion(servidor: 'http://$dominioFicticio', puerto: 8080),
    );

    final url = cliente.construirUrlEnVivo('101');

    expect(
      url.toString(),
      'http://$dominioFicticio:8080/live/'
      '$usuarioFicticio/$claveFicticia/101',
    );
    expect(url.pathSegments, ['live', usuarioFicticio, claveFicticia, '101']);
  });

  test('construye URL de reproduccion con extension configurable', () {
    final cliente = ClienteXtream(
      _configuracion(
        servidor: 'http://$dominioFicticio',
        puerto: 8080,
        extension: '.m3u8',
      ),
    );

    expect(
      cliente.construirUrlEnVivo('101').toString(),
      'http://$dominioFicticio:8080/live/'
      '$usuarioFicticio/$claveFicticia/101.m3u8',
    );
    expect(
      cliente.construirUrlEnVivo('101', extension: 'ts').toString(),
      'http://$dominioFicticio:8080/live/'
      '$usuarioFicticio/$claveFicticia/101.ts',
    );
    expect(
      cliente.construirUrlEnVivo('101', extension: '').toString(),
      endsWith('/101'),
    );
  });

  test(
    'codifica credenciales e id como segmentos de la URL de reproduccion',
    () {
      final cliente = ClienteXtream(
        ConfigXtream(
          servidor: 'http://$dominioFicticio',
          puerto: 8080,
          usuario: 'usuario@ficticio',
          clave: 'clave/ficticia',
        ),
      );

      final url = cliente.construirUrlEnVivo('101');

      expect(
        url.toString(),
        'http://$dominioFicticio:8080/live/'
        'usuario%40ficticio/clave%2Fficticia/101',
      );
      expect(url.pathSegments, [
        'live',
        'usuario@ficticio',
        'clave/ficticia',
        '101',
      ]);
    },
  );

  test('rechaza configuracion invalida sin exponer credenciales', () {
    final casos = <ConfigXtream Function()>[
      () => ConfigXtream(
        servidor: 'ftp://$dominioFicticio',
        usuario: usuarioFicticio,
        clave: claveFicticia,
      ),
      () => ConfigXtream(
        servidor: 'http://$usuarioFicticio:$claveFicticia@$dominioFicticio',
        usuario: usuarioFicticio,
        clave: claveFicticia,
      ),
      () => ConfigXtream(
        servidor: 'http://$dominioFicticio/panel',
        usuario: usuarioFicticio,
        clave: claveFicticia,
      ),
      () => ConfigXtream(
        servidor: 'http://$dominioFicticio?consulta=secreta',
        usuario: usuarioFicticio,
        clave: claveFicticia,
      ),
      () => ConfigXtream(
        servidor: 'http://',
        usuario: usuarioFicticio,
        clave: claveFicticia,
      ),
      () => ConfigXtream(
        servidor: 'http://$dominioFicticio:99999',
        usuario: usuarioFicticio,
        clave: claveFicticia,
      ),
      () => ConfigXtream(
        servidor: 'http://$dominioFicticio',
        puerto: 70000,
        usuario: usuarioFicticio,
        clave: claveFicticia,
      ),
      () => ConfigXtream(
        servidor: 'http://$dominioFicticio',
        usuario: '',
        clave: claveFicticia,
      ),
      () => ConfigXtream(
        servidor: 'http://$dominioFicticio',
        usuario: usuarioFicticio,
        clave: '   ',
      ),
      () => ConfigXtream(
        servidor: 'http://$dominioFicticio',
        usuario: usuarioFicticio,
        clave: claveFicticia,
        extension: 'ts?x=1',
      ),
      () => ConfigXtream(
        servidor: 'http://$dominioFicticio',
        usuario: usuarioFicticio,
        clave: claveFicticia,
        tiempoEspera: Duration.zero,
      ),
    ];

    for (final crear in casos) {
      final error = _capturarSync(crear);
      _esperarErrorSanitizado(error);
    }
  });

  test(
    'rechaza id o extension invalidos al construir la URL de reproduccion',
    () {
      final cliente = ClienteXtream(
        _configuracion(servidor: 'http://$dominioFicticio', puerto: 8080),
      );

      final errorId = _capturarSync(() {
        cliente.construirUrlEnVivo('   ');
      });
      _esperarErrorSanitizado(errorId);

      final errorExtension = _capturarSync(() {
        cliente.construirUrlEnVivo('101', extension: '../secreto');
      });
      _esperarErrorSanitizado(errorExtension);
    },
  );

  test('autentica contra el servidor local simulado', () async {
    final solicitudes = <Uri>[];
    final servidor = await _servidorSimulado((solicitud) async {
      solicitudes.add(solicitud.uri);
      await _responderJson(solicitud, {
        'user_info': {
          'username': usuarioFicticio,
          'password': claveFicticia,
          'auth': 1,
          'status': 'Active',
        },
        'server_info': {'url': dominioFicticio},
      });
    });
    final cliente = ClienteXtream(_configuracionLocal(servidor));

    await cliente.autenticar();

    expect(solicitudes, hasLength(1));
    expect(solicitudes.single.path, '/player_api.php');
    expect(solicitudes.single.queryParameters, {
      'username': usuarioFicticio,
      'password': claveFicticia,
    });
  });

  test('acepta auth numerico, booleano y de texto', () async {
    final valores = <Object?>[1, true, '1'];
    var indice = 0;
    final servidor = await _servidorSimulado((solicitud) async {
      await _responderJson(solicitud, {
        'user_info': {'auth': valores[indice++]},
      });
    });
    final cliente = ClienteXtream(_configuracionLocal(servidor));

    for (var i = 0; i < valores.length; i++) {
      await cliente.autenticar();
    }

    expect(indice, valores.length);
  });

  test('rechaza auth falso sin exponer credenciales ni cuerpo', () async {
    final valores = <Object?>[0, false, '0', null];
    var indice = 0;
    final servidor = await _servidorSimulado((solicitud) async {
      await _responderJson(solicitud, {
        'user_info': {
          'auth': valores[indice++],
          'message':
              'Credenciales $usuarioFicticio $claveFicticia cuerpo-secreto',
        },
      });
    });
    final cliente = ClienteXtream(_configuracionLocal(servidor));

    for (var i = 0; i < valores.length; i++) {
      final error = await _capturar(cliente.autenticar);
      expect(error, isA<ErrorXtream>());
      expect(error.toString(), contains('credenciales'));
      _esperarErrorSanitizado(
        error,
        extras: [servidor.address.address, 'cuerpo-secreto'],
      );
    }
  });

  test(
    'informa autenticacion vacia o con JSON invalido sin exponer datos',
    () async {
      final cuerpos = <String>[
        '',
        '{invalido $usuarioFicticio $claveFicticia cuerpo-secreto',
      ];
      var indice = 0;
      final servidor = await _servidorSimulado((solicitud) async {
        await _escribirRespuesta(solicitud, cuerpos[indice++]);
      });
      final cliente = ClienteXtream(_configuracionLocal(servidor));

      for (var i = 0; i < cuerpos.length; i++) {
        final error = await _capturar(cliente.autenticar);
        _esperarErrorSanitizado(
          error,
          extras: [servidor.address.address, 'cuerpo-secreto'],
        );
      }
    },
  );

  test(
    'informa HTTP no 200 al autenticar sin exponer URL ni credenciales',
    () async {
      final servidor = await _servidorSimulado((solicitud) async {
        await _escribirRespuesta(
          solicitud,
          'usuario-ficticio clave-ficticia cuerpo-secreto',
          statusCode: HttpStatus.unauthorized,
        );
      });
      final cliente = ClienteXtream(_configuracionLocal(servidor));

      final error = await _capturar(cliente.autenticar);

      expect(error, isA<ErrorXtream>());
      expect(error.toString(), contains('401'));
      _esperarErrorSanitizado(
        error,
        extras: [servidor.address.address, 'cuerpo-secreto'],
      );
    },
  );

  test('obtiene categorias en vivo del servidor simulado', () async {
    final solicitudes = <Uri>[];
    final servidor = await _servidorSimulado((solicitud) async {
      solicitudes.add(solicitud.uri);
      await _responderJson(solicitud, [
        {'category_id': '1', 'category_name': 'Deportes', 'parent_id': 0},
        {'category_id': 2, 'category_name': 'Noticias'},
        {'category_id': '3', 'category_name': '   '},
        {'category_name': 'Sin id'},
        {'category_id': '', 'category_name': 'Id vacio'},
        'no-es-un-mapa',
        {'category_id': 4, 'category_name': '  Cine  '},
      ]);
    });
    final cliente = ClienteXtream(_configuracionLocal(servidor));

    final categorias = await cliente.obtenerCategoriasEnVivo();

    expect(solicitudes, hasLength(1));
    expect(solicitudes.single.path, '/player_api.php');
    expect(solicitudes.single.queryParameters, {
      'username': usuarioFicticio,
      'password': claveFicticia,
      'action': 'get_live_categories',
    });
    expect(categorias.map((categoria) => categoria.idOrigen), ['1', '2', '4']);
    expect(categorias.map((categoria) => categoria.nombre), [
      'Deportes',
      'Noticias',
      'Cine',
    ]);
  });

  test('tolera categorias vacias, espacios, [] o null', () async {
    final cuerpos = <String>['', '   ', '[]', 'null'];
    var indice = 0;
    final servidor = await _servidorSimulado((solicitud) async {
      await _escribirRespuesta(solicitud, cuerpos[indice++]);
    });
    final cliente = ClienteXtream(_configuracionLocal(servidor));

    for (var i = 0; i < cuerpos.length; i++) {
      expect(await cliente.obtenerCategoriasEnVivo(), isEmpty);
    }
  });

  test('obtiene canales en vivo con campos opcionales y tolerancia', () async {
    final solicitudes = <Uri>[];
    final servidor = await _servidorSimulado((solicitud) async {
      solicitudes.add(solicitud.uri);
      await _responderJson(solicitud, [
        {
          'num': 1,
          'name': 'Canal Uno',
          'stream_id': 101,
          'stream_icon': 'https://logos.ejemplo.invalid/uno.png',
          'epg_channel_id': 'CanalUno.cl',
          'category_id': '1',
          'stream_type': 'live',
        },
        {
          'name': ' Canal Dos ',
          'stream_id': ' 102 ',
          'stream_icon': '',
          'epg_channel_id': null,
          'category_id': 2,
        },
        {'name': 'Canal sin logo ni epg', 'stream_id': 103},
        {'name': 'Sin id'},
        {'stream_id': 104},
        {'stream_id': '', 'name': 'Id vacio'},
        {'stream_id': 105, 'name': '  '},
        'no-es-un-mapa',
      ]);
    });
    final cliente = ClienteXtream(_configuracionLocal(servidor));

    final canales = await cliente.obtenerCanalesEnVivo();

    expect(solicitudes, hasLength(1));
    expect(solicitudes.single.path, '/player_api.php');
    expect(solicitudes.single.queryParameters, {
      'username': usuarioFicticio,
      'password': claveFicticia,
      'action': 'get_live_streams',
    });
    expect(canales.map((canal) => canal.idOrigen), ['101', '102', '103']);
    expect(canales.map((canal) => canal.nombre), [
      'Canal Uno',
      'Canal Dos',
      'Canal sin logo ni epg',
    ]);
    expect(canales[0].logo, 'https://logos.ejemplo.invalid/uno.png');
    expect(canales[0].tvgId, 'CanalUno.cl');
    expect(canales[0].idCategoria, '1');
    expect(canales[1].logo, isNull);
    expect(canales[1].tvgId, isNull);
    expect(canales[1].idCategoria, '2');
    expect(canales[2].logo, isNull);
    expect(canales[2].tvgId, isNull);
    expect(canales[2].idCategoria, isNull);
  });

  test('tolera canales vacios, [] o null', () async {
    final cuerpos = <String>['', '[]', 'null'];
    var indice = 0;
    final servidor = await _servidorSimulado((solicitud) async {
      await _escribirRespuesta(solicitud, cuerpos[indice++]);
    });
    final cliente = ClienteXtream(_configuracionLocal(servidor));

    for (var i = 0; i < cuerpos.length; i++) {
      expect(await cliente.obtenerCanalesEnVivo(), isEmpty);
    }
  });

  test(
    'informa JSON invalido en categorias y canales sin exponer datos',
    () async {
      final servidor = await _servidorSimulado((solicitud) async {
        await _escribirRespuesta(
          solicitud,
          '{invalido $usuarioFicticio $claveFicticia cuerpo-secreto',
        );
      });
      final cliente = ClienteXtream(_configuracionLocal(servidor));

      final errorCategorias = await _capturar(cliente.obtenerCategoriasEnVivo);
      _esperarErrorSanitizado(
        errorCategorias,
        extras: [servidor.address.address, 'cuerpo-secreto'],
      );

      final errorCanales = await _capturar(cliente.obtenerCanalesEnVivo);
      _esperarErrorSanitizado(
        errorCanales,
        extras: [servidor.address.address, 'cuerpo-secreto'],
      );
    },
  );

  test('rechaza respuestas que no son lista en categorias y canales', () async {
    final servidor = await _servidorSimulado((solicitud) async {
      await _responderJson(solicitud, {
        'user_info': {'auth': 1},
        'server_info': {'url': dominioFicticio},
      });
    });
    final cliente = ClienteXtream(_configuracionLocal(servidor));

    final errorCategorias = await _capturar(cliente.obtenerCategoriasEnVivo);
    _esperarErrorSanitizado(
      errorCategorias,
      extras: [servidor.address.address],
    );

    final errorCanales = await _capturar(cliente.obtenerCanalesEnVivo);
    _esperarErrorSanitizado(errorCanales, extras: [servidor.address.address]);
  });

  test(
    'informa HTTP no 200 al obtener canales sin exponer URL ni credenciales',
    () async {
      final servidor = await _servidorSimulado((solicitud) async {
        await _escribirRespuesta(
          solicitud,
          'usuario-ficticio clave-ficticia cuerpo-secreto',
          statusCode: HttpStatus.internalServerError,
        );
      });
      final cliente = ClienteXtream(_configuracionLocal(servidor));

      final error = await _capturar(cliente.obtenerCanalesEnVivo);

      expect(error, isA<ErrorXtream>());
      expect(error.toString(), contains('500'));
      _esperarErrorSanitizado(
        error,
        extras: [servidor.address.address, 'cuerpo-secreto'],
      );
    },
  );

  test('no sigue redirecciones para no reenviar credenciales', () async {
    var destinoSolicitado = false;
    final servidor = await _servidorSimulado((solicitud) async {
      if (solicitud.uri.path == '/player_api.php') {
        solicitud.response.statusCode = HttpStatus.found;
        solicitud.response.headers.set(HttpHeaders.locationHeader, '/otro');
        await solicitud.response.close();
        return;
      }
      destinoSolicitado = true;
      await _responderJson(solicitud, {
        'user_info': {'auth': 1},
      });
    });
    final cliente = ClienteXtream(_configuracionLocal(servidor));

    final error = await _capturar(cliente.autenticar);

    expect(error, isA<ErrorXtream>());
    expect(error.toString(), contains('302'));
    expect(destinoSolicitado, isFalse);
    _esperarErrorSanitizado(error, extras: [servidor.address.address]);
  });

  test('agota el tiempo de espera sin exponer URL ni credenciales', () async {
    final servidor = await _servidorSimulado((_) {
      // No se responde para forzar el tiempo de espera.
    });
    final cliente = ClienteXtream(
      _configuracionLocal(
        servidor,
        tiempoEspera: const Duration(milliseconds: 80),
      ),
    );
    final cronometro = Stopwatch()..start();

    final error = await _capturar(cliente.autenticar);

    cronometro.stop();
    expect(error, isA<ErrorXtream>());
    expect(cronometro.elapsed, lessThan(const Duration(seconds: 2)));
    _esperarErrorSanitizado(error, extras: [servidor.address.address]);
  });
}
