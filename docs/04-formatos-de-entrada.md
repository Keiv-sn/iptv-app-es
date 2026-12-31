# 04 · Formatos de entrada (M3U, EPG y Xtream)

> Fuente de verdad de los formatos. Fijada en F0-02 (2026-12-30) con datos públicos reales de iptv-org y el EPG declarado en la lista en español. Lo no verificado está marcado; los ejemplos de líneas son ficticios (dominios `.invalid`, misma forma que los datos observados).

## Listas M3U (verificado 2026-12-30)

Fuente: iptv-org (`https://iptv-org.github.io/iptv/`), pública, sin credenciales y con CORS `*` en listas y API. Se analizaron dos listas:

| Dato | `countries/cl.m3u` | `languages/spa.m3u` |
|---|---|---|
| Canales (`#EXTINF`) | 224 | 2.445 |
| Tamaño | 45 KB | 528 KB |
| Grupos distintos | 24 (General 76, Undefined 39, Music 24, Entertainment 14, News 14…) | 77 (General 939, Undefined 237, Religious 189, Music 185…) |
| Hosts distintos | 90 | 864 |
| Extensiones de URL | 221 `.m3u8`, 3 sin extensión | 2.403 `.m3u8`, 26 sin extensión, 6 `.php`, 3 `.flv`, 3 `.mpd`, 1 `.mp4`, 3 URLs que son solo dominio `*.workers.dev` sin ruta |
| Esquema | 184 https, 40 http | 1.990 https, 455 http |
| Cabeceras por stream | 1 `http-user-agent`, 2 `http-referrer` (+3 `#EXTVLCOPT`) | 51 `http-user-agent`, 69 `http-referrer` (+120 `#EXTVLCOPT`) |
| Cabecera del archivo | `#EXTM3U` | `#EXTM3U x-tvg-url="https://epg.kanya.io/us/guide.xml.gz"` |
| Duplicados de URL o `tvg-id` | 0 | 0 |

- Atributos de `#EXTINF` observados: `tvg-id` (formato `Canal.pais@Feed`, por ejemplo `13C.cl@SD`), `tvg-logo` (URL de imagen) y `group-title` (categoría; puede traer `;`, por ejemplo `Animation;Kids`). El nombre va tras la coma, con calidad entre paréntesis y marcas como `[Not 24/7]`.
- Cabeceras por stream: `http-referrer` y `http-user-agent` pueden venir como atributo de `#EXTINF` o como línea `#EXTVLCOPT:clave=valor` antes de la URL. El lector debe guardarlas y pasarlas al reproductor.
- Reglas para el lector M3U: aceptar `#EXTM3U` con o sin atributos; ignorar líneas desconocidas; asociar a cada `#EXTINF` la primera línea que no empiece por `#`; descartar entradas sin URL; no exigir extensión `.m3u8`; si `group-title` trae `;`, tomar el primer segmento no vacío; si falta `group-title`, usar `#EXTGRP`; conservar el nombre tal cual; conservar la URL tal cual (puede traer credenciales; nunca se escribe en registros ni errores); grupo vacío se guarda como "Sin grupo".
- Muestra de los 10 primeros streams de `cl.m3u` (medición 2026-12-30, dato volátil): 10/10 responden 200; CORS en 9/10 en la primera medición y 10/10 en la segunda, minutos después; 9/10 son HLS master con H.264 (`avc1.*`) y AAC (`mp4a.40.2`), resoluciones de 240p a 1080p.
- Ejemplo ficticio de entrada M3U:
  ```
  #EXTM3U x-tvg-url="https://epg.ejemplo.invalid/guia.xml.gz"
  #EXTINF:-1 tvg-id="CanalEjemplo.cl@SD" tvg-logo="https://logos.ejemplo.invalid/canal.png" group-title="General",Canal Ejemplo (1080p)
  #EXTVLCOPT:http-referrer=https://sitio.ejemplo.invalid/
  https://stream.ejemplo.invalid/live/canal/master.m3u8
  ```

## EPG (verificado 2026-12-30)

- `x-tvg-url` de `spa.m3u`: `https://epg.kanya.io/us/guide.xml.gz` → gzip de 4,7 MB, XML de 39,1 MB, 1.401 canales, 63.027 programas, del 2026-12-29 17:00 UTC al 2027-01-04 23:30 UTC. Fechas `AAAAMMDDhhmmss +0000`. Sin CORS.
- Mapeo por `tvg-id` exacto: `cl.m3u` 0 de 224 con guía; `spa.m3u` 43 de 2.445 (1 %). Esa guía es sobre todo de Estados Unidos y no cubre canales chilenos.
- API de iptv-org: `guides.json` (25,9 MB, CORS `*`) trae 181.158 entradas `{channel, feed, site, site_id, site_name, lang, sources}`; 56 entradas (35 canales distintos) tienen `channel` terminado en `.cl` (criterio: sufijo `.cl`). El XML hospedado por sitio no se localizó (el patrón probado dio 404): por verificar.
- Reglas para el lector EPG: aceptar XMLTV por URL o archivo, con o sin gzip; convertir las fechas con offset a hora local; mapear por `tvg-id` exacto; canal sin guía se muestra como "Sin programación"; no cargar el XML completo en memoria (39 MB): parsear en streaming hacia SQLite.
- Ejemplo ficticio de entrada EPG:
  ```
  <channel id="CanalEjemplo.cl@SD"><display-name>Canal Ejemplo</display-name></channel>
  <programme start="20261230120000 +0000" stop="20261230130000 +0000" channel="CanalEjemplo.cl@SD"><title>Programa de ejemplo</title></programme>
  ```

## Xtream Codes (no verificado)

No hay cuenta Xtream real todavía, así que no se inventan formatos. Por verificar en F1-03 con una cuenta del humano: `player_api.php` (autenticación, `get_live_categories`, `get_live_streams`), URLs de reproducción y límites del proveedor.

## Consecuencias para el diseño

- M3U: lector tolerante con metadatos por entrada, cabeceras por stream y detección del formato por URL (HLS, DASH, FLV); no filtrar por extensión.
- EPG: función genérica para cualquier XMLTV; la cobertura depende de la fuente que cargue el usuario. El EPG de kanya no cubre las listas chilenas.
- Rendimiento: `cl.m3u` (224 canales) para pruebas rápidas; `spa.m3u` (2.445) y una lista sintética de 10.000 para los umbrales; el EPG de 39 MB obliga a parseo en streaming.
- iptv-org es la fuente de desarrollo y pruebas (pública, sin credenciales, CORS `*`); las listas reales del usuario siguen siendo sensibles (regla 10 de `AGENTS.md`).
- Las listas públicas no traen credenciales en la URL, `#EXTGRP` ni `#KODIPROP`; esos huecos y Xtream se cubren con pruebas sintéticas en F1-02 y F1-03, y las listas o cuentas reales del humano se probarán en local cuando existan.
