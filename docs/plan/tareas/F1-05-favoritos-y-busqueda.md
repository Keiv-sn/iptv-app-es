# F1-05 · Favoritos y búsqueda sobre la base local
<!-- tarea: id=F1-05 fase=1 depende=F1-01 genera=- -->

> Antes de empezar: `AGENTS.md`, `docs/02-alcance-y-calidad.md` (umbral de búsqueda) y `docs/03-arquitectura.md` (persistencia y rendimiento).
> **Depende de:** F1-01 · **Rama:** `f1-05-favoritos-y-busqueda`

## Objetivo

Implementar en la capa de datos los favoritos persistentes y la búsqueda de canales en SQLite, insensible a mayúsculas y tildes, que cumpla el umbral de menos de 300 ms con 10.000 canales.

## Alcance

- Favoritos por fuente/canal: marcar, desmarcar, listar y conservar orden o fecha de alta; sobreviven al cierre de la base y se borran en cascada al eliminar la fuente.
- Búsqueda en SQLite sobre nombre y grupo del canal: normalizar texto (minúsculas y sin tildes) en una columna con índice; varias palabras separadas por espacios se combinan con Y; coincidencia parcial desde cualquier posición; resultados limitados y paginados.
- Contratos en `dominio` e implementación en `datos`, sin cargar todos los canales en memoria.
- Pruebas de integración con SQLite en memoria: favoritos (marcar, desmarcar, persistencia, cascada), búsqueda con mayúsculas, tildes, varias palabras, sin resultados, paginación y duplicados; prueba de rendimiento con una lista sintética de 10.000 canales que mida con cronómetro la consulta y registre el tiempo.

## Fuera de alcance

- Pantallas de búsqueda y favoritos (F3-05), reproducción y filtros de interfaz.

## Pruebas primero (rojo)

- Pruebas de favoritos y búsqueda que fallen sin la implementación; la prueba de 10.000 canales debe fallar si la búsqueda recorre todos los registros en memoria o supera 300 ms.
- Medir la consulta con `Stopwatch` y dejar el resultado anotado en la evidencia.

## Criterios de aceptación

- Favoritos y búsqueda cubiertos por pruebas en verde, incluida la cascada y la persistencia.
- Búsqueda con 10.000 canales sintéticos por debajo de 300 ms en la máquina de pruebas, con el tiempo anotado.
- `flutter analyze` y `flutter test` en verde.

## Evidencia

Salida roja y verde, tiempo medido de búsqueda con 10.000 canales y comandos de verificación.
