/// Contratos de los repositorios del dominio.
///
/// La capa de datos los implementa sobre SQLite; la interfaz y los lectores
/// dependen solo de estas interfaces.
library;

import 'modelos.dart';

/// Fuentes o listas de canales configuradas por el usuario.
abstract class RepositorioFuentes {
  /// Inserta una fuente nueva (id nulo) o actualiza la existente.
  Future<int> guardarFuente(Fuente fuente);

  Future<List<Fuente>> listarFuentes();

  Future<Fuente?> obtenerFuente(int id);

  /// Elimina la fuente y, en cascada, sus grupos, canales y favoritos.
  Future<void> eliminarFuente(int id);
}

/// Grupos y canales de las fuentes.
abstract class RepositorioCanales {
  /// Guarda los grupos en lote; `(fuente_id, nombre)` es unico.
  Future<void> guardarGrupos(List<Grupo> grupos);

  Future<List<Grupo>> listarGrupos(int fuenteId);

  /// Guarda los canales en lote dentro de una transaccion.
  Future<void> guardarCanales(List<Canal> canales);

  /// Lista canales de una fuente o grupo. Para listas grandes la interfaz
  /// debe usar consultas paginadas como [buscarCanales].
  Future<List<Canal>> listarCanales(int fuenteId, {int? grupoId});

  Future<List<Canal>> listarCanalesPorTvgId(String tvgId);

  /// Busca canales por texto normalizado (sin tildes y en minusculas).
  ///
  /// Todos los terminos de [consulta] deben aparecer en el nombre; se puede
  /// filtrar por fuente y grupo y paginar con [limite] y [desplazamiento].
  Future<List<Canal>> buscarCanales(
    String consulta, {
    int? fuenteId,
    int? grupoId,
    int limite = 50,
    int desplazamiento = 0,
  });

  Future<int> contarCanales(int fuenteId);
}

/// Guia EPG: canales de la guia y sus programas.
abstract class RepositorioEpg {
  /// Inserta o actualiza los canales EPG sin borrar sus programas.
  Future<void> guardarCanalesEpg(List<CanalEpg> canales);

  /// Guarda los programas en lote dentro de una transaccion.
  Future<void> guardarProgramas(List<Programa> programas);

  /// Programas de un canal que se solapan con el rango [desde, hasta).
  Future<List<Programa>> listarProgramas(
    String canalEpgId, {
    required DateTime desde,
    required DateTime hasta,
  });

  /// Programa en emisión en [ahora] (`inicio <= ahora < fin`), o nulo.
  Future<Programa?> obtenerProgramaActual(
    String canalEpgId, {
    required DateTime ahora,
  });

  /// Primer programa que empieza después de [ahora], o nulo.
  Future<Programa?> obtenerProgramaSiguiente(
    String canalEpgId, {
    required DateTime ahora,
  });

  /// Elimina todos los canales y programas de la guía activa.
  Future<void> eliminarGuiaEpg();

  Future<int> contarProgramas();
}

/// Favoritos del usuario sobre canales.
abstract class RepositorioFavoritos {
  Future<void> guardarFavorito(Favorito favorito);

  Future<void> eliminarFavorito(int canalId);

  Future<bool> esFavorito(int canalId);

  Future<List<Favorito>> listarFavoritos();
}

/// Ajustes locales en pares clave/valor.
abstract class RepositorioAjustes {
  Future<void> guardarAjuste(Ajuste ajuste);

  Future<String?> leerAjuste(String clave);

  Future<void> eliminarAjuste(String clave);

  Future<List<Ajuste>> listarAjustes();
}
