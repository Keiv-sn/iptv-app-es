import '../dominio/modelos.dart';
import '../dominio/repositorios.dart';

/// Consulta la programación actual y siguiente por `tvg-id` exacto.
class ConsultorEpg {
  const ConsultorEpg(this._repositorio);

  final RepositorioEpg _repositorio;

  /// Devuelve la programación de [tvgId] en [ahora] (UTC si se omite).
  ///
  /// Si no hay coincidencia exacta con la guía, ambos campos quedan nulos.
  Future<ProgramacionEpg> obtenerProgramacion(
    String tvgId, {
    DateTime? ahora,
  }) async {
    final instante = (ahora ?? DateTime.now()).toUtc();
    final actual = await _repositorio.obtenerProgramaActual(
      tvgId,
      ahora: instante,
    );
    final siguiente = await _repositorio.obtenerProgramaSiguiente(
      tvgId,
      ahora: instante,
    );
    return ProgramacionEpg(actual: actual, siguiente: siguiente);
  }
}
