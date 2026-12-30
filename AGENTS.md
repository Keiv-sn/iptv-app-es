# AGENTS.md · iptv-app

> Lo lee el agente al iniciar cada sesión. Es el contexto compartido de todos los agentes. Máximo 900 palabras: si crece, mueve detalle a `docs/`.

## Qué es el proyecto

App de IPTV para Android y Windows: rápida, intuitiva, fácil de usar y con buen diseño. Reproduce canales en vivo desde listas M3U y Xtream Codes, con guía EPG, favoritos y búsqueda.
**Entra (v1):** M3U, Xtream Codes, canales en vivo, EPG, favoritos, búsqueda y reproductor. **No entra (v1):** películas y series (VOD), grabación, Chromecast, cuentas propias, DRM, iOS/macOS/Linux. Detalle en `docs/02-alcance-y-calidad.md`.
Estado: `docs/plan/estado.md` · Plan: `docs/plan/00-plan-general.md` · Decisiones: `docs/01-contexto-y-decisiones.md`.

## Parámetros

- **Idioma del proyecto** (documentos, comentarios, commits, textos): español
- **Idioma de los identificadores** del código: español, sin tildes
- **Revisor independiente:** sí

## Stack y herramientas autorizadas

Flutter estable + Dart; reproductor `media_kit` (libmpv); SQLite local (paquete se elige en F1-01); pruebas con `flutter test`. Android (API 26+) y Windows 10/11 64 bits. Nada fuera de esta lista sin aprobación del humano.

## Estructura

```
lib/             código: dominio, datos, reproductor, interfaz
test/            pruebas automáticas
android/         proyecto Android (Flutter)
windows/         proyecto Windows (Flutter)
docs/            contexto, alcance, arquitectura, formatos y plan
Core Directives/ plantilla de referencia
```

## Reglas de oro (si dudas, gana la regla)

1. **Verifica antes de actuar.** No supongas lo que no leíste; di lo que no verificaste.
2. **TDD:** prueba que falla (compruébalo), código mínimo, limpieza. En entregables sin código, un criterio verificable primero.
3. **Planificación rodante.** Solo la fase actual tiene tareas detalladas. No leas ni adelantes tareas de fases futuras.
4. **Una fuente de verdad por regla.** Si algo se repite, déjalo en un solo lugar.
5. **Puertas de decisión:** ante un cambio de rumbo, alcance, decisión registrada o algo caro de revertir, detente y pregunta. Nunca cierres una puerta por tu cuenta.
6. **No inventes datos** de negocio, cifras ni normativa: salen del humano o de una fuente con fecha.
7. **Sin dependencias nuevas** sin permiso.
8. **Todo en español.**
9. **Si algo es ambiguo o choca con los documentos, detente y pregunta.** No lo resuelvas en silencio.
10. **Datos sensibles fuera del repositorio:** URLs con credenciales, listas y EPG reales no se commitean ni se pegan en documentos; se leen en local; los ejemplos se rotulan como ficticios.
11. **Rendimiento es requisito:** canales y EPG en SQLite con consultas bajo demanda, nunca completos en memoria; parseo en segundo plano; listas virtualizadas; logos con caché; un solo reproductor (cerrar el stream anterior antes de abrir otro); hardware y buffer configurable; medir en release. Detalle en `docs/03-arquitectura.md`.
12. **La interfaz `Reproductor` es obligatoria:** el resto de la app no conoce `media_kit`; permite añadir la web después.
13. **Los umbrales se miden con evidencia** (comando o medición); no se afirman sin medir.

## Comandos

```
flutter analyze                     # análisis estático
flutter test                        # pruebas
flutter run -d windows              # ejecutar en Windows
flutter run -d android              # ejecutar en Android
flutter build apk --release         # APK Android (F4-02)
flutter build windows --release     # ejecutable Windows (F4-02)
```

## Cómo trabajar una tarea

1. **Lee** este archivo, `docs/plan/tareas/<ID>-*.md` y los documentos que cita. No hagas otras tareas.
2. **Planifica por escrito:** crea `PLAN-DE-TAREA.md` antes de escribir código. El humano lo aprueba.
3. **Construye** en una rama `<id>-nombre-corto`, siguiendo el plan y marcándolo a medida que avanza.
4. **Ciclo TDD:** prueba que falla por la razón correcta, código mínimo, verde, refactor. Commits pequeños con la prueba antes del código.
5. **Alcance:** solo lo de "Alcance". Lo de "Fuera de alcance" no se toca.
6. **Cierre:** comandos de verificación en verde; la respuesta final trae la evidencia (salida roja y verde, resultado de cada criterio) y lo pendiente. **No marques la tarea como terminada:** lo hacen el revisor y el humano en `estado.md`.
7. **Revisión:** otro agente, sin el contexto del constructor, revisa con la lista de `docs/03-arquitectura.md` (sección Revisión) y no modifica código.

## PLAN-DE-TAREA.md

- **Un solo archivo** en la raíz, reemplazado al empezar cada tarea. Va en `.gitignore`: queda en disco, no en el historial.
- **De 30 a 100 líneas.** Menos de 10, o sin archivo, deja ambigüedad; más de 200, o repartido en varios archivos, satura el contexto.
- **Si no cabe en 100 líneas, la tarea es demasiado grande:** detente y propón dividirla.
- **Contenido:** `Estado:` · Objetivo · Pasos con casillas, cada uno con su prueba primero · Archivos que se tocan y los que no · Criterios de aceptación · Dudas y bloqueos · Bitácora.
- Se actualiza al terminar cada paso. Si el contexto se llena, relee la tarea y este plan y sigue desde la primera casilla sin marcar.

## Qué NO hacer

- Cargar listas M3U o EPG completos en memoria o en la interfaz.
- Llamar a `media_kit` fuera de `lib/reproductor/`.
- Subir secretos, URLs con credenciales o listas reales.
- Dejar `TODO`, código comentado o trazas de depuración sin nota en `estado.md`.
- Cambiar decisiones registradas sin pasar por una puerta.
- Modificar `Core Directives/`.

## Documentos (léelos solo cuando la tarea los cite)

| Documento | Contiene |
|---|---|
| `docs/01-contexto-y-decisiones.md` | Contexto, decisiones con fecha, glosario |
| `docs/02-alcance-y-calidad.md` | Alcance v1, plataformas, calidad medible, datos sensibles |
| `docs/03-arquitectura.md` | Capas, reproductor, rendimiento, revisión |
| `docs/04-formatos-de-entrada.md` | Formatos reales M3U, EPG y Xtream (lo genera F0-02) |
