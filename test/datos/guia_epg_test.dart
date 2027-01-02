import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/base_datos.dart';
import 'package:iptv_app/datos/repositorios_sqlite.dart';
import 'package:iptv_app/dominio/modelos.dart';
import 'package:iptv_app/dominio/repositorios.dart';
import 'package:iptv_app/datos/guia_epg.dart';
import 'package:sqflite/sqflite.dart' show Database;

void main() {
  late Database db;
  late RepositorioEpgSqlite repositorio;
  late ConsultorEpg consultor;

  setUp(() async {
    db = await abrirBaseDatosEnMemoria();
    repositorio = RepositorioEpgSqlite(db);
    consultor = ConsultorEpg(repositorio);
    await repositorio.guardarCanalesEpg([
      const CanalEpg(id: 'CanalUno.cl@SD', nombre: 'Canal Uno'),
      const CanalEpg(id: 'CanalDos.cl', nombre: 'Canal Dos'),
    ]);
    final base = DateTime.utc(2026, 12, 30, 12);
    await repositorio.guardarProgramas([
      Programa(
        canalEpgId: 'CanalUno.cl@SD',
        titulo: 'Actual',
        descripcion: 'Descripcion actual',
        inicio: base,
        fin: base.add(const Duration(hours: 1)),
      ),
      Programa(
        canalEpgId: 'CanalUno.cl@SD',
        titulo: 'Siguiente',
        inicio: base.add(const Duration(hours: 1)),
        fin: base.add(const Duration(hours: 2)),
      ),
    ]);
  });

  tearDown(() async {
    await db.close();
  });

  test('devuelve actual y siguiente para un tvg-id exacto', () async {
    final programacion = await consultor.obtenerProgramacion(
      'CanalUno.cl@SD',
      ahora: DateTime.utc(2026, 12, 30, 12, 30),
    );

    expect(programacion.actual?.titulo, 'Actual');
    expect(programacion.actual?.descripcion, 'Descripcion actual');
    expect(programacion.siguiente?.titulo, 'Siguiente');
    expect(programacion.actual?.inicio.isUtc, isTrue);
    expect(programacion.siguiente?.inicio.isUtc, isTrue);
  });

  test('canal sin guia o tvg-id no exacto devuelve vacio', () async {
    final sinProgramas = await consultor.obtenerProgramacion(
      'CanalDos.cl',
      ahora: DateTime.utc(2026, 12, 30, 12, 30),
    );
    final distinto = await consultor.obtenerProgramacion(
      'canaluno.cl@sd',
      ahora: DateTime.utc(2026, 12, 30, 12, 30),
    );
    final parcial = await consultor.obtenerProgramacion(
      'CanalUno.cl',
      ahora: DateTime.utc(2026, 12, 30, 12, 30),
    );
    final inexistente = await consultor.obtenerProgramacion(
      'NoExiste.cl',
      ahora: DateTime.utc(2026, 12, 30, 12, 30),
    );

    for (final programacion in [sinProgramas, distinto, parcial, inexistente]) {
      expect(programacion.actual, isNull);
      expect(programacion.siguiente, isNull);
      expect(programacion, const ProgramacionEpg());
    }
  });

  test(
    'acepta ahora local, lo convierte a UTC y usa ahora del sistema si falta',
    () async {
      final ahoraLocal = DateTime.utc(2026, 12, 30, 12, 30).toLocal();
      final conLocal = await consultor.obtenerProgramacion(
        'CanalUno.cl@SD',
        ahora: ahoraLocal,
      );
      expect(conLocal.actual?.titulo, 'Actual');
      expect(conLocal.siguiente?.titulo, 'Siguiente');

      final ahoraSistema = DateTime.now().toUtc();
      await repositorio.eliminarGuiaEpg();
      await repositorio.guardarCanalesEpg([
        const CanalEpg(id: 'CanalAhora', nombre: 'Canal ahora'),
      ]);
      await repositorio.guardarProgramas([
        Programa(
          canalEpgId: 'CanalAhora',
          titulo: 'En curso',
          inicio: ahoraSistema.subtract(const Duration(minutes: 5)),
          fin: ahoraSistema.add(const Duration(minutes: 5)),
        ),
      ]);
      final programacionSistema = await consultor.obtenerProgramacion(
        'CanalAhora',
      );
      expect(programacionSistema.actual?.titulo, 'En curso');
    },
  );

  test('ProgramacionEpg compara por valor', () {
    final base = DateTime.utc(2026, 12, 30, 12);
    final programa = Programa(
      canalEpgId: 'CanalUno.cl@SD',
      titulo: 'Actual',
      inicio: base,
      fin: base.add(const Duration(hours: 1)),
    );
    final primera = ProgramacionEpg(actual: programa);
    final segunda = ProgramacionEpg(actual: programa);
    expect(primera, segunda);
    expect(primera.hashCode, segunda.hashCode);
    expect(primera, isNot(const ProgramacionEpg()));
  });
}
