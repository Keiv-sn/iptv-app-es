import 'dart:convert';
import 'dart:isolate';

/// Grupo por defecto cuando una entrada M3U no declara grupo.
const String grupoSinNombre = 'Sin grupo';

/// Canal leido de una lista M3U antes de asignarle fuente y grupo en SQLite.
///
/// No se define `toString` para evitar que la URL del stream, que puede
/// contener credenciales, termine en un registro o mensaje de error.
class CanalM3u {
  const CanalM3u({
    required this.nombre,
    required this.url,
    required this.grupo,
    this.tvgId,
    this.logo,
    this.httpReferrer,
    this.httpUserAgent,
    this.idOrigen,
  });

  final String nombre;
  final String url;

  /// Grupo resuelto; nunca esta vacio (si falta, vale [grupoSinNombre]).
  final String grupo;
  final String? tvgId;
  final String? logo;
  final String? httpReferrer;
  final String? httpUserAgent;

  /// Ordinal de la entrada `#EXTINF` en la lista, empezando en 1.
  final String? idOrigen;
}

/// Resultado de leer una lista M3U.
class ListaM3u {
  const ListaM3u({this.xTvgUrl, required this.canales});

  /// Valor de `x-tvg-url` de la cabecera `#EXTM3U`, si venia declarado.
  final String? xTvgUrl;
  final List<CanalM3u> canales;
}

/// Parsea una lista M3U de forma tolerante segun `docs/04-formatos-de-entrada.md`.
///
/// Acepta BOM, CRLF, lineas desconocidas y atributos con comas. Conserva la URL
/// del stream tal cual (solo recorta espacios exteriores de la linea).
ListaM3u parsearM3u(String contenido) {
  final lineas = const LineSplitter().convert(contenido);
  final canales = <CanalM3u>[];
  String? xTvgUrl;
  _PendienteM3u? pendiente;
  String? grupoExtgrpSiguiente;
  var ordinal = 0;

  for (final lineaCruda in lineas) {
    var linea = lineaCruda.trim();
    if (linea.startsWith('\uFEFF')) {
      linea = linea.substring(1).trimLeft();
    }
    if (linea.isEmpty) continue;

    if (linea.startsWith('#')) {
      final mayusculas = linea.toUpperCase();
      if (_esEtiqueta(mayusculas, '#EXTM3U')) {
        final atributos = _leerAtributos(linea.substring(7));
        final valor = _textoNoVacio(atributos['x-tvg-url']);
        if (valor != null) {
          xTvgUrl ??= valor;
        }
        continue;
      }
      if (_esEtiqueta(mayusculas, '#EXTINF')) {
        ordinal++;
        pendiente = _parsearExtinf(linea, ordinal);
        pendiente.grupoExtgrp = grupoExtgrpSiguiente;
        grupoExtgrpSiguiente = null;
        continue;
      }
      if (_esEtiqueta(mayusculas, '#EXTGRP')) {
        final valor = _textoNoVacio(_valorTrasDosPuntos(linea, 7));
        if (pendiente != null) {
          pendiente.grupoExtgrp = valor;
        } else {
          grupoExtgrpSiguiente = valor;
        }
        continue;
      }
      if (_esEtiqueta(mayusculas, '#EXTVLCOPT')) {
        if (pendiente != null) {
          final opcion = _valorTrasDosPuntos(linea, 10);
          final separador = opcion.indexOf('=');
          if (separador > 0) {
            final clave = opcion.substring(0, separador).trim().toLowerCase();
            final valor = opcion.substring(separador + 1).trim();
            if (valor.isNotEmpty) {
              if (clave == 'http-referrer') {
                pendiente.httpReferrerVlc = valor;
              } else if (clave == 'http-user-agent') {
                pendiente.httpUserAgentVlc = valor;
              }
            }
          }
        }
        continue;
      }
      // #KODIPROP y cualquier otra linea que empiece por # se ignoran.
      continue;
    }

    if (pendiente == null) continue;
    canales.add(pendiente.aCanal(linea));
    pendiente = null;
  }

  return ListaM3u(xTvgUrl: xTvgUrl, canales: canales);
}

/// Parsea en un isolate aparte para no bloquear el hilo principal.
Future<ListaM3u> parsearM3uEnAislado(String contenido) {
  return Isolate.run(() => parsearM3u(contenido));
}

_PendienteM3u _parsearExtinf(String linea, int ordinal) {
  final cuerpo = linea.length > 7 && linea[7] == ':' ? linea.substring(8) : '';
  final separador = _primerComaLibre(cuerpo);
  final parteAtributos = separador >= 0
      ? cuerpo.substring(0, separador)
      : cuerpo;
  final nombre = separador >= 0 ? cuerpo.substring(separador + 1).trim() : '';
  final atributos = _leerAtributos(parteAtributos);
  return _PendienteM3u(
    nombre: nombre,
    grupoTitle: atributos['group-title'],
    tvgId: _textoNoVacio(atributos['tvg-id']),
    logo: _textoNoVacio(atributos['tvg-logo']),
    httpReferrerAttr: _textoNoVacio(atributos['http-referrer']),
    httpUserAgentAttr: _textoNoVacio(atributos['http-user-agent']),
    idOrigen: ordinal.toString(),
  );
}

Map<String, String> _leerAtributos(String texto) {
  final atributos = <String, String>{};
  final patron = RegExp(r'([A-Za-z0-9_-]+)=(?:"([^"]*)"|([^\s]+))');
  for (final coincidencia in patron.allMatches(texto)) {
    final clave = coincidencia.group(1)!.toLowerCase();
    final valor = coincidencia.group(2) ?? coincidencia.group(3) ?? '';
    atributos[clave] = valor;
  }
  return atributos;
}

int _primerComaLibre(String texto) {
  var entreComillas = false;
  for (var i = 0; i < texto.length; i++) {
    final caracter = texto[i];
    if (caracter == '"') {
      entreComillas = !entreComillas;
    } else if (caracter == ',' && !entreComillas) {
      return i;
    }
  }
  return -1;
}

bool _esEtiqueta(String lineaMayusculas, String etiqueta) {
  if (!lineaMayusculas.startsWith(etiqueta)) return false;
  if (lineaMayusculas.length == etiqueta.length) return true;
  final siguiente = lineaMayusculas[etiqueta.length];
  return siguiente == ':' || siguiente == ' ' || siguiente == '\t';
}

String _valorTrasDosPuntos(String linea, int longitudEtiqueta) {
  final dosPuntos = linea.indexOf(':', longitudEtiqueta);
  if (dosPuntos < 0) return '';
  return linea.substring(dosPuntos + 1).trim();
}

String? _textoNoVacio(String? valor) {
  if (valor == null || valor.isEmpty) return null;
  return valor;
}

class _PendienteM3u {
  _PendienteM3u({
    required this.nombre,
    required this.grupoTitle,
    required this.tvgId,
    required this.logo,
    required this.httpReferrerAttr,
    required this.httpUserAgentAttr,
    required this.idOrigen,
  });

  final String nombre;
  final String? grupoTitle;
  final String? tvgId;
  final String? logo;
  final String? httpReferrerAttr;
  final String? httpUserAgentAttr;
  final String idOrigen;

  String? grupoExtgrp;
  String? httpReferrerVlc;
  String? httpUserAgentVlc;

  CanalM3u aCanal(String url) {
    return CanalM3u(
      nombre: nombre,
      url: url,
      grupo: _resolverGrupo(),
      tvgId: tvgId,
      logo: logo,
      httpReferrer: httpReferrerVlc ?? httpReferrerAttr,
      httpUserAgent: httpUserAgentVlc ?? httpUserAgentAttr,
      idOrigen: idOrigen,
    );
  }

  String _resolverGrupo() {
    final titulo = grupoTitle;
    if (titulo != null) {
      for (final segmento in titulo.split(';')) {
        final limpio = segmento.trim();
        if (limpio.isNotEmpty) return limpio;
      }
    }
    return _textoNoVacio(grupoExtgrp) ?? grupoSinNombre;
  }
}
