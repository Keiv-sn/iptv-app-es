import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_app/datos/lector_m3u.dart';

void main() {
  group('parsearM3u', () {
    test('lee cabecera con x-tvg-url, BOM y CRLF', () {
      const contenido =
          '\uFEFF#EXTM3U x-tvg-name="Guia" '
          'x-tvg-url="https://epg.ejemplo.invalid/guia.xml.gz"\r\n'
          '#EXTINF:-1 tvg-id="CanalEjemplo.cl@SD" '
          'tvg-logo="https://logos.ejemplo.invalid/canal.png" '
          'group-title="General",Canal Ejemplo (1080p)\r\n'
          'https://stream.ejemplo.invalid/live/canal/master.m3u8\r\n';

      final lista = parsearM3u(contenido);

      expect(lista.xTvgUrl, 'https://epg.ejemplo.invalid/guia.xml.gz');
      expect(lista.canales, hasLength(1));
      final canal = lista.canales.single;
      expect(canal.nombre, 'Canal Ejemplo (1080p)');
      expect(
        canal.url,
        'https://stream.ejemplo.invalid/live/canal/master.m3u8',
      );
      expect(canal.grupo, 'General');
      expect(canal.tvgId, 'CanalEjemplo.cl@SD');
      expect(canal.logo, 'https://logos.ejemplo.invalid/canal.png');
      expect(canal.httpReferrer, isNull);
      expect(canal.httpUserAgent, isNull);
      expect(canal.idOrigen, '1');
    });

    test('acepta lista sin cabecera y cabecera sin atributos', () {
      final sinCabecera = parsearM3u(
        '#EXTINF:-1,Canal\nhttps://stream.ejemplo.invalid/a\n',
      );
      expect(sinCabecera.xTvgUrl, isNull);
      expect(sinCabecera.canales.single.nombre, 'Canal');

      final sinAtributos = parsearM3u('#EXTM3U\n');
      expect(sinAtributos.xTvgUrl, isNull);
      expect(sinAtributos.canales, isEmpty);
    });

    test('tolera comas dentro de atributos y en el nombre', () {
      const contenido =
          '#EXTM3U\n'
          '#EXTINF:-1 tvg-id="Canal, Uno" '
          'tvg-logo="https://logos.ejemplo.invalid/a,b.png" '
          'group-title="Noticias, Deportes",'
          'Canal, con coma [Not 24/7]\n'
          'https://stream.ejemplo.invalid/live/canal\n';

      final canal = parsearM3u(contenido).canales.single;

      expect(canal.tvgId, 'Canal, Uno');
      expect(canal.logo, 'https://logos.ejemplo.invalid/a,b.png');
      expect(canal.grupo, 'Noticias, Deportes');
      expect(canal.nombre, 'Canal, con coma [Not 24/7]');
    });

    test('elige el primer segmento no vacio de group-title con ;', () {
      const contenido =
          '#EXTM3U\n'
          '#EXTINF:-1 group-title="; Kids ; Animation",Canal uno\n'
          'https://stream.ejemplo.invalid/uno\n'
          '#EXTINF:-1 group-title="Noticias; Deportes",Canal dos\n'
          'https://stream.ejemplo.invalid/dos\n'
          '#EXTINF:-1 group-title="; ;",Canal tres\n'
          '#EXTGRP:Respaldo\n'
          'https://stream.ejemplo.invalid/tres\n'
          '#EXTINF:-1 group-title="",Canal cuatro\n'
          '#EXTGRP: Respaldo dos\n'
          'https://stream.ejemplo.invalid/cuatro\n'
          '#EXTGRP:Respaldo tres\n'
          '#EXTINF:-1,Canal cinco\n'
          'https://stream.ejemplo.invalid/cinco\n'
          '#EXTINF:-1 group-title="General",Canal seis\n'
          '#EXTGRP:Ignorado\n'
          'https://stream.ejemplo.invalid/seis\n'
          '#EXTINF:-1,Canal siete\n'
          'https://stream.ejemplo.invalid/siete\n';

      final canales = parsearM3u(contenido).canales;

      expect(canales.map((canal) => canal.grupo), [
        'Kids',
        'Noticias',
        'Respaldo',
        'Respaldo dos',
        'Respaldo tres',
        'General',
        'Sin grupo',
      ]);
    });

    test('guarda cabeceras por atributo y EXTVLCOPT con prioridad de VLC', () {
      const contenido =
          '#EXTM3U\n'
          '#EXTINF:-1 http-referrer="https://referrer.ejemplo.invalid/attr" '
          'http-user-agent="AgenteAttr/1.0" group-title="General",'
          'Canal atributo\n'
          'https://stream.ejemplo.invalid/atributo\n'
          '#EXTINF:-1 http-referrer="https://referrer.ejemplo.invalid/attr" '
          'http-user-agent="AgenteAttr/1.0",Canal opciones\n'
          '#EXTVLCOPT:http-referrer=https://referrer.ejemplo.invalid/vlc\n'
          '#EXTVLCOPT:http-user-agent=Agente VLC/2.0\n'
          '#EXTVLCOPT:network-caching=1000\n'
          'https://stream.ejemplo.invalid/vlc\n'
          '#EXTINF:-1 http-referrer="" http-user-agent="",Canal vacio\n'
          '#EXTVLCOPT:http-referrer=\n'
          'https://stream.ejemplo.invalid/vacio\n'
          '#EXTINF:-1,Canal siguiente\n'
          'https://stream.ejemplo.invalid/siguiente\n';

      final canales = parsearM3u(contenido).canales;

      expect(canales[0].httpReferrer, 'https://referrer.ejemplo.invalid/attr');
      expect(canales[0].httpUserAgent, 'AgenteAttr/1.0');
      expect(canales[1].httpReferrer, 'https://referrer.ejemplo.invalid/vlc');
      expect(canales[1].httpUserAgent, 'Agente VLC/2.0');
      expect(canales[2].httpReferrer, isNull);
      expect(canales[2].httpUserAgent, isNull);
      expect(canales[3].httpReferrer, isNull);
      expect(canales[3].httpUserAgent, isNull);
    });

    test(
      'ignora KODIPROP, lineas desconocidas y descarta entradas sin URL',
      () {
        const contenido =
            '#EXTM3U\n'
            'https://stream.ejemplo.invalid/huerfana\n'
            '#EXTINF:-1 tvg-id="Canal.cl" group-title="General",'
            'Canal con basura\n'
            '#KODIPROP:inputstream.adaptive.manifest_type=mpd\n'
            '#EXTVLCOPT:network-caching=500\n'
            '# linea desconocida\n'
            '#EXT-X-PROGRAM-DATE-TIME:2026-12-30T12:00:00Z\n'
            'https://stream.ejemplo.invalid/live/canal.mpd\n'
            '#EXTINF:-1,Entrada sin url\n'
            '#EXTINF:-1,Otra entrada sin url\n'
            '#EXTINF:-1,Entrada final\n'
            'https://stream.ejemplo.invalid/live/final\n'
            '#EXTINF:-1,Entrada colgada al final\n';

        final canales = parsearM3u(contenido).canales;

        expect(canales, hasLength(2));
        expect(canales[0].nombre, 'Canal con basura');
        expect(canales[0].url, 'https://stream.ejemplo.invalid/live/canal.mpd');
        expect(canales[0].idOrigen, '1');
        expect(canales[1].nombre, 'Entrada final');
        expect(canales[1].url, 'https://stream.ejemplo.invalid/live/final');
        expect(canales[1].idOrigen, '4');
      },
    );

    test('conserva URLs tal cual, con credenciales y sin extension', () {
      const urlCredenciales =
          'http://usuario-ficticio:clave-ficticia@stream.ejemplo.invalid:8080/'
          'live/canal.php?token=abc%20def&calidad=alta';
      const urlSinExtension = 'https://stream.ejemplo.invalid/live/canal';
      const urlMpd = 'https://stream.ejemplo.invalid/live/manifiesto.mpd';
      const urlFlv = 'http://stream.ejemplo.invalid/live/canal.flv';
      const contenido =
          '#EXTM3U\n'
          '#EXTINF:-1,Canal credenciales\n'
          '$urlCredenciales\n'
          '#EXTINF:-1,Canal sin extension\n'
          '  $urlSinExtension  \n'
          '#EXTINF:-1,Canal mpd\n'
          '$urlMpd\n'
          '#EXTINF:-1,Canal flv\n'
          '$urlFlv\n';

      final canales = parsearM3u(contenido).canales;

      expect(canales.map((canal) => canal.url), [
        urlCredenciales,
        urlSinExtension,
        urlMpd,
        urlFlv,
      ]);
    });

    test('conserva duplicados con su ordinal', () {
      const contenido =
          '#EXTM3U\n'
          '#EXTINF:-1 tvg-id="Duplicado.cl" group-title="General",'
          'Canal repetido\n'
          'https://stream.ejemplo.invalid/live/repetido\n'
          '#EXTINF:-1 tvg-id="Duplicado.cl" group-title="General",'
          'Canal repetido\n'
          'https://stream.ejemplo.invalid/live/repetido\n';

      final canales = parsearM3u(contenido).canales;

      expect(canales, hasLength(2));
      expect(
        canales.map((canal) => canal.url),
        everyElement('https://stream.ejemplo.invalid/live/repetido'),
      );
      expect(canales.map((canal) => canal.idOrigen), ['1', '2']);
    });

    test('convierte atributos vacios en nulos y conserva reemplazo UTF-8', () {
      const contenido =
          '#EXTM3U\n'
          '#EXTINF:-1 tvg-id="" tvg-logo="" group-title="",Canal \uFFFD\n'
          'https://stream.ejemplo.invalid/live/reemplazo\n';

      final canal = parsearM3u(contenido).canales.single;

      expect(canal.nombre, 'Canal \uFFFD');
      expect(canal.tvgId, isNull);
      expect(canal.logo, isNull);
      expect(canal.grupo, 'Sin grupo');
    });
  });
}
