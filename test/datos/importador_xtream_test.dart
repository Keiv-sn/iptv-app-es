import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/base_datos.dart';
import 'package:iptv_app/datos/cliente_xtream.dart';
import 'package:iptv_app/datos/importador_xtream.dart';
import 'package:iptv_app/datos/repositorios_sqlite.dart';
import 'package:iptv_app/dominio/modelos.dart';
import 'package:sqflite/sqflite.dart' show Database;

const String usuarioFicticio = 'usuario-ficticio';
const String claveFicticia = 'clave-ficticia';
const String dominioFicticio = 'servidor.ejemplo.invalid';

String _baseLocal(HttpServer servidor) {
  return Uri(
    scheme: 'http',
    host: servidor.address.address,
    port: servidor.port,
  ).toString();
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
  late Database db;
  late RepositorioFuentesSqlite fuentes;
  late RepositorioCanalesSqlite canales;
  late ImportadorXtream importador;

  setUp(() async {
    db = await abrirBaseDatosEnMemoria();
    fuentes = RepositorioFuentesSqlite(db);
    canales = RepositorioCanalesSqlite(db);
    importador = ImportadorXtream(fuentes, canales);
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> crearFuenteXtream(
    HttpServer servidor, {
    String nombre = 'Xtream ficticio',
  }) {
    return fuentes.guardarFuente(
      Fuente(
        nombre: nombre,
        tipo: TipoFuente.xtream,
        servidor: _baseLocal(servidor),
        usuario: usuarioFicticio,
        clave: claveFicticia,
      ),
    );
  }

  test(
    'importa autenticando, guarda categorias como grupos y canales',
    () async {
      final solicitudes = <Uri>[];
      final servidor = await _servidorSimulado((solicitud) async {
        solicitudes.add(solicitud.uri);
        final parametros = solicitud.uri.queryParameters;
        final accion = parametros['action'];
        if (parametros['username'] != usuarioFicticio ||
            parametros['password'] != claveFicticia) {
          await _responderJson(solicitud, {
            'user_info': {
              'auth': 0,
              'message': '$usuarioFicticio $claveFicticia cuerpo-secreto',
            },
          });
          return;
        }
        if (accion == null) {
          await _responderJson(solicitud, {
            'user_info': {
              'username': usuarioFicticio,
              'password': claveFicticia,
              'auth': 1,
              'status': 'Active',
            },
            'server_info': {'url': dominioFicticio},
          });
          return;
        }
        if (accion == 'get_live_categories') {
          await _responderJson(solicitud, [
            {'category_id': '1', 'category_name': 'Deportes'},
            {'category_id': 2, 'category_name': 'Noticias'},
            {'category_id': '3', 'category_name': 'Categoría vacía'},
            {'category_id': '4', 'category_name': 'Deportes'},
          ]);
          return;
        }
        if (accion == 'get_live_streams') {
          await _responderJson(solicitud, [
            {
              'stream_id': 101,
              'name': 'Canal Deportes',
              'stream_icon': 'https://logos.ejemplo.invalid/101.png',
              'epg_channel_id': 'Deportes.cl',
              'category_id': '1',
            },
            {
              'stream_id': '102',
              'name': 'Canal Noticias',
              'stream_icon': '',
              'epg_channel_id': null,
              'category_id': 2,
            },
            {'stream_id': 103, 'name': 'Canal sin categoria'},
            {
              'stream_id': 104,
              'name': 'Canal categoria desconocida',
              'category_id': '99',
            },
            {
              'stream_id': 105,
              'name': 'Canal categoria duplicada',
              'category_id': '4',
            },
            {'name': 'Entrada sin id'},
          ]);
          return;
        }
        await _responderJson(solicitud, {
          'error': 'desconocido',
        }, statusCode: HttpStatus.notFound);
      });
      final fuenteId = await crearFuenteXtream(servidor);

      final resultado = await importador.importarEnVivo(
        fuenteId,
        tiempoEspera: const Duration(seconds: 2),
      );

      expect(solicitudes.map((uri) => uri.path).toSet(), {'/player_api.php'});
      expect(solicitudes.map((uri) => uri.queryParameters['action']), [
        null,
        'get_live_categories',
        'get_live_streams',
      ]);
      for (final uri in solicitudes) {
        expect(uri.queryParameters['username'], usuarioFicticio);
        expect(uri.queryParameters['password'], claveFicticia);
      }
      expect(resultado.fuenteId, fuenteId);
      expect(resultado.gruposGuardados, 4);
      expect(resultado.canalesGuardados, 5);
      expect(await canales.contarCanales(fuenteId), 5);

      final grupos = await canales.listarGrupos(fuenteId);
      expect(grupos, hasLength(4));
      expect(grupos.map((grupo) => grupo.nombre).toSet(), {
        'Deportes',
        'Noticias',
        'Categoría vacía',
        'Sin grupo',
      });
      final nombrePorGrupo = {
        for (final grupo in grupos) grupo.id!: grupo.nombre,
      };
      final guardados = await canales.listarCanales(fuenteId);
      expect(guardados, hasLength(5));
      final base = _baseLocal(servidor);

      final primero = guardados[0];
      expect(primero.nombre, 'Canal Deportes');
      expect(primero.url, '$base/live/$usuarioFicticio/$claveFicticia/101');
      expect(nombrePorGrupo[primero.grupoId], 'Deportes');
      expect(primero.tvgId, 'Deportes.cl');
      expect(primero.logo, 'https://logos.ejemplo.invalid/101.png');
      expect(primero.idOrigen, '101');
      expect(primero.httpReferrer, isNull);
      expect(primero.httpUserAgent, isNull);

      final segundo = guardados[1];
      expect(segundo.nombre, 'Canal Noticias');
      expect(segundo.url, '$base/live/$usuarioFicticio/$claveFicticia/102');
      expect(nombrePorGrupo[segundo.grupoId], 'Noticias');
      expect(segundo.tvgId, isNull);
      expect(segundo.logo, isNull);
      expect(segundo.idOrigen, '102');

      final tercero = guardados[2];
      expect(tercero.nombre, 'Canal sin categoria');
      expect(tercero.url, '$base/live/$usuarioFicticio/$claveFicticia/103');
      expect(nombrePorGrupo[tercero.grupoId], 'Sin grupo');
      expect(tercero.idOrigen, '103');

      final cuarto = guardados[3];
      expect(cuarto.nombre, 'Canal categoria desconocida');
      expect(cuarto.url, '$base/live/$usuarioFicticio/$claveFicticia/104');
      expect(nombrePorGrupo[cuarto.grupoId], 'Sin grupo');
      expect(cuarto.idOrigen, '104');

      final quinto = guardados[4];
      expect(quinto.nombre, 'Canal categoria duplicada');
      expect(quinto.url, '$base/live/$usuarioFicticio/$claveFicticia/105');
      expect(nombrePorGrupo[quinto.grupoId], 'Deportes');
      expect(quinto.idOrigen, '105');

      final grupoSinGrupo = grupos.firstWhere(
        (grupo) => grupo.nombre == 'Sin grupo',
      );
      final canalesSinGrupo = await canales.listarCanales(
        fuenteId,
        grupoId: grupoSinGrupo.id,
      );
      expect(canalesSinGrupo.map((canal) => canal.idOrigen), ['103', '104']);
      final porTvgId = await canales.listarCanalesPorTvgId('Deportes.cl');
      expect(porTvgId.map((canal) => canal.idOrigen), ['101']);
      final busqueda = await canales.buscarCanales(
        'noticias',
        fuenteId: fuenteId,
      );
      expect(busqueda.map((canal) => canal.nombre), contains('Canal Noticias'));
    },
  );

  test(
    'tolera categorias y canales vacios sin crear grupos ni canales',
    () async {
      final acciones = <String?>[];
      final servidor = await _servidorSimulado((solicitud) async {
        final accion = solicitud.uri.queryParameters['action'];
        acciones.add(accion);
        if (accion == null) {
          await _responderJson(solicitud, {
            'user_info': {'auth': 1, 'status': 'Active'},
          });
          return;
        }
        if (accion == 'get_live_categories') {
          await _escribirRespuesta(solicitud, '[]');
          return;
        }
        if (accion == 'get_live_streams') {
          await _escribirRespuesta(solicitud, '');
          return;
        }
        await _responderJson(solicitud, {
          'error': 'desconocido',
        }, statusCode: HttpStatus.notFound);
      });
      final fuenteId = await crearFuenteXtream(servidor);

      final resultado = await importador.importarEnVivo(
        fuenteId,
        tiempoEspera: const Duration(seconds: 2),
      );

      expect(acciones, [null, 'get_live_categories', 'get_live_streams']);
      expect(resultado.fuenteId, fuenteId);
      expect(resultado.gruposGuardados, 0);
      expect(resultado.canalesGuardados, 0);
      expect(await canales.listarGrupos(fuenteId), isEmpty);
      expect(await canales.listarCanales(fuenteId), isEmpty);
    },
  );

  test(
    'rechaza credenciales sin escribir en SQLite ni exponer secretos',
    () async {
      var solicitudes = 0;
      final servidor = await _servidorSimulado((solicitud) async {
        solicitudes++;
        await _responderJson(solicitud, {
          'user_info': {
            'auth': 0,
            'message': '$usuarioFicticio $claveFicticia cuerpo-secreto',
          },
        });
      });
      final fuenteId = await crearFuenteXtream(servidor);

      final error = await _capturar(() async {
        await importador.importarEnVivo(
          fuenteId,
          tiempoEspera: const Duration(seconds: 2),
        );
      });

      expect(error, isA<ErrorXtream>());
      expect(error.toString(), contains('credenciales'));
      _esperarErrorSanitizado(
        error,
        extras: [servidor.address.address, 'cuerpo-secreto'],
      );
      expect(solicitudes, 1);
      expect(await canales.listarGrupos(fuenteId), isEmpty);
      expect(await canales.contarCanales(fuenteId), 0);
    },
  );

  test(
    'no guarda nada si falla la descarga de canales tras autenticar',
    () async {
      final acciones = <String?>[];
      final servidor = await _servidorSimulado((solicitud) async {
        final accion = solicitud.uri.queryParameters['action'];
        acciones.add(accion);
        if (accion == null) {
          await _responderJson(solicitud, {
            'user_info': {'auth': 1},
          });
          return;
        }
        if (accion == 'get_live_categories') {
          await _responderJson(solicitud, [
            {'category_id': '1', 'category_name': 'Deportes'},
          ]);
          return;
        }
        await _escribirRespuesta(
          solicitud,
          '$usuarioFicticio $claveFicticia cuerpo-secreto',
          statusCode: HttpStatus.internalServerError,
        );
      });
      final fuenteId = await crearFuenteXtream(servidor);

      final error = await _capturar(() async {
        await importador.importarEnVivo(
          fuenteId,
          tiempoEspera: const Duration(seconds: 2),
        );
      });

      expect(error, isA<ErrorXtream>());
      expect(error.toString(), contains('500'));
      _esperarErrorSanitizado(
        error,
        extras: [servidor.address.address, 'cuerpo-secreto'],
      );
      expect(acciones, [null, 'get_live_categories', 'get_live_streams']);
      expect(await canales.listarGrupos(fuenteId), isEmpty);
      expect(await canales.contarCanales(fuenteId), 0);
    },
  );

  test(
    'rechaza fuentes inexistentes, no Xtream o incompletas sin exponer datos',
    () async {
      final errorInexistente = await _capturar(() async {
        await importador.importarEnVivo(
          999,
          tiempoEspera: const Duration(seconds: 2),
        );
      });
      _esperarErrorSanitizado(errorInexistente);

      final fuenteM3uId = await fuentes.guardarFuente(
        const Fuente(
          nombre: 'Lista M3U',
          tipo: TipoFuente.m3uUrl,
          url: 'https://lista.ejemplo.invalid/lista.m3u',
        ),
      );
      final errorTipo = await _capturar(() async {
        await importador.importarEnVivo(
          fuenteM3uId,
          tiempoEspera: const Duration(seconds: 2),
        );
      });
      _esperarErrorSanitizado(errorTipo);

      final fuenteIncompletaId = await fuentes.guardarFuente(
        const Fuente(
          nombre: 'Xtream incompleta',
          tipo: TipoFuente.xtream,
          servidor: 'http://$dominioFicticio',
          usuario: usuarioFicticio,
          clave: '   ',
        ),
      );
      final errorIncompleta = await _capturar(() async {
        await importador.importarEnVivo(
          fuenteIncompletaId,
          tiempoEspera: const Duration(seconds: 2),
        );
      });
      _esperarErrorSanitizado(errorIncompleta);
      expect(await canales.listarGrupos(fuenteIncompletaId), isEmpty);
      expect(await canales.contarCanales(fuenteIncompletaId), 0);
    },
  );

  test('aplica la extension configurable a las URLs importadas', () async {
    final servidor = await _servidorSimulado((solicitud) async {
      final accion = solicitud.uri.queryParameters['action'];
      if (accion == null) {
        await _responderJson(solicitud, {
          'user_info': {'auth': true},
        });
        return;
      }
      if (accion == 'get_live_categories') {
        await _responderJson(solicitud, [
          {'category_id': '1', 'category_name': 'Deportes'},
        ]);
        return;
      }
      await _responderJson(solicitud, [
        {'stream_id': 201, 'name': 'Canal con extension', 'category_id': '1'},
      ]);
    });
    final fuenteId = await crearFuenteXtream(servidor);

    final resultado = await importador.importarEnVivo(
      fuenteId,
      extension: 'm3u8',
      tiempoEspera: const Duration(seconds: 2),
    );

    expect(resultado.gruposGuardados, 1);
    expect(resultado.canalesGuardados, 1);
    final guardado = (await canales.listarCanales(fuenteId)).single;
    expect(
      guardado.url,
      '${_baseLocal(servidor)}/live/'
      '$usuarioFicticio/$claveFicticia/201.m3u8',
    );
    expect(guardado.idOrigen, '201');
  });

  test(
    'propaga el timeout sin escribir en SQLite ni exponer secretos',
    () async {
      final servidor = await _servidorSimulado((_) {
        // No se responde para forzar el tiempo de espera.
      });
      final fuenteId = await crearFuenteXtream(servidor);
      final cronometro = Stopwatch()..start();

      final error = await _capturar(() async {
        await importador.importarEnVivo(
          fuenteId,
          tiempoEspera: const Duration(milliseconds: 80),
        );
      });

      cronometro.stop();
      expect(error, isA<ErrorXtream>());
      expect(cronometro.elapsed, lessThan(const Duration(seconds: 2)));
      _esperarErrorSanitizado(error, extras: [servidor.address.address]);
      expect(await canales.listarGrupos(fuenteId), isEmpty);
      expect(await canales.contarCanales(fuenteId), 0);
    },
  );
}
