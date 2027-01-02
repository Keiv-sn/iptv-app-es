import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/base_datos.dart';
import 'package:iptv_app/datos/repositorios_sqlite.dart';
import 'package:iptv_app/dominio/modelos.dart';
import 'package:sqflite/sqflite.dart' show Database, DatabaseException;

void main() {
  late Database db;
  late RepositorioFuentesSqlite fuentes;
  late RepositorioCanalesSqlite canales;
  late RepositorioEpgSqlite epg;
  late RepositorioFavoritosSqlite favoritos;
  late RepositorioAjustesSqlite ajustes;

  setUp(() async {
    db = await abrirBaseDatosEnMemoria();
    fuentes = RepositorioFuentesSqlite(db);
    canales = RepositorioCanalesSqlite(db);
    epg = RepositorioEpgSqlite(db);
    favoritos = RepositorioFavoritosSqlite(db);
    ajustes = RepositorioAjustesSqlite(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> crearFuente([String nombre = 'Lista de prueba']) {
    return fuentes.guardarFuente(
      Fuente(
        nombre: nombre,
        tipo: TipoFuente.m3uUrl,
        url: 'https://ejemplo.invalid/$nombre.m3u',
      ),
    );
  }

  test('guarda, actualiza, lista y elimina fuentes', () async {
    final id = await crearFuente('Chile');
    expect(id, greaterThan(0));
    final guardada = await fuentes.obtenerFuente(id);
    expect(
      guardada,
      Fuente(
        id: id,
        nombre: 'Chile',
        tipo: TipoFuente.m3uUrl,
        url: 'https://ejemplo.invalid/Chile.m3u',
      ),
    );

    final actualizada = Fuente(
      id: id,
      nombre: 'Chile actualizada',
      tipo: TipoFuente.m3uUrl,
      url: 'https://ejemplo.invalid/otra.m3u',
    );
    await fuentes.guardarFuente(actualizada);
    expect(await fuentes.obtenerFuente(id), actualizada);

    final xtreamId = await fuentes.guardarFuente(
      const Fuente(
        nombre: 'Proveedor ficticio',
        tipo: TipoFuente.xtream,
        servidor: 'http://servidor.ejemplo.invalid:8080',
        usuario: 'usuario-ficticio',
        clave: 'clave-ficticia',
      ),
    );
    final lista = await fuentes.listarFuentes();
    expect(lista.map((fuente) => fuente.id), [id, xtreamId]);
    expect(lista.last.tipo, TipoFuente.xtream);
    expect(lista.last.servidor, 'http://servidor.ejemplo.invalid:8080');

    await fuentes.eliminarFuente(id);
    expect(await fuentes.obtenerFuente(id), isNull);
    expect((await fuentes.listarFuentes()).length, 1);
  });

  test('guarda grupos unicos por fuente y canales por lote', () async {
    final fuenteId = await crearFuente();
    final otraFuenteId = await crearFuente('Otra lista');

    await canales.guardarGrupos([
      Grupo(fuenteId: fuenteId, nombre: 'General'),
      Grupo(fuenteId: fuenteId, nombre: 'Deportes'),
    ]);
    final grupos = await canales.listarGrupos(fuenteId);
    expect(grupos.map((grupo) => grupo.nombre), ['General', 'Deportes']);
    expect(grupos.every((grupo) => grupo.id != null), isTrue);

    await canales.guardarGrupos([
      Grupo(fuenteId: otraFuenteId, nombre: 'General'),
    ]);
    await expectLater(
      canales.guardarGrupos([Grupo(fuenteId: fuenteId, nombre: 'General')]),
      throwsA(isA<DatabaseException>()),
    );

    final general = grupos.first.id!;
    final deportes = grupos.last.id!;
    await canales.guardarCanales([
      Canal(
        fuenteId: fuenteId,
        grupoId: general,
        nombre: 'Canal Ejemplo',
        url: 'https://stream.ejemplo.invalid/live/1',
        tvgId: 'CanalEjemplo.cl@SD',
        logo: 'https://logos.ejemplo.invalid/canal.png',
        httpReferrer: 'https://sitio.ejemplo.invalid/',
        httpUserAgent: 'AgenteFicticio/1.0',
        idOrigen: '12',
      ),
      Canal(
        fuenteId: fuenteId,
        grupoId: deportes,
        nombre: 'Deportes Uno',
        url: 'https://stream.ejemplo.invalid/live/2',
        tvgId: 'Deportes.cl',
      ),
      Canal(
        fuenteId: fuenteId,
        nombre: 'Canal sin grupo',
        url: 'https://stream.ejemplo.invalid/live/3',
      ),
    ]);

    expect(await canales.contarCanales(fuenteId), 3);
    final lista = await canales.listarCanales(fuenteId);
    expect(lista.length, 3);
    final ejemplo = lista.first;
    expect(ejemplo.id, isNotNull);
    expect(ejemplo.grupoId, general);
    expect(ejemplo.nombre, 'Canal Ejemplo');
    expect(ejemplo.url, 'https://stream.ejemplo.invalid/live/1');
    expect(ejemplo.tvgId, 'CanalEjemplo.cl@SD');
    expect(ejemplo.logo, 'https://logos.ejemplo.invalid/canal.png');
    expect(ejemplo.httpReferrer, 'https://sitio.ejemplo.invalid/');
    expect(ejemplo.httpUserAgent, 'AgenteFicticio/1.0');
    expect(ejemplo.idOrigen, '12');
    expect(lista.last.grupoId, isNull);

    expect(
      (await canales.listarCanales(
        fuenteId,
        grupoId: deportes,
      )).map((canal) => canal.nombre),
      ['Deportes Uno'],
    );
    final porTvg = await canales.listarCanalesPorTvgId('CanalEjemplo.cl@SD');
    expect(porTvg.map((canal) => canal.nombre), ['Canal Ejemplo']);
    expect(await canales.listarCanalesPorTvgId('no-existe'), isEmpty);

    await expectLater(
      canales.guardarCanales([
        const Canal(
          fuenteId: 99999,
          nombre: 'Huerfano',
          url: 'https://stream.ejemplo.invalid/huerfano',
        ),
      ]),
      throwsA(isA<DatabaseException>()),
    );
  });

  test(
    'eliminar una fuente borra en cascada grupos, canales y favoritos',
    () async {
      final fuenteId = await crearFuente('Se borra');
      final otraFuenteId = await crearFuente('Se queda');
      await canales.guardarGrupos([
        Grupo(fuenteId: fuenteId, nombre: 'General'),
        Grupo(fuenteId: otraFuenteId, nombre: 'General'),
      ]);
      final grupo = (await canales.listarGrupos(fuenteId)).first;
      final otroGrupo = (await canales.listarGrupos(otraFuenteId)).first;
      await canales.guardarCanales([
        Canal(
          fuenteId: fuenteId,
          grupoId: grupo.id,
          nombre: 'Canal que se borra',
          url: 'https://stream.ejemplo.invalid/borrar',
        ),
        Canal(
          fuenteId: otraFuenteId,
          grupoId: otroGrupo.id,
          nombre: 'Canal que se queda',
          url: 'https://stream.ejemplo.invalid/queda',
        ),
      ]);
      final canalId = (await canales.listarCanales(fuenteId)).first.id!;
      await favoritos.guardarFavorito(
        Favorito(canalId: canalId, fechaAlta: DateTime.utc(2026, 12, 30, 12)),
      );

      await fuentes.eliminarFuente(fuenteId);

      expect(await canales.listarGrupos(fuenteId), isEmpty);
      expect(await canales.listarCanales(fuenteId), isEmpty);
      expect(await canales.contarCanales(fuenteId), 0);
      expect(await favoritos.esFavorito(canalId), isFalse);
      expect(await favoritos.listarFavoritos(), isEmpty);
      final gruposRestantes = await db.query('grupos');
      expect(gruposRestantes.map((fila) => fila['fuente_id']), [otraFuenteId]);
      final canalesRestantes = await db.query('canales');
      expect(canalesRestantes.map((fila) => fila['fuente_id']), [otraFuenteId]);
      expect(await db.query('favoritos'), isEmpty);
      expect(await canales.contarCanales(otraFuenteId), 1);
    },
  );

  test(
    'un fallo a mitad de un lote revierte la transaccion completa',
    () async {
      final fuenteId = await crearFuente();
      await expectLater(
        canales.guardarCanales([
          Canal(
            fuenteId: fuenteId,
            nombre: 'Canal valido',
            url: 'https://stream.ejemplo.invalid/valido',
          ),
          const Canal(
            fuenteId: 99999,
            nombre: 'Canal huerfano',
            url: 'https://stream.ejemplo.invalid/huerfano',
          ),
        ]),
        throwsA(isA<DatabaseException>()),
      );
      expect(await canales.contarCanales(fuenteId), 0);
      expect(await db.query('canales'), isEmpty);

      await epg.guardarCanalesEpg([
        const CanalEpg(id: 'canal-ok', nombre: 'Canal OK'),
      ]);
      final base = DateTime.utc(2026, 12, 30);
      await expectLater(
        epg.guardarProgramas([
          Programa(
            canalEpgId: 'canal-ok',
            titulo: 'Programa valido',
            inicio: base,
            fin: base.add(const Duration(hours: 1)),
          ),
          Programa(
            canalEpgId: 'canal-inexistente',
            titulo: 'Programa huerfano',
            inicio: base,
            fin: base.add(const Duration(hours: 1)),
          ),
        ]),
        throwsA(isA<DatabaseException>()),
      );
      expect(await epg.contarProgramas(), 0);
    },
  );

  test(
    'normaliza nombres para busqueda y filtra por fuente, grupo y limite',
    () async {
      final fuenteId = await crearFuente();
      await canales.guardarGrupos([
        Grupo(fuenteId: fuenteId, nombre: 'General'),
        Grupo(fuenteId: fuenteId, nombre: 'Deportes'),
      ]);
      final grupos = await canales.listarGrupos(fuenteId);
      final general = grupos.first.id!;
      final deportes = grupos.last.id!;
      await canales.guardarCanales([
        Canal(
          fuenteId: fuenteId,
          grupoId: general,
          nombre: 'Canal ÑANDÚ',
          url: 'https://stream.ejemplo.invalid/1',
        ),
        Canal(
          fuenteId: fuenteId,
          grupoId: general,
          nombre: 'Canal Uno',
          url: 'https://stream.ejemplo.invalid/2',
        ),
        Canal(
          fuenteId: fuenteId,
          grupoId: deportes,
          nombre: 'Deportes HD',
          url: 'https://stream.ejemplo.invalid/3',
        ),
      ]);

      expect(
        (await canales.buscarCanales(
          'nandu',
          fuenteId: fuenteId,
        )).map((canal) => canal.nombre),
        ['Canal ÑANDÚ'],
      );
      expect(
        (await canales.buscarCanales(
          '  CANAL   uno ',
          fuenteId: fuenteId,
        )).map((canal) => canal.nombre),
        ['Canal Uno'],
      );
      expect(
        (await canales.buscarCanales(
          'canal',
          fuenteId: fuenteId,
          grupoId: general,
        )).map((canal) => canal.nombre).toSet(),
        {'Canal ÑANDÚ', 'Canal Uno'},
      );
      expect((await canales.buscarCanales('canal', limite: 1)).length, 1);
      expect(await canales.buscarCanales('inexistente'), isEmpty);

      final fila = await db.query(
        'canales',
        columns: ['nombre_normalizado'],
        where: 'nombre = ?',
        whereArgs: ['Canal ÑANDÚ'],
      );
      expect(fila.first['nombre_normalizado'], 'canal nandu');
    },
  );

  test(
    'guarda canales y programas EPG con consulta por tvg-id y rango',
    () async {
      await epg.guardarCanalesEpg([
        const CanalEpg(
          id: 'CanalEjemplo.cl@SD',
          nombre: 'Canal Ejemplo',
          icono: 'https://logos.ejemplo.invalid/canal.png',
        ),
        const CanalEpg(id: 'Deportes.cl', nombre: 'Deportes'),
      ]);
      final base = DateTime.utc(2026, 12, 30);
      await epg.guardarProgramas([
        Programa(
          canalEpgId: 'CanalEjemplo.cl@SD',
          titulo: 'Empieza antes',
          inicio: base.add(const Duration(hours: 11)),
          fin: base.add(const Duration(hours: 12, minutes: 30)),
        ),
        Programa(
          canalEpgId: 'CanalEjemplo.cl@SD',
          titulo: 'Dentro del rango',
          descripcion: 'Descripcion ficticia',
          inicio: base.add(const Duration(hours: 12, minutes: 30)),
          fin: base.add(const Duration(hours: 13, minutes: 30)),
        ),
        Programa(
          canalEpgId: 'CanalEjemplo.cl@SD',
          titulo: 'Empieza al limite',
          inicio: base.add(const Duration(hours: 14)),
          fin: base.add(const Duration(hours: 15)),
        ),
        Programa(
          canalEpgId: 'Deportes.cl',
          titulo: 'Otro canal',
          inicio: base.add(const Duration(hours: 12)),
          fin: base.add(const Duration(hours: 13)),
        ),
      ]);

      expect(await epg.contarProgramas(), 4);
      final enRango = await epg.listarProgramas(
        'CanalEjemplo.cl@SD',
        desde: base.add(const Duration(hours: 12)),
        hasta: base.add(const Duration(hours: 14)),
      );
      expect(enRango.map((programa) => programa.titulo), [
        'Empieza antes',
        'Dentro del rango',
      ]);
      expect(enRango.first.inicio.isUtc, isTrue);
      expect(enRango.last.descripcion, 'Descripcion ficticia');
      expect(
        enRango.last.inicio,
        base.add(const Duration(hours: 12, minutes: 30)),
      );
      expect(
        enRango.last.fin,
        base.add(const Duration(hours: 13, minutes: 30)),
      );

      await epg.guardarCanalesEpg([
        const CanalEpg(id: 'CanalEjemplo.cl@SD', nombre: 'Canal renombrado'),
      ]);
      expect(await epg.contarProgramas(), 4);
      final canalEpg = await db.query(
        'canales_epg',
        where: 'id = ?',
        whereArgs: ['CanalEjemplo.cl@SD'],
      );
      expect(canalEpg.first['nombre'], 'Canal renombrado');

      await epg.guardarProgramas([
        Programa(
          canalEpgId: 'CanalEjemplo.cl@SD',
          titulo: 'Titulo corregido',
          inicio: base.add(const Duration(hours: 12, minutes: 30)),
          fin: base.add(const Duration(hours: 13, minutes: 45)),
        ),
      ]);
      expect(await epg.contarProgramas(), 4);
      final corregido = await epg.listarProgramas(
        'CanalEjemplo.cl@SD',
        desde: base.add(const Duration(hours: 12, minutes: 30)),
        hasta: base.add(const Duration(hours: 12, minutes: 31)),
      );
      expect(corregido.single.titulo, 'Titulo corregido');

      await expectLater(
        epg.guardarProgramas([
          Programa(
            canalEpgId: 'no-existe',
            titulo: 'Huerfano',
            inicio: base,
            fin: base.add(const Duration(hours: 1)),
          ),
        ]),
        throwsA(isA<DatabaseException>()),
      );

      await db.delete(
        'canales_epg',
        where: 'id = ?',
        whereArgs: ['CanalEjemplo.cl@SD'],
      );
      expect(await epg.contarProgramas(), 1);
    },
  );

  test('elimina la guia EPG completa y permite guardar una nueva', () async {
    await epg.guardarCanalesEpg([
      const CanalEpg(id: 'canal-viejo', nombre: 'Canal viejo'),
      const CanalEpg(id: 'canal-sin-programas', nombre: 'Sin programas'),
    ]);
    final base = DateTime.utc(2026, 12, 30, 10);
    await epg.guardarProgramas([
      Programa(
        canalEpgId: 'canal-viejo',
        titulo: 'Programa viejo',
        inicio: base,
        fin: base.add(const Duration(hours: 1)),
      ),
    ]);
    expect(await epg.contarProgramas(), 1);

    await epg.eliminarGuiaEpg();

    expect(await epg.contarProgramas(), 0);
    expect(await db.query('programas'), isEmpty);
    expect(await db.query('canales_epg'), isEmpty);
    await epg.eliminarGuiaEpg();
    expect(await epg.contarProgramas(), 0);

    await epg.guardarCanalesEpg([
      const CanalEpg(id: 'canal-nuevo', nombre: 'Canal nuevo'),
    ]);
    await epg.guardarProgramas([
      Programa(
        canalEpgId: 'canal-nuevo',
        titulo: 'Programa nuevo',
        inicio: base,
        fin: base.add(const Duration(hours: 1)),
      ),
    ]);
    expect(await epg.contarProgramas(), 1);
    expect(await db.query('canales_epg'), hasLength(1));
  });

  test('consulta programa actual y siguiente con limites en UTC', () async {
    await epg.guardarCanalesEpg([
      const CanalEpg(id: 'canal-guia', nombre: 'Canal con guia'),
      const CanalEpg(id: 'canal-vacio', nombre: 'Canal sin programas'),
    ]);
    final base = DateTime.utc(2026, 12, 30, 10);
    await epg.guardarProgramas([
      Programa(
        canalEpgId: 'canal-guia',
        titulo: 'A',
        inicio: base,
        fin: base.add(const Duration(hours: 1)),
      ),
      Programa(
        canalEpgId: 'canal-guia',
        titulo: 'B',
        inicio: base.add(const Duration(hours: 1)),
        fin: base.add(const Duration(hours: 2)),
      ),
      Programa(
        canalEpgId: 'canal-guia',
        titulo: 'C',
        inicio: base.add(const Duration(hours: 3)),
        fin: base.add(const Duration(hours: 4)),
      ),
    ]);

    final inicioA = await epg.obtenerProgramaActual('canal-guia', ahora: base);
    expect(inicioA?.titulo, 'A');
    expect(inicioA?.inicio.isUtc, isTrue);
    final siguienteDeA = await epg.obtenerProgramaSiguiente(
      'canal-guia',
      ahora: base,
    );
    expect(siguienteDeA?.titulo, 'B');
    expect(siguienteDeA?.inicio.isUtc, isTrue);

    final finA = base.add(const Duration(hours: 1));
    final enB = await epg.obtenerProgramaActual('canal-guia', ahora: finA);
    expect(enB?.titulo, 'B');
    expect(
      (await epg.obtenerProgramaSiguiente('canal-guia', ahora: finA))?.titulo,
      'C',
    );

    final finB = base.add(const Duration(hours: 2));
    expect(await epg.obtenerProgramaActual('canal-guia', ahora: finB), isNull);
    expect(
      (await epg.obtenerProgramaSiguiente('canal-guia', ahora: finB))?.titulo,
      'C',
    );

    final duranteC = base.add(const Duration(hours: 3, minutes: 30));
    expect(
      (await epg.obtenerProgramaActual('canal-guia', ahora: duranteC))?.titulo,
      'C',
    );
    expect(
      await epg.obtenerProgramaSiguiente('canal-guia', ahora: duranteC),
      isNull,
    );

    final finC = base.add(const Duration(hours: 4));
    expect(await epg.obtenerProgramaActual('canal-guia', ahora: finC), isNull);
    expect(
      await epg.obtenerProgramaSiguiente('canal-guia', ahora: finC),
      isNull,
    );

    final ahoraLocal = base.add(const Duration(minutes: 30)).toLocal();
    final actualLocal = await epg.obtenerProgramaActual(
      'canal-guia',
      ahora: ahoraLocal,
    );
    expect(actualLocal?.titulo, 'A');
    expect(actualLocal?.inicio.isUtc, isTrue);

    expect(await epg.obtenerProgramaActual('canal-vacio', ahora: base), isNull);
    expect(
      await epg.obtenerProgramaSiguiente('canal-vacio', ahora: base),
      isNull,
    );
    expect(await epg.obtenerProgramaActual('no-existe', ahora: base), isNull);
    expect(
      await epg.obtenerProgramaSiguiente('no-existe', ahora: base),
      isNull,
    );
  });

  test('guarda favoritos y ajustes con sustitucion por clave', () async {
    final fuenteId = await crearFuente();
    await canales.guardarCanales([
      Canal(
        fuenteId: fuenteId,
        nombre: 'Canal A',
        url: 'https://stream.ejemplo.invalid/a',
      ),
      Canal(
        fuenteId: fuenteId,
        nombre: 'Canal B',
        url: 'https://stream.ejemplo.invalid/b',
      ),
    ]);
    final lista = await canales.listarCanales(fuenteId);
    final canalA = lista.first.id!;
    final canalB = lista.last.id!;
    final temprano = DateTime.utc(2026, 12, 30, 10);
    final tarde = DateTime.utc(2026, 12, 30, 12);

    await favoritos.guardarFavorito(
      Favorito(canalId: canalA, fechaAlta: tarde),
    );
    await favoritos.guardarFavorito(
      Favorito(canalId: canalB, fechaAlta: temprano),
    );
    expect(await favoritos.esFavorito(canalA), isTrue);
    expect(await favoritos.esFavorito(canalB), isTrue);
    expect(
      (await favoritos.listarFavoritos()).map((favorito) => favorito.canalId),
      [canalB, canalA],
    );

    final masTarde = DateTime.utc(2026, 12, 30, 13);
    await favoritos.guardarFavorito(
      Favorito(canalId: canalA, fechaAlta: masTarde),
    );
    final actualizados = await favoritos.listarFavoritos();
    expect(actualizados.length, 2);
    expect(actualizados.first.canalId, canalB);
    expect(actualizados.last.fechaAlta, masTarde);

    await favoritos.eliminarFavorito(canalB);
    expect(await favoritos.esFavorito(canalB), isFalse);
    expect((await favoritos.listarFavoritos()).length, 1);

    await expectLater(
      favoritos.guardarFavorito(Favorito(canalId: 99999, fechaAlta: temprano)),
      throwsA(isA<DatabaseException>()),
    );

    await ajustes.guardarAjuste(const Ajuste(clave: 'tema', valor: 'oscuro'));
    expect(await ajustes.leerAjuste('tema'), 'oscuro');
    await ajustes.guardarAjuste(const Ajuste(clave: 'tema', valor: 'claro'));
    expect(await ajustes.leerAjuste('tema'), 'claro');
    await ajustes.guardarAjuste(
      const Ajuste(clave: 'buffer', valor: 'pequeno'),
    );
    expect((await ajustes.listarAjustes()).map((ajuste) => ajuste.clave), [
      'buffer',
      'tema',
    ]);
    await ajustes.eliminarAjuste('tema');
    expect(await ajustes.leerAjuste('tema'), isNull);
    expect(await ajustes.leerAjuste('buffer'), 'pequeno');
  });

  test(
    'inserta 10.000 canales y 10.000 programas por lotes con tiempo medido',
    () async {
      final fuenteId = await crearFuente();
      final listaCanales = List<Canal>.generate(
        10000,
        (indice) => Canal(
          fuenteId: fuenteId,
          nombre: 'Canal $indice',
          url: 'https://stream.ejemplo.invalid/live/$indice',
          idOrigen: '$indice',
        ),
      );
      final cronometroCanales = Stopwatch()..start();
      await canales.guardarCanales(listaCanales);
      cronometroCanales.stop();
      expect(await canales.contarCanales(fuenteId), 10000);
      expect(
        (await canales.buscarCanales('canal 9999'))
            .map((canal) => canal.nombre),
        ['Canal 9999'],
      );

      const canalesEpg = 20;
      await epg.guardarCanalesEpg([
        for (var i = 0; i < canalesEpg; i++)
          CanalEpg(id: 'epg-$i', nombre: 'Canal EPG $i'),
      ]);
      final base = DateTime.utc(2026, 1, 1);
      final listaProgramas = List<Programa>.generate(10000, (indice) {
        final canal = indice % canalesEpg;
        final franja = indice ~/ canalesEpg;
        final inicio = base.add(Duration(hours: franja));
        return Programa(
          canalEpgId: 'epg-$canal',
          titulo: 'Programa $indice',
          inicio: inicio,
          fin: inicio.add(const Duration(minutes: 30)),
        );
      });
      final cronometroProgramas = Stopwatch()..start();
      await epg.guardarProgramas(listaProgramas);
      cronometroProgramas.stop();
      expect(await epg.contarProgramas(), 10000);
      final primeros = await epg.listarProgramas(
        'epg-0',
        desde: base,
        hasta: base.add(const Duration(hours: 3)),
      );
      expect(primeros.length, 3);
      expect(primeros.first.titulo, 'Programa 0');

      debugPrint(
        'Inserción masiva medida: 10.000 canales en '
        '${cronometroCanales.elapsedMilliseconds} ms; '
        '10.000 programas EPG en '
        '${cronometroProgramas.elapsedMilliseconds} ms.',
      );
      expect(cronometroCanales.elapsedMilliseconds, lessThan(30000));
      expect(cronometroProgramas.elapsedMilliseconds, lessThan(30000));
    },
  );
}
