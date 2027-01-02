import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/descargador_epg.dart';
import 'package:iptv_app/datos/lector_epg.dart';
import 'package:iptv_app/dominio/modelos.dart';

const String _xmlCompleto = '''<?xml version="1.0" encoding="UTF-8"?>
<tv>
  <channel id="CanalUno.cl@SD" extra="ignorado">
    <display-name>   </display-name>
    <display-name>Canal &apos;Uno&apos; &amp; Dos</display-name>
    <display-name>No se usa</display-name>
    <icon src="https://logos.ejemplo.invalid/uno.png?a=1&amp;b=2"/>
    <icon src="https://logos.ejemplo.invalid/otro.png"/>
    <elemento-desconocido><display-name>Ignorado</display-name></elemento-desconocido>
  </channel>
  <channel id="CanalSinNombre.cl"/>
  <channel id="CanalSinProgramas.cl"><display-name>Canal sin programas</display-name></channel>
  <channel id=""><display-name>Sin id</display-name></channel>
  <elemento-raiz-desconocido attr="x"><title>No es programa</title></elemento-raiz-desconocido>
  <programme start="20261230120000 +0000" stop="20261230130000 +0000" channel="CanalUno.cl@SD" extra="x">
    <title>   </title>
    <title>Programa &amp; Ejemplo</title>
    <desc>   </desc>
    <desc>Descripción ficticia &lt;1&gt;</desc>
    <category>Ignorada</category>
    <elemento-desconocido>Texto ignorado</elemento-desconocido>
  </programme>
  <programme start="20261230130000 -0300" stop="20261230140000 -0300" channel="CanalUno.cl@SD">
    <title><![CDATA[Programa CDATA]]></title>
  </programme>
  <programme start="20261230150000 +0000" stop="20261230160000 +0000" channel="CanalSinProgramas.cl"/>
  <programme start="20261230160000 +0000" stop="20261230170000 +0000" channel="CanalNoDeclarado.cl">
    <title>Huerfano valido</title>
  </programme>
  <programme start="20261230180000 +0000" stop="20261230190000 +0000" channel="CanalUno.cl@SD">
    <title>Sin descripcion</title>
  </programme>
  <programme start="fecha-invalida" stop="20261230190000 +0000" channel="CanalUno.cl@SD"><title>Fecha invalida</title></programme>
  <programme start="20261230120000 +0000" stop="20261230110000 +0000" channel="CanalUno.cl@SD"><title>Fin anterior</title></programme>
  <programme start="20261230120000 +0000" stop="20261230130000 +0000" channel=""><title>Sin canal</title></programme>
  <programme start="20261230120000 +0000" channel="CanalUno.cl@SD"><title>Sin fin</title></programme>
</tv>''';

void main() {
  group('parsearFechaEpg', () {
    test(
      'convierte offsets positivos, negativos, con dos puntos y Z a UTC',
      () {
        expect(
          parsearFechaEpg('20261230120000 +0000'),
          DateTime.utc(2026, 12, 30, 12),
        );
        expect(
          parsearFechaEpg('20261230120000 +0200'),
          DateTime.utc(2026, 12, 30, 10),
        );
        expect(
          parsearFechaEpg('20261230120000 -0300'),
          DateTime.utc(2026, 12, 30, 15),
        );
        expect(
          parsearFechaEpg('20261230120000 +05:30'),
          DateTime.utc(2026, 12, 30, 6, 30),
        );
        expect(
          parsearFechaEpg('20261230120000 -04:00'),
          DateTime.utc(2026, 12, 30, 16),
        );
        expect(
          parsearFechaEpg('20261230120000 Z'),
          DateTime.utc(2026, 12, 30, 12),
        );
        expect(
          parsearFechaEpg('20261230120000+0200'),
          DateTime.utc(2026, 12, 30, 10),
        );
        expect(
          parsearFechaEpg(' 20261230120000 +0000 '),
          DateTime.utc(2026, 12, 30, 12),
        );
        expect(parsearFechaEpg('20261230120000 +0000')?.isUtc, isTrue);
      },
    );

    test(
      'interpreta fechas sin offset como hora local y las devuelve en UTC',
      () {
        final resultado = parsearFechaEpg('20261230120000');
        expect(resultado, DateTime(2026, 12, 30, 12).toUtc());
        expect(resultado?.isUtc, isTrue);
      },
    );

    test('rechaza fechas y offsets invalidos', () {
      for (final invalida in <String>[
        '',
        '   ',
        'no-es-fecha',
        '2026123012000 +0000',
        '20261301120000 +0000',
        '20260230120000 +0000',
        '20261230250000 +0000',
        '20261230126000 +0000',
        '20261230120060 +0000',
        '20261230120000 +2400',
        '20261230120000 +0060',
        '20261230120000 +02',
        '20261230120000 +0200 extra',
        '20261230120000 XYZ',
      ]) {
        expect(parsearFechaEpg(invalida), isNull, reason: invalida);
      }
    });
  });

  test(
    'parsea XML plano con tolerancias, entidades, canal minimo y batching',
    () async {
      final lotes = <LoteEpg>[];
      final lector = LectorEpg(tamanoLote: 3);
      final resultado = await lector.leerFlujo(
        Stream.value(utf8.encode(_xmlCompleto)),
        alLote: (lote) async {
          await Future<void>.delayed(Duration.zero);
          lotes.add(lote);
        },
      );

      expect(resultado.guiaTruncada, isFalse);
      expect(resultado.canalesLeidos, 4);
      expect(resultado.programasLeidos, 5);
      expect(lotes, isNotEmpty);
      expect(lotes.every((lote) => lote.total <= 3), isTrue);
      expect(lotes.map((lote) => lote.total).reduce((a, b) => a + b), 9);

      final canales = [for (final lote in lotes) ...lote.canales];
      final programas = [for (final lote in lotes) ...lote.programas];
      expect(canales, [
        const CanalEpg(
          id: 'CanalUno.cl@SD',
          nombre: "Canal 'Uno' & Dos",
          icono: 'https://logos.ejemplo.invalid/uno.png?a=1&b=2',
        ),
        const CanalEpg(id: 'CanalSinNombre.cl', nombre: 'CanalSinNombre.cl'),
        const CanalEpg(
          id: 'CanalSinProgramas.cl',
          nombre: 'Canal sin programas',
        ),
        const CanalEpg(
          id: 'CanalNoDeclarado.cl',
          nombre: 'CanalNoDeclarado.cl',
        ),
      ]);
      expect(programas, hasLength(5));
      expect(programas[0].canalEpgId, 'CanalUno.cl@SD');
      expect(programas[0].titulo, 'Programa & Ejemplo');
      expect(programas[0].descripcion, 'Descripción ficticia <1>');
      expect(programas[0].inicio, DateTime.utc(2026, 12, 30, 12));
      expect(programas[0].fin, DateTime.utc(2026, 12, 30, 13));
      expect(programas[0].inicio.isUtc, isTrue);

      expect(programas[1].canalEpgId, 'CanalUno.cl@SD');
      expect(programas[1].titulo, 'Programa CDATA');
      expect(programas[1].descripcion, isNull);
      expect(programas[1].inicio, DateTime.utc(2026, 12, 30, 16));
      expect(programas[1].fin, DateTime.utc(2026, 12, 30, 17));

      expect(programas[2].canalEpgId, 'CanalSinProgramas.cl');
      expect(programas[2].titulo, '');
      expect(programas[2].descripcion, isNull);
      expect(programas[2].inicio, DateTime.utc(2026, 12, 30, 15));
      expect(programas[2].fin, DateTime.utc(2026, 12, 30, 16));

      expect(programas[3].canalEpgId, 'CanalNoDeclarado.cl');
      expect(programas[3].titulo, 'Huerfano valido');
      expect(programas[4].canalEpgId, 'CanalUno.cl@SD');
      expect(programas[4].titulo, 'Sin descripcion');
      expect(programas[4].inicio, DateTime.utc(2026, 12, 30, 18));
    },
  );

  test(
    'lee XML plano troceado en bytes pequenos sin perder caracteres',
    () async {
      final bytes = utf8.encode(_xmlCompleto);
      final trozos = <List<int>>[
        for (var i = 0; i < bytes.length; i += 3)
          bytes.sublist(i, i + 3 > bytes.length ? bytes.length : i + 3),
      ];
      final programas = <Programa>[];
      final resultado = await LectorEpg().leerFlujo(
        Stream.fromIterable(trozos),
        alLote: (lote) => programas.addAll(lote.programas),
      );

      expect(resultado.guiaTruncada, isFalse);
      expect(resultado.programasLeidos, 5);
      expect(programas.first.titulo, 'Programa & Ejemplo');
      expect(programas.first.descripcion, 'Descripción ficticia <1>');
    },
  );

  test('detecta gzip por cabecera magica aunque no haya extension', () async {
    final comprimido = gzip.encode(utf8.encode(_xmlCompleto));
    final trozos = <List<int>>[
      for (var i = 0; i < comprimido.length; i += 7)
        comprimido.sublist(
          i,
          i + 7 > comprimido.length ? comprimido.length : i + 7,
        ),
    ];
    final canales = <CanalEpg>[];
    final programas = <Programa>[];
    final resultado = await LectorEpg().leerFlujo(
      Stream.fromIterable(trozos),
      nombreArchivo: 'guia.xml',
      alLote: (lote) {
        canales.addAll(lote.canales);
        programas.addAll(lote.programas);
      },
    );

    expect(resultado.canalesLeidos, 4);
    expect(resultado.programasLeidos, 5);
    expect(resultado.guiaTruncada, isFalse);
    expect(canales.first.nombre, "Canal 'Uno' & Dos");
    expect(programas.first.titulo, 'Programa & Ejemplo');
  });

  test('tolera XML mal formado al final sin perder lo ya leido', () async {
    const xmlRoto = '''<tv>
<channel id="c1"><display-name>Canal</display-name></channel>
<programme start="20261230120000 +0000" stop="20261230130000 +0000" channel="c1"><title>Uno</title></programme>
<programme start="20261230130000 +0000" stop="20261230140000 +0000" channel="c1"><title>Dos</title></programme>
<programme start="20261230140000 +0000" stop="20261230150000 +0000" channel="c1"><title>Cortado</title>
''';
    final lotes = <LoteEpg>[];
    final resultado = await LectorEpg(tamanoLote: 10)
        .leerFlujo(Stream.value(utf8.encode(xmlRoto)), alLote: lotes.add);

    expect(resultado.guiaTruncada, isTrue);
    expect(resultado.canalesLeidos, 1);
    expect(resultado.programasLeidos, 2);
    final programas = [for (final lote in lotes) ...lote.programas];
    expect(programas.map((programa) => programa.titulo), ['Uno', 'Dos']);
  });

  test(
    'rechaza un flujo vacio o con raiz ajena a tv sin entregar lotes',
    () async {
      for (final contenido in <String>[
        '',
        '<html><body>error ficticio</body></html>',
        '<html><channel id="c1"><display-name>No es XMLTV</display-name>'
            '</channel></html>',
      ]) {
        final lotes = <LoteEpg>[];
        try {
          await LectorEpg().leerFlujo(
            Stream.value(utf8.encode(contenido)),
            alLote: lotes.add,
          );
          fail('Debio lanzar ErrorEpg');
        } on ErrorEpg catch (error) {
          expect(error.mensaje, 'La guía EPG no tiene un formato válido.');
          expect(error.toString(), isNot(contains('No es XMLTV')));
          expect(error.toString(), isNot(contains('error ficticio')));
        }
        expect(lotes, isEmpty);
      }
    },
  );

  test(
    'ignora elementos anidados en desconocidos o fuera de la raiz tv',
    () async {
      const xml = '''<tv>
  <channel id="c1"><display-name>Canal</display-name></channel>
  <desconocido>
    <channel id="c2"><display-name>Anidado</display-name></channel>
    <programme start="20261230120000 +0000" stop="20261230130000 +0000" channel="c1"><title>Anidado</title></programme>
  </desconocido>
</tv>
<otra>
  <programme start="20261230140000 +0000" stop="20261230150000 +0000" channel="c1"><title>Fuera</title></programme>
</otra>''';
      final lotes = <LoteEpg>[];
      final resultado = await LectorEpg().leerFlujo(
        Stream.value(utf8.encode(xml)),
        alLote: lotes.add,
      );

      expect(resultado.guiaTruncada, isFalse);
      expect(resultado.canalesLeidos, 1);
      expect(resultado.programasLeidos, 0);
      expect(lotes.expand((lote) => lote.canales).map((canal) => canal.id), [
        'c1',
      ]);
      expect(lotes.expand((lote) => lote.programas), isEmpty);
    },
  );

  test(
    'lee archivos locales planos y gzip y sanea el error de archivo faltante',
    () async {
      final temporal = await Directory.systemTemp.createTemp(
        'iptv_epg_lector_',
      );
      addTearDown(() async {
        if (await temporal.exists()) {
          await temporal.delete(recursive: true);
        }
      });
      final archivoPlano = File(
        '${temporal.path}${Platform.pathSeparator}guia.xml',
      );
      await archivoPlano.writeAsString(_xmlCompleto);
      final archivoGzip = File(
        '${temporal.path}${Platform.pathSeparator}guia.xml.gz',
      );
      await archivoGzip.writeAsBytes(gzip.encode(utf8.encode(_xmlCompleto)));

      final resultadoPlano = await LectorEpg().leerArchivo(
        archivoPlano.path,
        alLote: (_) {},
      );
      final resultadoGzip = await LectorEpg().leerArchivo(
        archivoGzip.path,
        alLote: (_) {},
      );
      expect(resultadoPlano.canalesLeidos, 4);
      expect(resultadoPlano.programasLeidos, 5);
      expect(resultadoGzip.canalesLeidos, 4);
      expect(resultadoGzip.programasLeidos, 5);

      final faltante =
          '${temporal.path}${Platform.pathSeparator}privado-ficticio.xml';
      try {
        await LectorEpg().leerArchivo(faltante, alLote: (_) {});
        fail('Debio lanzar ErrorEpg');
      } on ErrorEpg catch (error) {
        expect(error.mensaje, isNotEmpty);
        expect(error.mensaje, isNot(contains('privado-ficticio')));
        expect(error.mensaje, isNot(contains(temporal.path)));
        expect(error.toString(), isNot(contains('privado-ficticio')));
      }
    },
  );

  test('rechaza un gzip invalido por extension con mensaje estatico', () async {
    try {
      await LectorEpg().leerFlujo(
        Stream.value(utf8.encode(_xmlCompleto)),
        nombreArchivo: 'guia-ficticia.xml.gz',
        alLote: (_) {},
      );
      fail('Debio lanzar ErrorEpg');
    } on ErrorEpg catch (error) {
      expect(error.mensaje, isNotEmpty);
      expect(error.mensaje, isNot(contains('guia-ficticia')));
      expect(error.toString(), isNot(contains('guia-ficticia')));
    }
  });
}
