import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/base_datos.dart';
import 'package:iptv_app/datos/importador_epg.dart';
import 'package:iptv_app/datos/repositorios_sqlite.dart';
import 'package:iptv_app/dominio/modelos.dart';
import 'package:iptv_app/dominio/repositorios.dart';
import 'package:sqflite/sqflite.dart' show Database;

class _RepositorioEpgGrabador implements RepositorioEpg {
  _RepositorioEpgGrabador(this.base);

  final RepositorioEpg base;
  final List<int> lotesCanales = [];
  final List<int> lotesProgramas = [];
  int eliminarLlamadas = 0;

  @override
  Future<void> guardarCanalesEpg(List<CanalEpg> canales) async {
    lotesCanales.add(canales.length);
    await base.guardarCanalesEpg(canales);
  }

  @override
  Future<void> guardarProgramas(List<Programa> programas) async {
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
    eliminarLlamadas++;
    await base.eliminarGuiaEpg();
  }

  @override
  Future<int> contarProgramas() {
    return base.contarProgramas();
  }
}

String _fechaEpg(DateTime valor) {
  final utc = valor.toUtc();
  String dos(int numero) => numero.toString().padLeft(2, '0');
  return '${utc.year.toString().padLeft(4, '0')}'
      '${dos(utc.month)}${dos(utc.day)}'
      '${dos(utc.hour)}${dos(utc.minute)}${dos(utc.second)} +0000';
}

void main() {
  test('importa 50.000 programas por lotes con tiempo y memoria acotados', () async {
    final temporal = await Directory.systemTemp.createTemp('iptv_epg_grande_');
    Database? db;
    addTearDown(() async {
      await db?.close();
      if (await temporal.exists()) {
        await temporal.delete(recursive: true);
      }
    });

    final rutaXml = '${temporal.path}${Platform.pathSeparator}guia_50000.xml';
    final sumidero = File(rutaXml).openWrite();
    sumidero.write(
      '<tv><channel id="canal-masivo">'
      '<display-name>Canal masivo</display-name></channel>',
    );
    final base = DateTime.utc(2026, 12, 30);
    final descripcion =
        'Descripcion sintetica de prueba sin datos reales para exigir '
        'memoria acotada durante el parseo y guardado por lotes de la guia '
        'EPG ficticia.';
    for (var i = 0; i < 50000; i++) {
      final inicio = base.add(Duration(minutes: i));
      final fin = inicio.add(const Duration(minutes: 1));
      sumidero.write(
        '<programme start="${_fechaEpg(inicio)}" '
        'stop="${_fechaEpg(fin)}" channel="canal-masivo">'
        '<title>Programa sintetico $i</title>'
        '<desc>$descripcion</desc></programme>',
      );
    }
    sumidero.write('</tv>');
    await sumidero.close();

    final bytesArchivo = await File(rutaXml).length();
    expect(bytesArchivo, greaterThan(10 * 1024 * 1024));

    db = await abrirBaseDatos(
      '${temporal.path}${Platform.pathSeparator}epg.db',
    );
    final baseRepositorio = RepositorioEpgSqlite(db!);
    final grabador = _RepositorioEpgGrabador(baseRepositorio);
    final importador = ImportadorEpg(grabador, tamanoLote: 500);

    final rssAntes = ProcessInfo.currentRss;
    var latidos = 0;
    final temporizador = Timer.periodic(const Duration(milliseconds: 1), (_) {
      latidos++;
    });
    final cronometro = Stopwatch()..start();
    final resultado = await importador.importarDesdeArchivo(rutaXml);
    cronometro.stop();
    temporizador.cancel();
    final rssDespues = ProcessInfo.currentRss;
    final deltaMb = (rssDespues - rssAntes) / (1024 * 1024);
    debugPrint(
      'EPG 50.000 programas (${(bytesArchivo / (1024 * 1024)).toStringAsFixed(1)} MB XML): '
      '${cronometro.elapsedMilliseconds} ms, '
      'RSS antes=${(rssAntes / (1024 * 1024)).toStringAsFixed(1)} MB, '
      'despues=${(rssDespues / (1024 * 1024)).toStringAsFixed(1)} MB, '
      'delta=${deltaMb.toStringAsFixed(1)} MB, '
      'lotes programas=${grabador.lotesProgramas.length}, '
      'latidos=$latidos',
    );

    expect(resultado.canalesGuardados, 1);
    expect(resultado.programasGuardados, 50000);
    expect(resultado.guiaTruncada, isFalse);
    expect(await baseRepositorio.contarProgramas(), 50000);
    expect(grabador.eliminarLlamadas, 1);
    expect(grabador.lotesCanales, everyElement(lessThanOrEqualTo(500)));
    expect(grabador.lotesProgramas, everyElement(lessThanOrEqualTo(500)));
    expect(grabador.lotesProgramas.fold<int>(0, (a, b) => a + b), 50000);
    expect(grabador.lotesProgramas.length, greaterThanOrEqualTo(100));
    expect(latidos, greaterThan(0));
    expect(cronometro.elapsed, lessThan(const Duration(seconds: 30)));
    expect(deltaMb, lessThan(150));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
