import 'dart:io' show Platform;

import 'package:sqflite/sqflite.dart'
    show Database, DatabaseFactory, OpenDatabaseOptions, databaseFactory;
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, inMemoryDatabasePath, sqfliteFfiInit;

/// Version actual del esquema SQLite.
const int versionEsquema = 1;

bool _ffiInicializado = false;

DatabaseFactory _fabricaBaseDatos() {
  if (Platform.isAndroid) {
    return databaseFactory;
  }
  if (!_ffiInicializado) {
    sqfliteFfiInit();
    _ffiInicializado = true;
  }
  return databaseFactoryFfi;
}

/// Abre la base SQLite en memoria, pensada para pruebas.
Future<Database> abrirBaseDatosEnMemoria() {
  return abrirBaseDatos(inMemoryDatabasePath);
}

/// Abre (o crea) la base SQLite en [ruta] con el esquema versionado.
Future<Database> abrirBaseDatos(String ruta) {
  return _fabricaBaseDatos().openDatabase(
    ruta,
    options: OpenDatabaseOptions(
      version: versionEsquema,
      onConfigure: _configurar,
      onCreate: _crearEsquema,
      onUpgrade: _migrar,
    ),
  );
}

Future<void> _configurar(Database db) async {
  await db.execute('PRAGMA foreign_keys = ON');
}

Future<void> _crearEsquema(Database db, int version) async {
  await db.execute('''
    CREATE TABLE fuentes (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nombre TEXT NOT NULL,
      tipo TEXT NOT NULL,
      url TEXT,
      servidor TEXT,
      usuario TEXT,
      clave TEXT
    )
  ''');
  await db.execute('''
    CREATE TABLE grupos (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      fuente_id INTEGER NOT NULL,
      nombre TEXT NOT NULL,
      UNIQUE (fuente_id, nombre),
      FOREIGN KEY (fuente_id) REFERENCES fuentes (id) ON DELETE CASCADE
    )
  ''');
  await db.execute('''
    CREATE TABLE canales (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      fuente_id INTEGER NOT NULL,
      grupo_id INTEGER,
      nombre TEXT NOT NULL,
      nombre_normalizado TEXT NOT NULL,
      url TEXT NOT NULL,
      tvg_id TEXT,
      logo TEXT,
      http_referrer TEXT,
      http_user_agent TEXT,
      id_origen TEXT,
      FOREIGN KEY (fuente_id) REFERENCES fuentes (id) ON DELETE CASCADE,
      FOREIGN KEY (grupo_id) REFERENCES grupos (id) ON DELETE SET NULL
    )
  ''');
  await db.execute('CREATE INDEX idx_canales_fuente ON canales (fuente_id)');
  await db.execute('CREATE INDEX idx_canales_grupo ON canales (grupo_id)');
  await db.execute('CREATE INDEX idx_canales_tvg_id ON canales (tvg_id)');
  await db.execute(
    'CREATE INDEX idx_canales_nombre_normalizado '
    'ON canales (nombre_normalizado)',
  );
  await db.execute('''
    CREATE TABLE canales_epg (
      id TEXT PRIMARY KEY NOT NULL,
      nombre TEXT NOT NULL,
      icono TEXT
    )
  ''');
  await db.execute('''
    CREATE TABLE programas (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      canal_epg_id TEXT NOT NULL,
      titulo TEXT NOT NULL,
      descripcion TEXT,
      inicio INTEGER NOT NULL,
      fin INTEGER NOT NULL,
      UNIQUE (canal_epg_id, inicio),
      FOREIGN KEY (canal_epg_id) REFERENCES canales_epg (id) ON DELETE CASCADE
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_programas_canal_tiempo '
    'ON programas (canal_epg_id, inicio, fin)',
  );
  await db.execute('''
    CREATE TABLE favoritos (
      canal_id INTEGER PRIMARY KEY NOT NULL,
      fecha_alta INTEGER NOT NULL,
      FOREIGN KEY (canal_id) REFERENCES canales (id) ON DELETE CASCADE
    )
  ''');
  await db.execute('''
    CREATE TABLE ajustes (
      clave TEXT PRIMARY KEY NOT NULL,
      valor TEXT NOT NULL
    )
  ''');
}

/// Punto unico para futuras migraciones del esquema.
Future<void> _migrar(Database db, int versionAnterior, int versionNueva) async {
  // La version 1 es la inicial; las versiones siguientes agregaran aqui sus
  // pasos incrementales.
}
