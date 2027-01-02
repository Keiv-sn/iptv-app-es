import 'package:sqflite/sqflite.dart' show ConflictAlgorithm, Database;

import '../dominio/modelos.dart';
import '../dominio/normalizacion.dart';
import '../dominio/repositorios.dart';

int _msUtc(DateTime fecha) => fecha.toUtc().millisecondsSinceEpoch;

DateTime _fechaUtc(Object? valor) =>
    DateTime.fromMillisecondsSinceEpoch(valor as int, isUtc: true);

Fuente _fuenteDesdeFila(Map<String, Object?> fila) {
  return Fuente(
    id: fila['id'] as int?,
    nombre: fila['nombre'] as String,
    tipo: TipoFuente.values.byName(fila['tipo'] as String),
    url: fila['url'] as String?,
    servidor: fila['servidor'] as String?,
    usuario: fila['usuario'] as String?,
    clave: fila['clave'] as String?,
  );
}

Grupo _grupoDesdeFila(Map<String, Object?> fila) {
  return Grupo(
    id: fila['id'] as int?,
    fuenteId: fila['fuente_id'] as int,
    nombre: fila['nombre'] as String,
  );
}

Canal _canalDesdeFila(Map<String, Object?> fila) {
  return Canal(
    id: fila['id'] as int?,
    fuenteId: fila['fuente_id'] as int,
    grupoId: fila['grupo_id'] as int?,
    nombre: fila['nombre'] as String,
    url: fila['url'] as String,
    tvgId: fila['tvg_id'] as String?,
    logo: fila['logo'] as String?,
    httpReferrer: fila['http_referrer'] as String?,
    httpUserAgent: fila['http_user_agent'] as String?,
    idOrigen: fila['id_origen'] as String?,
  );
}

Programa _programaDesdeFila(Map<String, Object?> fila) {
  return Programa(
    id: fila['id'] as int?,
    canalEpgId: fila['canal_epg_id'] as String,
    titulo: fila['titulo'] as String,
    descripcion: fila['descripcion'] as String?,
    inicio: _fechaUtc(fila['inicio']),
    fin: _fechaUtc(fila['fin']),
  );
}

/// Implementacion SQLite de [RepositorioFuentes].
class RepositorioFuentesSqlite implements RepositorioFuentes {
  RepositorioFuentesSqlite(this._db);

  final Database _db;

  @override
  Future<int> guardarFuente(Fuente fuente) async {
    final valores = <String, Object?>{
      'nombre': fuente.nombre,
      'tipo': fuente.tipo.name,
      'url': fuente.url,
      'servidor': fuente.servidor,
      'usuario': fuente.usuario,
      'clave': fuente.clave,
    };
    if (fuente.id == null) {
      return _db.insert('fuentes', valores);
    }
    await _db.update(
      'fuentes',
      valores,
      where: 'id = ?',
      whereArgs: [fuente.id],
    );
    return fuente.id!;
  }

  @override
  Future<List<Fuente>> listarFuentes() async {
    final filas = await _db.query('fuentes', orderBy: 'id ASC');
    return filas.map(_fuenteDesdeFila).toList();
  }

  @override
  Future<Fuente?> obtenerFuente(int id) async {
    final filas = await _db.query(
      'fuentes',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (filas.isEmpty) {
      return null;
    }
    return _fuenteDesdeFila(filas.first);
  }

  @override
  Future<void> eliminarFuente(int id) async {
    await _db.delete('fuentes', where: 'id = ?', whereArgs: [id]);
  }
}

/// Implementacion SQLite de [RepositorioCanales].
class RepositorioCanalesSqlite implements RepositorioCanales {
  RepositorioCanalesSqlite(this._db);

  final Database _db;

  @override
  Future<void> guardarGrupos(List<Grupo> grupos) async {
    if (grupos.isEmpty) {
      return;
    }
    await _db.transaction((txn) async {
      final lote = txn.batch();
      for (final grupo in grupos) {
        lote.insert('grupos', {
          'fuente_id': grupo.fuenteId,
          'nombre': grupo.nombre,
        });
      }
      await lote.commit(noResult: true);
    });
  }

  @override
  Future<List<Grupo>> listarGrupos(int fuenteId) async {
    final filas = await _db.query(
      'grupos',
      where: 'fuente_id = ?',
      whereArgs: [fuenteId],
      orderBy: 'id ASC',
    );
    return filas.map(_grupoDesdeFila).toList();
  }

  @override
  Future<void> guardarCanales(List<Canal> canales) async {
    if (canales.isEmpty) {
      return;
    }
    await _db.transaction((txn) async {
      final lote = txn.batch();
      for (final canal in canales) {
        lote.insert('canales', {
          'fuente_id': canal.fuenteId,
          'grupo_id': canal.grupoId,
          'nombre': canal.nombre,
          'nombre_normalizado': normalizarTexto(canal.nombre),
          'url': canal.url,
          'tvg_id': canal.tvgId,
          'logo': canal.logo,
          'http_referrer': canal.httpReferrer,
          'http_user_agent': canal.httpUserAgent,
          'id_origen': canal.idOrigen,
        });
      }
      await lote.commit(noResult: true);
    });
  }

  @override
  Future<List<Canal>> listarCanales(int fuenteId, {int? grupoId}) async {
    final condiciones = <String>['fuente_id = ?'];
    final argumentos = <Object?>[fuenteId];
    if (grupoId != null) {
      condiciones.add('grupo_id = ?');
      argumentos.add(grupoId);
    }
    final filas = await _db.query(
      'canales',
      where: condiciones.join(' AND '),
      whereArgs: argumentos,
      orderBy: 'id ASC',
    );
    return filas.map(_canalDesdeFila).toList();
  }

  @override
  Future<List<Canal>> listarCanalesPorTvgId(String tvgId) async {
    final filas = await _db.query(
      'canales',
      where: 'tvg_id = ?',
      whereArgs: [tvgId],
      orderBy: 'id ASC',
    );
    return filas.map(_canalDesdeFila).toList();
  }

  @override
  Future<List<Canal>> buscarCanales(
    String consulta, {
    int? fuenteId,
    int? grupoId,
    int limite = 50,
    int desplazamiento = 0,
  }) async {
    final normalizada = normalizarTexto(consulta);
    final condiciones = <String>[];
    final argumentos = <Object?>[];
    if (normalizada.isNotEmpty) {
      for (final termino in normalizada.split(' ')) {
        condiciones.add('instr(nombre_normalizado, ?) > 0');
        argumentos.add(termino);
      }
    }
    if (fuenteId != null) {
      condiciones.add('fuente_id = ?');
      argumentos.add(fuenteId);
    }
    if (grupoId != null) {
      condiciones.add('grupo_id = ?');
      argumentos.add(grupoId);
    }
    final filas = await _db.query(
      'canales',
      where: condiciones.isEmpty ? null : condiciones.join(' AND '),
      whereArgs: argumentos.isEmpty ? null : argumentos,
      orderBy: 'nombre_normalizado ASC, id ASC',
      limit: limite,
      offset: desplazamiento,
    );
    return filas.map(_canalDesdeFila).toList();
  }

  @override
  Future<int> contarCanales(int fuenteId) async {
    final filas = await _db.rawQuery(
      'SELECT COUNT(*) AS total FROM canales WHERE fuente_id = ?',
      [fuenteId],
    );
    return filas.first['total'] as int;
  }
}

/// Implementacion SQLite de [RepositorioEpg].
class RepositorioEpgSqlite implements RepositorioEpg {
  RepositorioEpgSqlite(this._db);

  final Database _db;

  @override
  Future<void> guardarCanalesEpg(List<CanalEpg> canales) async {
    if (canales.isEmpty) {
      return;
    }
    await _db.transaction((txn) async {
      final lote = txn.batch();
      for (final canal in canales) {
        // INSERT OR IGNORE + UPDATE en lugar de UPSERT: la sintaxis
        // ON CONFLICT DO UPDATE exige SQLite 3.24 y Android 8-10 (API 26-29)
        // trae SQLite anterior. El UPDATE no borra la fila, asi que no
        // dispara la cascada que eliminaria los programas del canal.
        lote.insert('canales_epg', {
          'id': canal.id,
          'nombre': canal.nombre,
          'icono': canal.icono,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        lote.update(
          'canales_epg',
          {'nombre': canal.nombre, 'icono': canal.icono},
          where: 'id = ?',
          whereArgs: [canal.id],
        );
      }
      await lote.commit(noResult: true);
    });
  }

  @override
  Future<void> guardarProgramas(List<Programa> programas) async {
    if (programas.isEmpty) {
      return;
    }
    await _db.transaction((txn) async {
      final lote = txn.batch();
      for (final programa in programas) {
        final inicioMs = _msUtc(programa.inicio);
        final finMs = _msUtc(programa.fin);
        // Mismo patron compatible con SQLite 3.18 que en guardarCanalesEpg.
        lote.insert('programas', {
          'canal_epg_id': programa.canalEpgId,
          'titulo': programa.titulo,
          'descripcion': programa.descripcion,
          'inicio': inicioMs,
          'fin': finMs,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        lote.update(
          'programas',
          {
            'titulo': programa.titulo,
            'descripcion': programa.descripcion,
            'fin': finMs,
          },
          where: 'canal_epg_id = ? AND inicio = ?',
          whereArgs: [programa.canalEpgId, inicioMs],
        );
      }
      await lote.commit(noResult: true);
    });
  }

  @override
  Future<List<Programa>> listarProgramas(
    String canalEpgId, {
    required DateTime desde,
    required DateTime hasta,
  }) async {
    final filas = await _db.query(
      'programas',
      where: 'canal_epg_id = ? AND inicio < ? AND fin > ?',
      whereArgs: [canalEpgId, _msUtc(hasta), _msUtc(desde)],
      orderBy: 'inicio ASC',
    );
    return filas.map(_programaDesdeFila).toList();
  }

  @override
  Future<Programa?> obtenerProgramaActual(
    String canalEpgId, {
    required DateTime ahora,
  }) async {
    final ahoraMs = _msUtc(ahora);
    final filas = await _db.query(
      'programas',
      where: 'canal_epg_id = ? AND inicio <= ? AND fin > ?',
      whereArgs: [canalEpgId, ahoraMs, ahoraMs],
      orderBy: 'inicio DESC',
      limit: 1,
    );
    if (filas.isEmpty) {
      return null;
    }
    return _programaDesdeFila(filas.first);
  }

  @override
  Future<Programa?> obtenerProgramaSiguiente(
    String canalEpgId, {
    required DateTime ahora,
  }) async {
    final filas = await _db.query(
      'programas',
      where: 'canal_epg_id = ? AND inicio > ?',
      whereArgs: [canalEpgId, _msUtc(ahora)],
      orderBy: 'inicio ASC',
      limit: 1,
    );
    if (filas.isEmpty) {
      return null;
    }
    return _programaDesdeFila(filas.first);
  }

  @override
  Future<void> eliminarGuiaEpg() async {
    await _db.transaction((txn) async {
      await txn.delete('programas');
      await txn.delete('canales_epg');
    });
  }

  @override
  Future<int> contarProgramas() async {
    final filas = await _db.rawQuery('SELECT COUNT(*) AS total FROM programas');
    return filas.first['total'] as int;
  }
}

/// Implementacion SQLite de [RepositorioFavoritos].
class RepositorioFavoritosSqlite implements RepositorioFavoritos {
  RepositorioFavoritosSqlite(this._db);

  final Database _db;

  @override
  Future<void> guardarFavorito(Favorito favorito) async {
    await _db.insert('favoritos', {
      'canal_id': favorito.canalId,
      'fecha_alta': _msUtc(favorito.fechaAlta),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> eliminarFavorito(int canalId) async {
    await _db.delete('favoritos', where: 'canal_id = ?', whereArgs: [canalId]);
  }

  @override
  Future<bool> esFavorito(int canalId) async {
    final filas = await _db.query(
      'favoritos',
      columns: ['canal_id'],
      where: 'canal_id = ?',
      whereArgs: [canalId],
      limit: 1,
    );
    return filas.isNotEmpty;
  }

  @override
  Future<List<Favorito>> listarFavoritos() async {
    final filas = await _db.query(
      'favoritos',
      orderBy: 'fecha_alta ASC, canal_id ASC',
    );
    return [
      for (final fila in filas)
        Favorito(
          canalId: fila['canal_id'] as int,
          fechaAlta: _fechaUtc(fila['fecha_alta']),
        ),
    ];
  }
}

/// Implementacion SQLite de [RepositorioAjustes].
class RepositorioAjustesSqlite implements RepositorioAjustes {
  RepositorioAjustesSqlite(this._db);

  final Database _db;

  @override
  Future<void> guardarAjuste(Ajuste ajuste) async {
    await _db.insert('ajustes', {
      'clave': ajuste.clave,
      'valor': ajuste.valor,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<String?> leerAjuste(String clave) async {
    final filas = await _db.query(
      'ajustes',
      columns: ['valor'],
      where: 'clave = ?',
      whereArgs: [clave],
      limit: 1,
    );
    if (filas.isEmpty) {
      return null;
    }
    return filas.first['valor'] as String?;
  }

  @override
  Future<void> eliminarAjuste(String clave) async {
    await _db.delete('ajustes', where: 'clave = ?', whereArgs: [clave]);
  }

  @override
  Future<List<Ajuste>> listarAjustes() async {
    final filas = await _db.query('ajustes', orderBy: 'clave ASC');
    return [
      for (final fila in filas)
        Ajuste(clave: fila['clave'] as String, valor: fila['valor'] as String),
    ];
  }
}
