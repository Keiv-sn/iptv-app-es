import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/dominio/modelos.dart';

void main() {
  test('Fuente guarda tipo, url y credenciales opcionales', () {
    const fuente = Fuente(
      id: 1,
      nombre: 'Lista Chile',
      tipo: TipoFuente.m3uUrl,
      url: 'https://ejemplo.invalid/lista.m3u',
    );
    const xtream = Fuente(
      id: 2,
      nombre: 'Proveedor',
      tipo: TipoFuente.xtream,
      servidor: 'http://servidor.ejemplo.invalid:8080',
      usuario: 'usuario-ficticio',
      clave: 'clave-ficticia',
    );

    expect(fuente.tipo, TipoFuente.m3uUrl);
    expect(fuente.url, 'https://ejemplo.invalid/lista.m3u');
    expect(fuente.usuario, isNull);
    expect(xtream.tipo, TipoFuente.xtream);
    expect(xtream.servidor, 'http://servidor.ejemplo.invalid:8080');
    expect(xtream.usuario, 'usuario-ficticio');
    expect(xtream.clave, 'clave-ficticia');
    expect(
      fuente,
      const Fuente(
        id: 1,
        nombre: 'Lista Chile',
        tipo: TipoFuente.m3uUrl,
        url: 'https://ejemplo.invalid/lista.m3u',
      ),
    );
    expect(fuente == xtream, isFalse);
  });

  test('Canal conserva cabeceras por stream e id de origen', () {
    const canal = Canal(
      fuenteId: 1,
      grupoId: 3,
      nombre: 'Canal Ejemplo (1080p)',
      url: 'https://stream.ejemplo.invalid/live/canal/master.m3u8',
      tvgId: 'CanalEjemplo.cl@SD',
      logo: 'https://logos.ejemplo.invalid/canal.png',
      httpReferrer: 'https://sitio.ejemplo.invalid/',
      httpUserAgent: 'AgenteFicticio/1.0',
      idOrigen: '12',
    );

    expect(canal.fuenteId, 1);
    expect(canal.grupoId, 3);
    expect(canal.tvgId, 'CanalEjemplo.cl@SD');
    expect(canal.httpReferrer, 'https://sitio.ejemplo.invalid/');
    expect(canal.httpUserAgent, 'AgenteFicticio/1.0');
    expect(canal.idOrigen, '12');
  });

  test('Programa usa instantes UTC y Favorito fecha de alta', () {
    final inicio = DateTime.utc(2026, 12, 30, 12);
    final fin = DateTime.utc(2026, 12, 30, 13);
    final programa = Programa(
      canalEpgId: 'CanalEjemplo.cl@SD',
      titulo: 'Programa de ejemplo',
      descripcion: 'Descripcion ficticia',
      inicio: inicio,
      fin: fin,
    );
    final favorito = Favorito(canalId: 7, fechaAlta: inicio);

    expect(programa.inicio.isUtc, isTrue);
    expect(programa.fin.difference(programa.inicio), const Duration(hours: 1));
    expect(favorito.canalId, 7);
    expect(favorito.fechaAlta, inicio);
  });

  test('Grupo, CanalEpg y Ajuste comparan por valor', () {
    expect(
      const Grupo(id: 1, fuenteId: 2, nombre: 'General'),
      const Grupo(id: 1, fuenteId: 2, nombre: 'General'),
    );
    expect(
      const CanalEpg(id: 'Canal.cl@SD', nombre: 'Canal', icono: 'logo.png'),
      const CanalEpg(id: 'Canal.cl@SD', nombre: 'Canal', icono: 'logo.png'),
    );
    expect(
      const Ajuste(clave: 'tema', valor: 'oscuro'),
      const Ajuste(clave: 'tema', valor: 'oscuro'),
    );
  });
}
