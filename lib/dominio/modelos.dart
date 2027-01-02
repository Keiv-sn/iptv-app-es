/// Modelos puros del dominio de iptv-app.
///
/// No dependen de Flutter ni de SQLite: son valores que viajan entre la
/// interfaz, los lectores de listas y la capa de datos.
library;

/// Tipo de fuente de canales que el usuario puede agregar.
enum TipoFuente {
  /// Lista M3U descargada desde una URL.
  m3uUrl,

  /// Lista M3U guardada en un archivo local.
  m3uArchivo,

  /// Cuenta Xtream Codes con servidor, usuario y clave.
  xtream,
}

/// Fuente o lista de canales (M3U por URL, M3U por archivo o Xtream).
class Fuente {
  const Fuente({
    this.id,
    required this.nombre,
    required this.tipo,
    this.url,
    this.servidor,
    this.usuario,
    this.clave,
  });

  /// Identificador estable asignado por la base de datos.
  final int? id;
  final String nombre;
  final TipoFuente tipo;

  /// URL de la lista M3U o ruta del archivo local, según [tipo].
  final String? url;

  /// Servidor Xtream (URL base con puerto, si corresponde).
  final String? servidor;

  /// Usuario Xtream. Dato sensible: nunca se registra en logs.
  final String? usuario;

  /// Clave Xtream. Dato sensible: nunca se registra en logs.
  final String? clave;

  @override
  bool operator ==(Object other) {
    return other is Fuente &&
        other.id == id &&
        other.nombre == nombre &&
        other.tipo == tipo &&
        other.url == url &&
        other.servidor == servidor &&
        other.usuario == usuario &&
        other.clave == clave;
  }

  @override
  int get hashCode =>
      Object.hash(id, nombre, tipo, url, servidor, usuario, clave);
}

/// Grupo o categoría de canales dentro de una fuente.
class Grupo {
  const Grupo({this.id, required this.fuenteId, required this.nombre});

  final int? id;
  final int fuenteId;
  final String nombre;

  @override
  bool operator ==(Object other) {
    return other is Grupo &&
        other.id == id &&
        other.fuenteId == fuenteId &&
        other.nombre == nombre;
  }

  @override
  int get hashCode => Object.hash(id, fuenteId, nombre);
}

/// Canal en vivo perteneciente a una fuente y, opcionalmente, a un grupo.
class Canal {
  const Canal({
    this.id,
    required this.fuenteId,
    this.grupoId,
    required this.nombre,
    required this.url,
    this.tvgId,
    this.logo,
    this.httpReferrer,
    this.httpUserAgent,
    this.idOrigen,
  });

  final int? id;
  final int fuenteId;
  final int? grupoId;
  final String nombre;

  /// URL del stream. Puede contener credenciales: nunca se registra en logs.
  final String url;
  final String? tvgId;
  final String? logo;

  /// Cabecera HTTP `http-referrer` definida por el stream (`#EXTVLCOPT`).
  final String? httpReferrer;

  /// Cabecera HTTP `http-user-agent` definida por el stream (`#EXTVLCOPT`).
  final String? httpUserAgent;

  /// Identificador del canal en la fuente original (por ejemplo el stream id
  /// de Xtream o el índice en la lista M3U).
  final String? idOrigen;

  @override
  bool operator ==(Object other) {
    return other is Canal &&
        other.id == id &&
        other.fuenteId == fuenteId &&
        other.grupoId == grupoId &&
        other.nombre == nombre &&
        other.url == url &&
        other.tvgId == tvgId &&
        other.logo == logo &&
        other.httpReferrer == httpReferrer &&
        other.httpUserAgent == httpUserAgent &&
        other.idOrigen == idOrigen;
  }

  @override
  int get hashCode => Object.hash(
    id,
    fuenteId,
    grupoId,
    nombre,
    url,
    tvgId,
    logo,
    httpReferrer,
    httpUserAgent,
    idOrigen,
  );
}

/// Canal declarado en la guía EPG (XMLTV), identificado por su `tvg-id`.
class CanalEpg {
  const CanalEpg({required this.id, required this.nombre, this.icono});

  /// Identificador del canal en la guía (`channel id` de XMLTV).
  final String id;
  final String nombre;
  final String? icono;

  @override
  bool operator ==(Object other) {
    return other is CanalEpg &&
        other.id == id &&
        other.nombre == nombre &&
        other.icono == icono;
  }

  @override
  int get hashCode => Object.hash(id, nombre, icono);
}

/// Programa de la guía EPG con inicio y fin en UTC.
class Programa {
  const Programa({
    this.id,
    required this.canalEpgId,
    required this.titulo,
    this.descripcion,
    required this.inicio,
    required this.fin,
  });

  final int? id;
  final String canalEpgId;
  final String titulo;
  final String? descripcion;
  final DateTime inicio;
  final DateTime fin;

  @override
  bool operator ==(Object other) {
    return other is Programa &&
        other.id == id &&
        other.canalEpgId == canalEpgId &&
        other.titulo == titulo &&
        other.descripcion == descripcion &&
        other.inicio == inicio &&
        other.fin == fin;
  }

  @override
  int get hashCode =>
      Object.hash(id, canalEpgId, titulo, descripcion, inicio, fin);
}

/// Programación actual y siguiente de un canal en la guía EPG.
class ProgramacionEpg {
  const ProgramacionEpg({this.actual, this.siguiente});

  /// Programa en emisión en el instante consultado, si existe.
  final Programa? actual;

  /// Primer programa que empieza después del instante consultado, si existe.
  final Programa? siguiente;

  @override
  bool operator ==(Object other) {
    return other is ProgramacionEpg &&
        other.actual == actual &&
        other.siguiente == siguiente;
  }

  @override
  int get hashCode => Object.hash(actual, siguiente);
}

/// Marca de favorito sobre un canal, con la fecha en que se agendó.
class Favorito {
  const Favorito({required this.canalId, required this.fechaAlta});

  final int canalId;
  final DateTime fechaAlta;

  @override
  bool operator ==(Object other) {
    return other is Favorito &&
        other.canalId == canalId &&
        other.fechaAlta == fechaAlta;
  }

  @override
  int get hashCode => Object.hash(canalId, fechaAlta);
}

/// Par clave/valor de configuración local de la aplicación.
class Ajuste {
  const Ajuste({required this.clave, required this.valor});

  final String clave;
  final String valor;

  @override
  bool operator ==(Object other) {
    return other is Ajuste && other.clave == clave && other.valor == valor;
  }

  @override
  int get hashCode => Object.hash(clave, valor);
}
