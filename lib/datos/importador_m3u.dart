import '../dominio/modelos.dart';
import '../dominio/repositorios.dart';
import 'descargador_m3u.dart';
import 'lector_m3u.dart';

/// Resumen de una importación M3U guardada en SQLite.
class ResultadoImportacionM3u {
  const ResultadoImportacionM3u({
    required this.fuenteId,
    this.xTvgUrl,
    required this.gruposGuardados,
    required this.canalesGuardados,
  });

  final int fuenteId;

  /// Valor de `x-tvg-url` de la cabecera, para la futura carga de EPG.
  final String? xTvgUrl;
  final int gruposGuardados;
  final int canalesGuardados;
}

/// Lee listas M3U en segundo plano y las guarda en SQLite por lotes.
///
/// Se espera que la fuente ya exista en la base local y que sea una
/// importación nueva (sin grupos previos con el mismo nombre en esa fuente).
class ImportadorM3u {
  const ImportadorM3u(this._canales);

  final RepositorioCanales _canales;

  /// Parsea [contenido] en un isolate y guarda sus grupos y canales.
  Future<ResultadoImportacionM3u> importarDesdeTexto(
    int fuenteId,
    String contenido,
  ) async {
    final lista = await parsearM3uEnAislado(contenido);
    final nombresGrupos = <String>{};
    for (final canal in lista.canales) {
      nombresGrupos.add(canal.grupo);
    }
    final grupos = [
      for (final nombre in nombresGrupos)
        Grupo(fuenteId: fuenteId, nombre: nombre),
    ];
    await _canales.guardarGrupos(grupos);

    final gruposGuardados = await _canales.listarGrupos(fuenteId);
    final idPorNombre = <String, int>{
      for (final grupo in gruposGuardados)
        if (grupo.id != null) grupo.nombre: grupo.id!,
    };
    final canales = [
      for (final canal in lista.canales)
        Canal(
          fuenteId: fuenteId,
          grupoId: idPorNombre[canal.grupo],
          nombre: canal.nombre,
          url: canal.url,
          tvgId: canal.tvgId,
          logo: canal.logo,
          httpReferrer: canal.httpReferrer,
          httpUserAgent: canal.httpUserAgent,
          idOrigen: canal.idOrigen,
        ),
    ];
    await _canales.guardarCanales(canales);

    return ResultadoImportacionM3u(
      fuenteId: fuenteId,
      xTvgUrl: lista.xTvgUrl,
      gruposGuardados: grupos.length,
      canalesGuardados: canales.length,
    );
  }

  /// Lee un archivo M3U local y lo importa.
  Future<ResultadoImportacionM3u> importarDesdeArchivo(
    int fuenteId,
    String ruta,
  ) async {
    final contenido = await leerArchivoM3u(ruta);
    return importarDesdeTexto(fuenteId, contenido);
  }

  /// Descarga una lista M3U por HTTP(S) y la importa.
  Future<ResultadoImportacionM3u> importarDesdeUrl(
    int fuenteId,
    Uri url, {
    Duration tiempoEspera = tiempoEsperaDescargaM3u,
  }) async {
    final contenido = await descargarM3u(url, tiempoEspera: tiempoEspera);
    return importarDesdeTexto(fuenteId, contenido);
  }
}
