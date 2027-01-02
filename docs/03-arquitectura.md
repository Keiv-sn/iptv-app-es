# 03 · Arquitectura

## Stack

- Flutter estable + Dart.
- Reproductor: `media_kit` (libmpv) en Android y Windows.
- Almacenamiento local: SQLite con `sqflite` (Android) y `sqflite_common_ffi` (Windows y pruebas).
- Parseo XMLTV: `xml` 7.4.0 con streaming SAX (`xml_events.dart`); dependencia aprobada el 2027-01-02 para F1-04.
- Pruebas: `flutter test`.
- Sin dependencias nuevas fuera de esta lista sin aprobación (regla 7 de `AGENTS.md`).

## Capas

```
lib/
  dominio/        modelos y reglas puras (canal, grupo, programa, favorito, busqueda)
  datos/          lectores M3U, Xtream y EPG; base local SQLite
  reproductor/    interfaz Reproductor + implementacion media_kit
  interfaz/       pantallas, tema y componentes
```

Regla de dependencia: `interfaz` usa `dominio`; `datos` y `reproductor` implementan contratos de `dominio`; `dominio` no conoce Flutter, ni `media_kit`, ni SQLite.

## Reproductor

- La interfaz `Reproductor` expone: abrir(stream), cerrar(), pausar o reanudar, estado, posición y errores.
- Solo `reproductor/media_kit` conoce `media_kit`; para la web futura se añade otra implementación sin tocar la interfaz.
- Antes de abrir otro stream se cierra el anterior.
- Decodificación por hardware activada y buffer configurable (pequeño por defecto para zapping rápido).

## Persistencia y rendimiento

- Canales, grupos, programas EPG, favoritos y ajustes viven en SQLite; nunca se cargan listas o EPG completos en memoria.
- El parseo de M3U y EPG corre en segundo plano (isolates) para no congelar la interfaz.
- La interfaz usa listas virtualizadas y logos con caché de tamaño limitado.
- La búsqueda se resuelve en la base local (índice o columna normalizada) y se mide con 10.000 canales.
- Los umbrales están en `docs/02-alcance-y-calidad.md`.
- Las builds de medición y entrega son release.

## Revisión (para el revisor independiente)

Sin el contexto del constructor, el revisor comprueba en la rama de la tarea:

1. La tarea y sus criterios de aceptación; solo se tocó lo del "Alcance".
2. Orden TDD: la prueba existe, falla por la razón correcta y fue escrita antes del código.
3. Las pruebas fallarían si el código estuviera mal (no son pruebas vacías).
4. Nombres en español sin tildes; sin duplicación; reglas de `AGENTS.md`.
5. `flutter analyze` y `flutter test` en verde, ejecutados por el revisor.
6. Nada de `media_kit` fuera de `lib/reproductor/`; listas grandes no se cargan en memoria; sin secretos ni URLs reales.

Veredicto: aprobar o devolver, con hallazgos (bloqueante, importante, menor). El revisor no modifica código.
