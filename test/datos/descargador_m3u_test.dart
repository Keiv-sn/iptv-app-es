import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/descargador_m3u.dart';

void main() {
  late Directory temporal;

  setUp(() async {
    temporal = await Directory.systemTemp.createTemp('iptv_m3u_');
  });

  tearDown(() async {
    if (await temporal.exists()) {
      await temporal.delete(recursive: true);
    }
  });

  test('decodifica UTF-8 con reemplazo en bytes invalidos y quita BOM', () {
    final bytes = <int>[
      0xEF,
      0xBB,
      0xBF,
      ...utf8.encode('#EXTM3U\r\n#EXTINF:-1,Canal '),
      0xFF,
      ...utf8.encode('\r\nhttps://stream.ejemplo.invalid/x\r\n'),
    ];

    final texto = decodificarUtf8M3u(bytes);

    expect(texto.startsWith('#EXTM3U\r\n'), isTrue);
    expect(texto, contains('Canal \uFFFD'));
  });

  test('lee un archivo local con BOM, CRLF y bytes invalidos', () async {
    final archivo = File('${temporal.path}${Platform.pathSeparator}lista.m3u');
    await archivo.writeAsBytes([
      0xEF,
      0xBB,
      0xBF,
      ...utf8.encode('#EXTM3U\r\n#EXTINF:-1,Canal '),
      0xFF,
      ...utf8.encode('\r\nhttps://stream.ejemplo.invalid/x\r\n'),
    ]);

    final texto = await leerArchivoM3u(archivo.path);

    expect(texto.startsWith('#EXTM3U\r\n'), isTrue);
    expect(texto, contains('Canal \uFFFD'));
  });

  test('informa ErrorM3u si el archivo local no existe', () async {
    final ruta = '${temporal.path}${Platform.pathSeparator}no-existe.m3u';

    await expectLater(leerArchivoM3u(ruta), throwsA(isA<ErrorM3u>()));
  });

  test('descarga una lista desde un servidor HTTP local', () async {
    const contenido =
        '#EXTM3U\r\n'
        '#EXTINF:-1,Canal con credenciales ficticias\r\n'
        'http://usuario-ficticio:clave-ficticia@stream.ejemplo.invalid/live/x\r\n';
    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => servidor.close(force: true));
    servidor.listen((solicitud) async {
      expect(solicitud.uri.path, '/lista.m3u');
      solicitud.response.add([0xEF, 0xBB, 0xBF, ...utf8.encode(contenido)]);
      await solicitud.response.close();
    });
    final url = Uri(
      scheme: 'http',
      host: servidor.address.address,
      port: servidor.port,
      path: '/lista.m3u',
    );

    final texto = await descargarM3u(
      url,
      tiempoEspera: const Duration(seconds: 2),
    );

    expect(texto, contenido);
  });

  test('informa HTTP no exitoso sin exponer URL ni credenciales', () async {
    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => servidor.close(force: true));
    servidor.listen((solicitud) async {
      solicitud.response.statusCode = HttpStatus.notFound;
      await solicitud.response.close();
    });
    final url = Uri(
      scheme: 'http',
      userInfo: 'usuario-ficticio:clave-ficticia',
      host: servidor.address.address,
      port: servidor.port,
      path: '/lista-secreta.m3u',
    );

    Object? error;
    try {
      await descargarM3u(url, tiempoEspera: const Duration(seconds: 2));
    } catch (capturado) {
      error = capturado;
    }

    expect(error, isA<ErrorM3u>());
    final mensaje = error.toString();
    expect(mensaje, contains('404'));
    expect(mensaje, isNot(contains('usuario-ficticio')));
    expect(mensaje, isNot(contains('clave-ficticia')));
    expect(mensaje, isNot(contains('lista-secreta.m3u')));
    expect(mensaje, isNot(contains(servidor.address.address)));
  });

  test('agota el tiempo de espera sin exponer la URL', () async {
    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => servidor.close(force: true));
    servidor.listen((_) {
      // No se responde para forzar el tiempo de espera del cliente.
    });
    final url = Uri(
      scheme: 'http',
      host: servidor.address.address,
      port: servidor.port,
      path: '/lenta.m3u',
      queryParameters: const {'token': 'secreto-ficticio'},
    );
    final cronometro = Stopwatch()..start();

    Object? error;
    try {
      await descargarM3u(url, tiempoEspera: const Duration(milliseconds: 80));
    } catch (capturado) {
      error = capturado;
    }
    cronometro.stop();

    expect(error, isA<ErrorM3u>());
    expect(cronometro.elapsed, lessThan(const Duration(seconds: 2)));
    final mensaje = error.toString();
    expect(mensaje, isNot(contains('lenta.m3u')));
    expect(mensaje, isNot(contains('secreto-ficticio')));
    expect(mensaje, isNot(contains(servidor.address.address)));
  });

  test('rechaza un esquema no HTTP sin exponer URL ni credenciales', () async {
    final url = Uri.parse(
      'ftp://usuario-ficticio:clave-ficticia@'
      'servidor.ejemplo.invalid/lista-secreta.m3u?token=secreto-ficticio',
    );

    Object? error;
    try {
      await descargarM3u(url, tiempoEspera: const Duration(seconds: 1));
    } catch (capturado) {
      error = capturado;
    }

    expect(error, isA<ErrorM3u>());
    final mensaje = error.toString();
    expect(mensaje, isNot(contains('usuario-ficticio')));
    expect(mensaje, isNot(contains('clave-ficticia')));
    expect(mensaje, isNot(contains('servidor.ejemplo.invalid')));
    expect(mensaje, isNot(contains('lista-secreta.m3u')));
    expect(mensaje, isNot(contains('secreto-ficticio')));
  });

  test('rechaza una URL HTTP sin host sin exponer credenciales', () async {
    final url = Uri(
      scheme: 'http',
      userInfo: 'usuario-ficticio:clave-ficticia',
      path: '/lista-secreta.m3u',
    );

    Object? error;
    try {
      await descargarM3u(url, tiempoEspera: const Duration(seconds: 1));
    } catch (capturado) {
      error = capturado;
    }

    expect(error, isA<ErrorM3u>());
    final mensaje = error.toString();
    expect(mensaje, isNot(contains('usuario-ficticio')));
    expect(mensaje, isNot(contains('clave-ficticia')));
    expect(mensaje, isNot(contains('lista-secreta.m3u')));
  });
}
