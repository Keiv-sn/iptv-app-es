import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/base_datos.dart';
import 'package:iptv_app/datos/descargador_epg.dart';
import 'package:iptv_app/datos/guia_epg.dart';
import 'package:iptv_app/datos/importador_epg.dart';
import 'package:iptv_app/datos/repositorios_sqlite.dart';
import 'package:iptv_app/dominio/modelos.dart';
import 'package:iptv_app/dominio/repositorios.dart';
import 'package:sqflite/sqflite.dart' show Database;

class _RepositorioEpgGrabador implements RepositorioEpg {
  _RepositorioEpgGrabador(this.base);

  final RepositorioEpg base;
  final List<String> operaciones = [];
  final List<int> lotesCanales = [];
  final List<int> lotesProgramas = [];

  @override
  Future<void> guardarCanalesEpg(List<CanalEpg> canales) async {
    operaciones.add('canales:${canales.length}');
    lotesCanales.add(canales.length);
    await base.guardarCanalesEpg(canales);
  }

  @override
  Future<void> guardarProgramas(List<Programa> programas) async {
    operaciones.add('programas:${programas.length}');
    lotesProgramas.add(programas.length);
    await base.guardarProgramas(programas);
  }

  @override
  Future<List<Programa>> listarProgramas(
    String canalEpgId, {
    required DateTime desde,
    required DateTime hasta,
  }) {
    return base.listarProgramas(canalEpgId, desde: desde, hasta: hasta);
  }

  @override
  Future<Programa?> obtenerProgramaActual(
    String canalEpgId, {
    required DateTime ahora,
  }) {
    return base.obtenerProgramaActual(canalEpgId, ahora: ahora);
  }

  @override
  Future<Programa?> obtenerProgramaSiguiente(
    String canalEpgId, {
    required DateTime ahora,
  }) {
    return base.obtenerProgramaSiguiente(canalEpgId, ahora: ahora);
  }

  @override
  Future<void> eliminarGuiaEpg() async {
    operaciones.add('eliminar');
    await base.eliminarGuiaEpg();
  }

  @override
  Future<int> contarProgramas() {
    return base.contarProgramas();
  }
}

const String _xmlGuia = '''<?xml version="1.0" encoding="UTF-8"?>
<tv>
  <channel id="CanalUno.cl@SD">
    <display-name>Canal Uno</display-name>
    <icon src="https://logos.ejemplo.invalid/uno.png"/>
  </channel>
  <channel id="CanalSinProgramas.cl"><display-name>Canal sin programas</display-name></channel>
  <programme start="20261230120000 +0000" stop="20261230130000 +0000" channel="CanalUno.cl@SD">
    <title>Programa Uno</title>
    <desc>Descripcion ficticia</desc>
  </programme>
  <programme start="20261230130000 -0300" stop="20261230140000 -0300" channel="CanalUno.cl@SD">
    <title>Programa Dos</title>
  </programme>
  <programme start="20261230150000 +0000" stop="20261230160000 +0000" channel="CanalHuerfano.cl">
    <title>Huerfano</title>
  </programme>
</tv>''';

void main() {
  late Directory temporal;
  late Database db;
  late RepositorioEpgSqlite repositorio;
  late ImportadorEpg importador;

  setUp(() async {
    temporal = await Directory.systemTemp.createTemp('iptv_epg_imp_');
    db = await abrirBaseDatosEnMemoria();
    repositorio = RepositorioEpgSqlite(db);
    importador = ImportadorEpg(repositorio);
  });

  tearDown(() async {
    await db.close();
    if (await temporal.exists()) {
      await temporal.delete(recursive: true);
    }
  });

  Future<File> archivoXml(
    String nombre,
    String contenido, {
    bool comprimir = false,
  }) async {
    final archivo = File('${temporal.path}${Platform.pathSeparator}$nombre');
    if (comprimir) {
      await archivo.writeAsBytes(gzip.encode(utf8.encode(contenido)));
    } else {
      await archivo.writeAsString(contenido);
    }
    return archivo;
  }

  Future<void> guardarGuiaVieja() async {
    await repositorio.guardarCanalesEpg([
      const CanalEpg(id: 'canal-viejo', nombre: 'Canal viejo'),
    ]);
    final base = DateTime.utc(2026, 1, 1, 10);
    await repositorio.guardarProgramas([
      Programa(
        canalEpgId: 'canal-viejo',
        titulo: 'Programa viejo',
        inicio: base,
        fin: base.add(const Duration(hours: 1)),
      ),
    ]);
  }

  test(
    'importa archivo plano, mapea por tvg-id y consulta actual/siguiente',
    () async {
      final archivo = await archivoXml('guia.xml', _xmlGuia);

      final resultado = await importador.importarDesdeArchivo(archivo.path);

      expect(resultado.canalesGuardados, 3);
      expect(resultado.programasGuardados, 3);
      expect(resultado.guiaTruncada, isFalse);
      expect(await repositorio.contarProgramas(), 3);
      final filasCanales = await db.query('canales_epg', orderBy: 'id ASC');
      expect(filasCanales.map((fila) => fila['id']).toSet(), {
        'CanalHuerfano.cl',
        'CanalSinProgramas.cl',
        'CanalUno.cl@SD',
      });

      final consultor = ConsultorEpg(repositorio);
      final enCanalUno = await consultor.obtenerProgramacion(
        'CanalUno.cl@SD',
        ahora: DateTime.utc(2026, 12, 30, 12, 30),
      );
      expect(enCanalUno.actual?.titulo, 'Programa Uno');
      expect(enCanalUno.actual?.descripcion, 'Descripcion ficticia');
      expect(enCanalUno.siguiente?.titulo, 'Programa Dos');
      expect(enCanalUno.siguiente?.inicio, DateTime.utc(2026, 12, 30, 16));

      final huerfano = await consultor.obtenerProgramacion(
        'CanalHuerfano.cl',
        ahora: DateTime.utc(2026, 12, 30, 15, 30),
      );
      expect(huerfano.actual?.titulo, 'Huerfano');
      final sinProgramas = await consultor.obtenerProgramacion(
        'CanalSinProgramas.cl',
        ahora: DateTime.utc(2026, 12, 30, 12, 30),
      );
      expect(sinProgramas.actual, isNull);
      expect(sinProgramas.siguiente, isNull);
      final noExacto = await consultor.obtenerProgramacion(
        'canaluno.cl@sd',
        ahora: DateTime.utc(2026, 12, 30, 12, 30),
      );
      expect(noExacto.actual, isNull);
    },
  );

  test('reemplaza la guia anterior y una guia vacia deja todo vacio', () async {
    await guardarGuiaVieja();
    final archivo = await archivoXml('nueva.xml', _xmlGuia);

    final resultado = await importador.importarDesdeArchivo(archivo.path);

    expect(resultado.programasGuardados, 3);
    expect(await repositorio.contarProgramas(), 3);
    final consultor = ConsultorEpg(repositorio);
    final vieja = await consultor.obtenerProgramacion(
      'canal-viejo',
      ahora: DateTime.utc(2026, 1, 1, 10, 30),
    );
    expect(vieja.actual, isNull);
    expect(vieja.siguiente, isNull);

    final vacia = await archivoXml('vacia.xml', '<tv></tv>');
    final resultadoVacio = await importador.importarDesdeArchivo(vacia.path);

    expect(resultadoVacio.canalesGuardados, 0);
    expect(resultadoVacio.programasGuardados, 0);
    expect(resultadoVacio.guiaTruncada, isFalse);
    expect(await repositorio.contarProgramas(), 0);
    expect(await db.query('canales_epg'), isEmpty);
  });

  test(
    'guarda por lotes acotados y limpia la guia anterior antes del primer lote',
    () async {
      await guardarGuiaVieja();
      final grabador = _RepositorioEpgGrabador(repositorio);
      final importadorLotes = ImportadorEpg(grabador, tamanoLote: 3);
      final buffer = StringBuffer('<tv>');
      for (var c = 0; c < 3; c++) {
        buffer.write(
          '<channel id="c$c"><display-name>Canal $c</display-name></channel>',
        );
      }
      for (var p = 0; p < 7; p++) {
        final inicio = DateTime.utc(2026, 12, 30).add(Duration(hours: p));
        final textoInicio =
            '${inicio.year.toString().padLeft(4, '0')}'
            '${inicio.month.toString().padLeft(2, '0')}'
            '${inicio.day.toString().padLeft(2, '0')}'
            '${inicio.hour.toString().padLeft(2, '0')}0000 +0000';
        final fin = inicio.add(const Duration(minutes: 30));
        final textoFin =
            '${fin.year.toString().padLeft(4, '0')}'
            '${fin.month.toString().padLeft(2, '0')}'
            '${fin.day.toString().padLeft(2, '0')}'
            '${fin.hour.toString().padLeft(2, '0')}'
            '${fin.minute.toString().padLeft(2, '0')}00 +0000';
        buffer.write(
          '<programme start="$textoInicio" stop="$textoFin" channel="c0">'
          '<title>Programa $p</title></programme>',
        );
      }
      buffer.write('</tv>');
      final archivo = await archivoXml('lotes.xml', buffer.toString());

      final resultado = await importadorLotes.importarDesdeArchivo(
        archivo.path,
      );

      expect(resultado.canalesGuardados, 3);
      expect(resultado.programasGuardados, 7);
      expect(resultado.guiaTruncada, isFalse);
      expect(grabador.operaciones.first, 'eliminar');
      expect(
        grabador.operaciones.where((op) => op == 'eliminar'),
        hasLength(1),
      );
      expect(grabador.lotesCanales, everyElement(lessThanOrEqualTo(3)));
      expect(grabador.lotesProgramas, everyElement(lessThanOrEqualTo(3)));
      expect(grabador.lotesCanales.fold<int>(0, (a, b) => a + b), 3);
      expect(grabador.lotesProgramas.fold<int>(0, (a, b) => a + b), 7);
      expect(grabador.lotesProgramas.length, greaterThan(1));
      expect(await repositorio.contarProgramas(), 7);
      expect(await db.query('canales_epg'), hasLength(3));
    },
  );

  test('tolera XML mal formado al final e informa guia truncada', () async {
    await guardarGuiaVieja();
    const xmlRoto = '''<tv>
<channel id="c1"><display-name>Canal</display-name></channel>
<programme start="20261230120000 +0000" stop="20261230130000 +0000" channel="c1"><title>Uno</title></programme>
<programme start="20261230130000 +0000" stop="20261230140000 +0000" channel="c1"><title>Cortado</title>
''';
    final archivo = await archivoXml('roto.xml', xmlRoto);

    final resultado = await importador.importarDesdeArchivo(archivo.path);

    expect(resultado.guiaTruncada, isTrue);
    expect(resultado.canalesGuardados, 1);
    expect(resultado.programasGuardados, 1);
    expect(await repositorio.contarProgramas(), 1);
    final consultor = ConsultorEpg(repositorio);
    expect(
      (await consultor.obtenerProgramacion(
        'c1',
        ahora: DateTime.utc(2026, 12, 30, 12, 30),
      )).actual?.titulo,
      'Uno',
    );
    expect(
      (await consultor.obtenerProgramacion(
        'canal-viejo',
        ahora: DateTime.utc(2026, 1, 1, 10, 30),
      )).actual,
      isNull,
    );
  });

  test(
    'una guia truncada sin elementos completos conserva la anterior',
    () async {
      await guardarGuiaVieja();
      const xmlCortado = '''<tv>
<programme start="20261230120000 +0000" stop="20261230130000 +0000" channel="c1"><title>Cortado</title>
''';
      final archivo = await archivoXml('cortado.xml', xmlCortado);

      final resultado = await importador.importarDesdeArchivo(archivo.path);

      expect(resultado.canalesGuardados, 0);
      expect(resultado.programasGuardados, 0);
      expect(resultado.guiaTruncada, isTrue);
      expect(await repositorio.contarProgramas(), 1);
      expect(
        (await repositorio.obtenerProgramaActual(
          'canal-viejo',
          ahora: DateTime.utc(2026, 1, 1, 10, 30),
        ))?.titulo,
        'Programa viejo',
      );
      expect(await db.query('canales_epg'), hasLength(1));
    },
  );

  test('importa gzip desde una URL local', () async {
    final comprimido = gzip.encode(utf8.encode(_xmlGuia));
    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => servidor.close(force: true));
    servidor.listen((solicitud) async {
      solicitud.response.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/gzip',
      );
      solicitud.response.add(comprimido);
      await solicitud.response.close();
    });
    final url = Uri(
      scheme: 'http',
      host: servidor.address.address,
      port: servidor.port,
      path: '/guia-ficticia.xml.gz',
    );

    final resultado = await importador.importarDesdeUrl(
      url,
      tiempoEspera: const Duration(seconds: 2),
    );

    expect(resultado.canalesGuardados, 3);
    expect(resultado.programasGuardados, 3);
    expect(resultado.guiaTruncada, isFalse);
    expect(await repositorio.contarProgramas(), 3);
  });

  test(
    'HTTP no 200 falla sin filtrar datos y conserva la guia anterior',
    () async {
      await guardarGuiaVieja();
      const cuerpoSecreto = 'cuerpo-secreto-ficticio';
      final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => servidor.close(force: true));
      servidor.listen((solicitud) async {
        solicitud.response.statusCode = HttpStatus.badGateway;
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
        await importador.importarDesdeUrl(
          url,
          tiempoEspera: const Duration(seconds: 2),
        );
        fail('Debio lanzar ErrorEpg');
      } on ErrorEpg catch (error) {
        final texto = error.toString();
        expect(error.mensaje, contains('HTTP 502'));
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
      expect(await repositorio.contarProgramas(), 1);
      expect(
        await repositorio.obtenerProgramaActual(
          'canal-viejo',
          ahora: DateTime.utc(2026, 1, 1, 10, 30),
        ),
        isNotNull,
      );
    },
  );

  test('no sigue redirecciones al importar desde URL', () async {
    var redirigido = false;
    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => servidor.close(force: true));
    servidor.listen((solicitud) async {
      if (solicitud.uri.path == '/destino-ficticio') {
        redirigido = true;
        solicitud.response.write(_xmlGuia);
      } else {
        solicitud.response.statusCode = HttpStatus.movedPermanently;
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
      await importador.importarDesdeUrl(
        url,
        tiempoEspera: const Duration(seconds: 2),
      );
      fail('Debio lanzar ErrorEpg');
    } on ErrorEpg catch (error) {
      final texto = error.toString();
      expect(error.mensaje, contains('HTTP 301'));
      expect(redirigido, isFalse);
      expect(texto, isNot(contains('redir-ficticio')));
      expect(texto, isNot(contains('destino-ficticio')));
      expect(texto, isNot(contains('token-ficticio')));
      expect(texto, isNot(contains('${servidor.port}')));
      expect(texto, isNot(contains(servidor.address.address)));
    }
  });

  test(
    'aplica tiempo de espera al importar desde URL sin filtrar la URL',
    () async {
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
          // El cliente corta la conexion al vencer el tiempo de espera.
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
        await importador.importarDesdeUrl(
          url,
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
    },
  );

  test(
    'archivo inexistente falla con mensaje estatico sin exponer la ruta',
    () async {
      final faltante =
          '${temporal.path}${Platform.pathSeparator}privado-ficticio.xml';

      try {
        await importador.importarDesdeArchivo(faltante);
        fail('Debio lanzar ErrorEpg');
      } on ErrorEpg catch (error) {
        expect(error.mensaje, isNotEmpty);
        expect(error.mensaje, isNot(contains('privado-ficticio')));
        expect(error.mensaje, isNot(contains(temporal.path)));
        expect(error.toString(), isNot(contains('privado-ficticio')));
      }
    },
  );

  test('importa en segundo plano sin bloquear el hilo principal', () async {
    final archivo = File('${temporal.path}${Platform.pathSeparator}masiva.xml');
    final sumidero = archivo.openWrite();
    sumidero.write(
      '<tv><channel id="c0"><display-name>Canal masivo</display-name></channel>',
    );
    final base = DateTime.utc(2026, 12, 30);
    for (var i = 0; i < 3000; i++) {
      final inicio = base.add(Duration(minutes: i * 30));
      final fin = inicio.add(const Duration(minutes: 30));
      String fecha(DateTime valor) =>
          '${valor.year.toString().padLeft(4, '0')}'
          '${valor.month.toString().padLeft(2, '0')}'
          '${valor.day.toString().padLeft(2, '0')}'
          '${valor.hour.toString().padLeft(2, '0')}'
          '${valor.minute.toString().padLeft(2, '0')}'
          '${valor.second.toString().padLeft(2, '0')} +0000';
      sumidero.write(
        '<programme start="${fecha(inicio)}" stop="${fecha(fin)}" '
        'channel="c0"><title>Programa $i</title></programme>',
      );
    }
    sumidero.write('</tv>');
    await sumidero.close();

    var latidos = 0;
    final temporizador = Timer.periodic(const Duration(milliseconds: 1), (_) {
      latidos++;
    });
    final cronometro = Stopwatch()..start();
    final resultado = await importador.importarDesdeArchivo(archivo.path);
    cronometro.stop();
    temporizador.cancel();
    debugPrint(
      'Importacion EPG de 3.000 programas: '
      '${cronometro.elapsedMilliseconds} ms, $latidos latidos',
    );

    expect(resultado.canalesGuardados, 1);
    expect(resultado.programasGuardados, 3000);
    expect(resultado.guiaTruncada, isFalse);
    expect(await repositorio.contarProgramas(), 3000);
    expect(latidos, greaterThan(0));
  }, timeout: const Timeout(Duration(seconds: 60)));
}
