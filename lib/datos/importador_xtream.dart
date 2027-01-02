import '../dominio/modelos.dart';
import '../dominio/repositorios.dart';
import 'cliente_xtream.dart';

/// Resumen de una importacion Xtream en vivo guardada en SQLite.
class ResultadoImportacionXtream {
  const ResultadoImportacionXtream({
    required this.fuenteId,
    required this.gruposGuardados,
    required this.canalesGuardados,
  });

  final int fuenteId;
  final int gruposGuardados;
  final int canalesGuardados;
}

/// Descarga categorias y canales en vivo de una fuente Xtream y los guarda
/// por lotes en SQLite.
///
/// Se espera que la fuente ya exista en la base local y que sea una
/// importacion nueva. La reimportacion y la atomicidad conjunta de grupos y
/// canales se resolveran al gestionar listas (F3-01).
class ImportadorXtream {
  const ImportadorXtream(this._fuentes, this._canales);

  final RepositorioFuentes _fuentes;
  final RepositorioCanales _canales;

  /// Autentica, descarga categorias y canales en vivo y los guarda.
  Future<ResultadoImportacionXtream> importarEnVivo(
    int fuenteId, {
    String? extension,
    Duration tiempoEspera = tiempoEsperaXtream,
  }) async {
    final fuente = await _fuentes.obtenerFuente(fuenteId);
    if (fuente == null) {
      throw const ErrorXtream('No se encontró la fuente Xtream indicada.');
    }
    if (fuente.tipo != TipoFuente.xtream) {
      throw const ErrorXtream('La fuente indicada no es de tipo Xtream Codes.');
    }
    final config = ConfigXtream.desdeFuente(
      fuente,
      extension: extension,
      tiempoEspera: tiempoEspera,
    );
    final cliente = ClienteXtream(config);
    await cliente.autenticar();
    final categorias = await cliente.obtenerCategoriasEnVivo();
    final canalesXtream = await cliente.obtenerCanalesEnVivo();

    final nombrePorIdCategoria = <String, String>{};
    final nombresGrupos = <String>[];
    final nombresVistos = <String>{};
    for (final categoria in categorias) {
      nombrePorIdCategoria[categoria.idOrigen] = categoria.nombre;
      if (nombresVistos.add(categoria.nombre)) {
        nombresGrupos.add(categoria.nombre);
      }
    }

    const nombreSinGrupo = 'Sin grupo';
    var necesitaSinGrupo = false;
    for (final canal in canalesXtream) {
      final idCategoria = canal.idCategoria;
      final nombreGrupo = idCategoria == null
          ? null
          : nombrePorIdCategoria[idCategoria];
      if (nombreGrupo == null) {
        necesitaSinGrupo = true;
      }
    }
    if (necesitaSinGrupo && nombresVistos.add(nombreSinGrupo)) {
      nombresGrupos.add(nombreSinGrupo);
    }

    final grupos = <Grupo>[
      for (final nombre in nombresGrupos)
        Grupo(fuenteId: fuenteId, nombre: nombre),
    ];
    await _canales.guardarGrupos(grupos);

    final gruposGuardados = await _canales.listarGrupos(fuenteId);
    final idPorNombreGrupo = <String, int>{
      for (final grupo in gruposGuardados)
        if (grupo.id != null) grupo.nombre: grupo.id!,
    };

    final canales = <Canal>[];
    for (final canal in canalesXtream) {
      final idCategoria = canal.idCategoria;
      final nombreGrupo = idCategoria == null
          ? nombreSinGrupo
          : (nombrePorIdCategoria[idCategoria] ?? nombreSinGrupo);
      final url = cliente.construirUrlEnVivo(canal.idOrigen).toString();
      canales.add(
        Canal(
          fuenteId: fuenteId,
          grupoId: idPorNombreGrupo[nombreGrupo],
          nombre: canal.nombre,
          url: url,
          tvgId: canal.tvgId,
          logo: canal.logo,
          idOrigen: canal.idOrigen,
        ),
      );
    }
    await _canales.guardarCanales(canales);

    return ResultadoImportacionXtream(
      fuenteId: fuenteId,
      gruposGuardados: grupos.length,
      canalesGuardados: canales.length,
    );
  }
}
