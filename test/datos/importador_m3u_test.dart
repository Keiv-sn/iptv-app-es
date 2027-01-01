import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/base_datos.dart';
import 'package:iptv_app/datos/importador_m3u.dart';
import 'package:iptv_app/datos/lector_m3u.dart';
import 'package:iptv_app/datos/repositorios_sqlite.dart';
import 'package:iptv_app/dominio/modelos.dart';
import 'package:sqflite/sqflite.dart' show Database;

void main() {
  late Database db;
  late RepositorioFuentesSqlite fuentes;
  late RepositorioCanalesSqlite canales;
  late ImportadorM3u importador;

  setUp(() async {
    db = await abrirBaseDatosEnMemoria();
    fuentes = RepositorioFuentesSqlite(db);
    canales = RepositorioCanalesSqlite(db);
    importador = ImportadorM3u(canales);
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> crearFuente({
    String nombre = 'Lista M3U',
    TipoFuente tipo = TipoFuente.m3uArchivo,
    String? url,
  }) {
    return fuentes.guardarFuente(
      Fuente(nombre: nombre, tipo: tipo, url: url),
    );
  }

  String listaMasiva(int cantidad) {
    final buffer = StringBuffer(
      '#EXTM3U x-tvg-url="https://epg.ejemplo.invalid/guia.xml.gz"\n',
    );
    for (var i = 1; i <= cantidad; i++) {
      buffer
        ..write(
          '#EXTINF:-1 tvg-id="Canal$i.cl" '
          'group-title="Grupo ${i % 20}",Canal $i\n',
        )
        ..write('https://stream.ejemplo.invalid/live/$i.m3u8\n');
    }
    return buffer.toString();
  }

  test('importa texto, guarda grupos y canales y devuelve x-tvg-url', () async {
    final fuenteId = await crearFuente();
    const contenido =
        '#EXTM3U x-tvg-url="https://epg.ejemplo.invalid/guia.xml.gz"\n'
        '#EXTINF:-1 tvg-id="CanalUno.cl@SD" '
        'tvg-logo="https://logos.ejemplo.invalid/uno.png" '
        'group-title="General",Canal Uno (1080p)\n'
        '#EXTVLCOPT:http-referrer=https://sitio.ejemplo.invalid/\n'
        '#EXTVLCOPT:http-user-agent=AgenteFicticio/1.0\n'
        'https://stream.ejemplo.invalid/live/uno\n'
        '#EXTINF:-1 group-title="; Kids ; Animation" '
        'http-referrer="https://referrer.ejemplo.invalid/attr" '
        'http-user-agent="AgenteAttr/2.0",Canal Dos\n'
        'https://stream.ejemplo.invalid/live/dos\n'
        '#EXTINF:-1,Entrada sin url\n'
        '#EXTINF:-1,Canal Tres\n'
        'https://stream.ejemplo.invalid/live/tres\n'
        '#EXTINF:-1 group-title="",Canal Cuatro\n'
        '#EXTGRP:Deportes\n'
        'http://usuario-ficticio:clave-ficticia@'
        'stream.ejemplo.invalid:8080/live/cuatro.php?token=abc%20def\n';

    final resultado = await importador.importarDesdeTexto(
      fuenteId,
      contenido,
    );

    expect(resultado.fuenteId, fuenteId);
    expect(resultado.xTvgUrl, 'https://epg.ejemplo.invalid/guia.xml.gz');
    expect(resultado.gruposGuardados, 4);
    expect(resultado.canalesGuardados, 4);
    expect(await canales.contarCanales(fuenteId), 4);

    final grupos = await canales.listarGrupos(fuenteId);
    expect(
      grupos.map((grupo) => grupo.nombre).toSet(),
      {'General', 'Kids', 'Sin grupo', 'Deportes'},
    );
    final nombrePorGrupoId = {
      for (final grupo in grupos) grupo.id!: grupo.nombre,
    };
    final guardados = await canales.listarCanales(fuenteId);
    expect(guardados, hasLength(4));

    final primero = guardados[0];
    expect(primero.nombre, 'Canal Uno (1080p)');
    expect(primero.url, 'https://stream.ejemplo.invalid/live/uno');
    expect(nombrePorGrupoId[primero.grupoId], 'General');
    expect(primero.tvgId, 'CanalUno.cl@SD');
    expect(primero.logo, 'https://logos.ejemplo.invalid/uno.png');
    expect(primero.httpReferrer, 'https://sitio.ejemplo.invalid/');
    expect(primero.httpUserAgent, 'AgenteFicticio/1.0');
    expect(primero.idOrigen, '1');

    final segundo = guardados[1];
    expect(segundo.nombre, 'Canal Dos');
    expect(nombrePorGrupoId[segundo.grupoId], 'Kids');
    expect(segundo.httpReferrer, 'https://referrer.ejemplo.invalid/attr');
    expect(segundo.httpUserAgent, 'AgenteAttr/2.0');
    expect(segundo.idOrigen, '2');

    final tercero = guardados[2];
    expect(tercero.nombre, 'Canal Tres');
    expect(nombrePorGrupoId[tercero.grupoId], 'Sin grupo');
    expect(tercero.httpReferrer, isNull);
    expect(tercero.httpUserAgent, isNull);
    expect(tercero.idOrigen, '4');

    final cuarto = guardados[3];
    expect(cuarto.nombre, 'Canal Cuatro');
    expect(nombrePorGrupoId[cuarto.grupoId], 'Deportes');
    expect(
      cuarto.url,
      'http://usuario-ficticio:clave-ficticia@'
      'stream.ejemplo.invalid:8080/live/cuatro.php?token=abc%20def',
    );
    expect(cuarto.idOrigen, '5');
  });

  test('conserva duplicados al importar', () async {
    final fuenteId = await crearFuente();
    const contenido =
        '#EXTM3U\n'
        '#EXTINF:-1 tvg-id="Duplicado.cl" group-title="General",'
        'Canal repetido\n'
        'https://stream.ejemplo.invalid/live/repetido\n'
        '#EXTINF:-1 tvg-id="Duplicado.cl" group-title="General",'
        'Canal repetido\n'
        'https://stream.ejemplo.invalid/live/repetido\n';

    final resultado = await importador.importarDesdeTexto(
      fuenteId,
      contenido,
    );

    expect(resultado.gruposGuardados, 1);
    expect(resultado.canalesGuardados, 2);
    final guardados = await canales.listarCanales(fuenteId);
    expect(guardados, hasLength(2));
    expect(guardados.map((canal) => canal.idOrigen), ['1', '2']);
    expect(
      guardados.map((canal) => canal.url),
      everyElement('https://stream.ejemplo.invalid/live/repetido'),
    );
  });

  test('importa una lista vacia sin crear grupos ni canales', () async {
    final fuenteId = await crearFuente();

    final resultado = await importador.importarDesdeTexto(
      fuenteId,
      '#EXTM3U x-tvg-url="https://epg.ejemplo.invalid/vacia.xml.gz"\n',
    );

    expect(resultado.xTvgUrl, 'https://epg.ejemplo.invalid/vacia.xml.gz');
    expect(resultado.gruposGuardados, 0);
    expect(resultado.canalesGuardados, 0);
    expect(await canales.contarCanales(fuenteId), 0);
    expect(await canales.listarGrupos(fuenteId), isEmpty);
  });

  test('importa desde un archivo local con BOM y bytes invalidos', () async {
    final temporal = await Directory.systemTemp.createTemp('iptv_m3u_imp_');
    addTearDown(() async {
      if (await temporal.exists()) {
        await temporal.delete(recursive: true);
      }
    });
    final archivo = File(
      '${temporal.path}${Platform.pathSeparator}lista.m3u',
    );
    await archivo.writeAsBytes([
      0xEF,
      0xBB,
      0xBF,
      ...utf8.encode(
        '#EXTM3U x-tvg-url="https://epg.ejemplo.invalid/archivo.xml.gz"\r\n'
        '#EXTINF:-1 group-title="General",Canal ',
      ),
      0xFF,
      ...utf8.encode('\r\nhttps://stream.ejemplo.invalid/live/archivo\r\n'),
    ]);
    final fuenteId = await crearFuente(
      nombre: 'Lista archivo',
      url: 'archivo-ficticio.m3u',
    );

    final resultado = await importador.importarDesdeArchivo(
      fuenteId,
      archivo.path,
    );

    expect(resultado.xTvgUrl, 'https://epg.ejemplo.invalid/archivo.xml.gz');
    expect(resultado.gruposGuardados, 1);
    expect(resultado.canalesGuardados, 1);
    final guardado = (await canales.listarCanales(fuenteId)).single;
    expect(guardado.nombre, 'Canal \uFFFD');
    expect(guardado.url, 'https://stream.ejemplo.invalid/live/archivo');
  });

  test('importa desde una URL en un servidor HTTP local', () async {
    const contenido =
        '#EXTM3U x-tvg-url="https://epg.ejemplo.invalid/http.xml.gz"\n'
        '#EXTINF:-1 tvg-id="CanalHttp.cl" group-title="General",'
        'Canal HTTP\n'
        'https://stream.ejemplo.invalid/live/http\n';
    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => servidor.close(force: true));
    servidor.listen((solicitud) async {
      solicitud.response.headers.contentType = ContentType(
        'audio',
        'x-mpegurl',
        charset: 'utf-8',
      );
      solicitud.response.write(contenido);
      await solicitud.response.close();
    });
    final url = Uri(
      scheme: 'http',
      host: servidor.address.address,
      port: servidor.port,
      path: '/lista.m3u',
    );
    final fuenteId = await crearFuente(
      nombre: 'Lista URL',
      tipo: TipoFuente.m3uUrl,
      url: url.toString(),
    );

    final resultado = await importador.importarDesdeUrl(
      fuenteId,
      url,
      tiempoEspera: const Duration(seconds: 2),
    );

    expect(resultado.xTvgUrl, 'https://epg.ejemplo.invalid/http.xml.gz');
    expect(resultado.gruposGuardados, 1);
    expect(resultado.canalesGuardados, 1);
    final guardado = (await canales.listarCanales(fuenteId)).single;
    expect(guardado.nombre, 'Canal HTTP');
    expect(guardado.url, 'https://stream.ejemplo.invalid/live/http');
  });

  test('parsea 10.000 canales en otro isolate sin bloquear el principal', () async {
    final contenido = listaMasiva(10000);
    var latidos = 0;
    final temporizador = Timer.periodic(const Duration(milliseconds: 1), (_) {
      latidos++;
    });
    final cronometro = Stopwatch()..start();

    final lista = await parsearM3uEnAislado(contenido);

    cronometro.stop();
    temporizador.cancel();
    debugPrint(
      'Parseo aislado de 10.000 canales: '
      '${cronometro.elapsedMilliseconds} ms, $latidos latidos',
    );
    expect(lista.canales, hasLength(10000));
    expect(lista.xTvgUrl, 'https://epg.ejemplo.invalid/guia.xml.gz');
    expect(latidos, greaterThan(0));
  });

  test('importa 10.000 canales con conteos correctos y sin bloquear el hilo principal', () async {
    final fuenteId = await crearFuente(nombre: 'Lista masiva');
    final contenido = listaMasiva(10000);
    var latidos = 0;
    final temporizador = Timer.periodic(const Duration(milliseconds: 1), (_) {
      latidos++;
    });
    final cronometro = Stopwatch()..start();

    final resultado = await importador.importarDesdeTexto(
      fuenteId,
      contenido,
    );

    cronometro.stop();
    temporizador.cancel();
    debugPrint(
      'Importacion de 10.000 canales: '
      '${cronometro.elapsedMilliseconds} ms, $latidos latidos',
    );
    expect(resultado.xTvgUrl, 'https://epg.ejemplo.invalid/guia.xml.gz');
    expect(resultado.gruposGuardados, 20);
    expect(resultado.canalesGuardados, 10000);
    expect(await canales.contarCanales(fuenteId), 10000);
    expect(await canales.listarGrupos(fuenteId), hasLength(20));
    expect(latidos, greaterThan(0));

    final muestra = await canales.buscarCanales(
      'canal 10000',
      fuenteId: fuenteId,
      limite: 1,
    );
    expect(muestra.single.url, 'https://stream.ejemplo.invalid/live/10000.m3u8');
    expect(muestra.single.idOrigen, '10000');
  });
}
