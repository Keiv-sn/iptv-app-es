import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/descargador_epg.dart';

void main() {
  test('rechaza URLs que no sean HTTP o HTTPS con host', () async {
    for (final url in <Uri>[
      Uri.parse('ftp://servidor.ejemplo.invalid/guia.xml'),
      Uri.parse('file:///C:/guia.xml'),
      Uri.parse('https:///guia.xml'),
    ]) {
      try {
        await descargarEpgUrl<void>(url, procesar: (_) async {});
        fail('Debio lanzar ErrorEpg para $url');
      } on ErrorEpg catch (error) {
        expect(error.mensaje, isNotEmpty);
        expect(error.mensaje, isNot(contains('servidor.ejemplo.invalid')));
        expect(error.mensaje, isNot(contains('guia.xml')));
        expect(error.toString(), isNot(contains('servidor.ejemplo.invalid')));
      }
    }
  });

  test('descarga por URL y entrega el flujo por partes', () async {
    final contenido = utf8.encode('<tv><channel id="c1"/></tv>');
    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => servidor.close(force: true));
    servidor.listen((solicitud) async {
      solicitud.response.add(contenido.sublist(0, 5));
      await solicitud.response.flush();
      solicitud.response.add(contenido.sublist(5));
      await solicitud.response.close();
    });
    final url = Uri(
      scheme: 'http',
      host: servidor.address.address,
      port: servidor.port,
      path: '/guia.xml',
    );

    final partes = await descargarEpgUrl<List<int>>(
      url,
      procesar: (flujo) async {
        final acumuladas = <int>[];
        await for (final parte in flujo) {
          acumuladas.addAll(parte);
        }
        return acumuladas;
      },
      tiempoEspera: const Duration(seconds: 2),
    );

    expect(partes, contenido);
  });

  test(
    'HTTP no 200 falla sin exponer URL, credenciales, ruta ni cuerpo',
    () async {
      const cuerpoSecreto = 'cuerpo-secreto-ficticio';
      final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => servidor.close(force: true));
      servidor.listen((solicitud) async {
        solicitud.response.statusCode = HttpStatus.internalServerError;
        solicitud.response.write(cuerpoSecreto);
        await solicitud.response.close();
      });
      final url = Uri(
        scheme: 'http',
        userInfo: 'usuario-ficticio:clave-ficticia',
        host: servidor.address.address,
        port: servidor.port,
        path: '/ruta-ficticia/guia.xml.gz',
        queryParameters: {'token': 'token-ficticio'},
      );

      try {
        await descargarEpgUrl<void>(
          url,
          procesar: (flujo) async {
            await flujo.drain<void>();
          },
          tiempoEspera: const Duration(seconds: 2),
        );
        fail('Debio lanzar ErrorEpg');
      } on ErrorEpg catch (error) {
        final texto = error.toString();
        expect(error.mensaje, contains('HTTP 500'));
        for (final sensible in <String>[
          'usuario-ficticio',
          'clave-ficticia',
          'token-ficticio',
          'ruta-ficticia',
          'guia.xml.gz',
          '${servidor.port}',
          servidor.address.address,
          cuerpoSecreto,
        ]) {
          expect(texto, isNot(contains(sensible)), reason: sensible);
        }
      }
    },
  );

  test('no sigue redirecciones aunque el servidor las anuncie', () async {
    var redirigido = false;
    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => servidor.close(force: true));
    servidor.listen((solicitud) async {
      if (solicitud.uri.path == '/destino-ficticio') {
        redirigido = true;
        solicitud.response.write('<tv/>');
      } else {
        solicitud.response.statusCode = HttpStatus.found;
        solicitud.response.headers.set(
          HttpHeaders.locationHeader,
          '/destino-ficticio?token=token-ficticio',
        );
      }
      await solicitud.response.close();
    });
    final url = Uri(
      scheme: 'http',
      host: servidor.address.address,
      port: servidor.port,
      path: '/redir-ficticio',
      queryParameters: {'token': 'token-ficticio'},
    );

    try {
      await descargarEpgUrl<void>(
        url,
        procesar: (flujo) async {
          await flujo.drain<void>();
        },
        tiempoEspera: const Duration(seconds: 2),
      );
      fail('Debio lanzar ErrorEpg');
    } on ErrorEpg catch (error) {
      final texto = error.toString();
      expect(error.mensaje, contains('HTTP 302'));
      expect(redirigido, isFalse);
      expect(texto, isNot(contains('destino-ficticio')));
      expect(texto, isNot(contains('token-ficticio')));
      expect(texto, isNot(contains('${servidor.port}')));
      expect(texto, isNot(contains(servidor.address.address)));
    }
  });

  test('aplica tiempo de espera y no expone la URL', () async {
    final liberar = Completer<void>();
    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async {
      if (!liberar.isCompleted) {
        liberar.complete();
      }
      await servidor.close(force: true);
    });
    servidor.listen((solicitud) async {
      try {
        solicitud.response.write('<?xml version="1.0"?><tv>');
        await solicitud.response.flush();
        await liberar.future;
        await solicitud.response.close();
      } on Object {
        // El cliente cierra la conexion al vencer el tiempo de espera.
      }
    });
    final url = Uri(
      scheme: 'http',
      host: servidor.address.address,
      port: servidor.port,
      path: '/lenta-ficticia',
      queryParameters: {'token': 'token-lento-ficticio'},
    );

    try {
      await descargarEpgUrl<void>(
        url,
        procesar: (flujo) async {
          await flujo.drain<void>();
        },
        tiempoEspera: const Duration(milliseconds: 150),
      );
      fail('Debio lanzar ErrorEpg');
    } on ErrorEpg catch (error) {
      final texto = error.toString();
      expect(error.mensaje, contains('tiempo de espera'));
      expect(texto, isNot(contains('lenta-ficticia')));
      expect(texto, isNot(contains('token-lento-ficticio')));
      expect(texto, isNot(contains('${servidor.port}')));
      expect(texto, isNot(contains(servidor.address.address)));
    }
  });
}
