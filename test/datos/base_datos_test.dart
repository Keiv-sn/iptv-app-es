import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/base_datos.dart';
import 'package:iptv_app/datos/repositorios_sqlite.dart';
import 'package:iptv_app/dominio/modelos.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  test(
    'la base en memoria abre con la version de esquema y claves foraneas',
    () async {
      final db = await abrirBaseDatosEnMemoria();
      try {
        expect(await db.getVersion(), versionEsquema);
        final clavesForaneas = await db.rawQuery('PRAGMA foreign_keys');
        expect(clavesForaneas.first.values.first, 1);

        final indices = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%'",
        );
        final nombres = indices.map((fila) => fila['name'] as String).toList();
        expect(
          nombres,
          containsAll(<String>[
            'idx_canales_fuente',
            'idx_canales_grupo',
            'idx_canales_tvg_id',
            'idx_canales_nombre_normalizado',
            'idx_programas_canal_tiempo',
          ]),
        );
      } finally {
        await db.close();
      }
    },
  );

  test(
    'cerrar y abrir la base en archivo conserva datos y version de esquema',
    () async {
      final directorio = await Directory.systemTemp.createTemp('iptv_app_bd_');
      final ruta = '${directorio.path}${Platform.pathSeparator}prueba.db';
      Database? db;
      try {
        db = await abrirBaseDatos(ruta);
        expect(await db.getVersion(), versionEsquema);
        final repositorio = RepositorioFuentesSqlite(db);
        final id = await repositorio.guardarFuente(
          const Fuente(
            nombre: 'Lista local',
            tipo: TipoFuente.m3uArchivo,
            url: 'C:/datos/lista.m3u',
          ),
        );
        await db.close();
        db = null;

        final reabierta = await abrirBaseDatos(ruta);
        db = reabierta;
        expect(await reabierta.getVersion(), versionEsquema);
        final fuente = await RepositorioFuentesSqlite(reabierta)
            .obtenerFuente(id);
        expect(
          fuente,
          Fuente(
            id: id,
            nombre: 'Lista local',
            tipo: TipoFuente.m3uArchivo,
            url: 'C:/datos/lista.m3u',
          ),
        );
      } finally {
        await db?.close();
        if (await directorio.exists()) {
          await directorio.delete(recursive: true);
        }
      }
    },
  );
}
