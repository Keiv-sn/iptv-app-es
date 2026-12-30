# F0-01 · Verificar el entorno y dejar el proyecto base compilando
<!-- tarea: id=F0-01 fase=0 depende=- genera=- -->

> Antes de empezar: `AGENTS.md`, `docs/01-contexto-y-decisiones.md` y `docs/03-arquitectura.md`. Haz **solo** esta tarea.
> **Depende de:** nada · **Rama:** `f0-01-entorno-y-proyecto-base`

## Objetivo

Dejar el entorno de desarrollo listo y un proyecto Flutter mínimo que compile y se ejecute en Android y Windows, con la estructura de carpetas acordada y `flutter analyze` y `flutter test` en verde.

## Alcance

- Verificar el equipo y anotar versiones con fuente y fecha: SO, Flutter (`flutter --version`), Android SDK y JDK, VS 2022 Build Tools con C++ y Git.
- Instalar lo que falte según D12: Flutter SDK (lo instala el humano; el agente verifica), VS 2022 Build Tools con "Desktop development with C++" (winget, con aprobación), `platform-tools` en el PATH e `cmdline-tools` si hace falta.
- Crear el proyecto Flutter `iptv_app` en la raíz con `flutter create --project-name iptv_app --platforms=android,windows .`, dejando `lib/`, `test/`, `android/` y `windows/`.
- Crear las carpetas vacías `lib/dominio`, `lib/datos`, `lib/reproductor` y `lib/interfaz` según `docs/03-arquitectura.md`.
- Inicializar git (si no está), ampliar `.gitignore` con `PLAN-DE-TAREA.md`, artefactos de Flutter y secretos, y hacer el commit inicial.
- Escribir una prueba trivial que falle primero y luego pase; correr `flutter analyze`, `flutter test` y compilaciones de humo para Android (APK debug) y Windows (debug).

## Fuera de alcance

- Lógica de M3U, Xtream, EPG, SQLite, reproductor real (`media_kit`) o interfaz de usuario.
- Leer listas reales o credenciales (eso es F0-02).
- Cambiar la versión mínima de Android o Windows fijada en D10.

## Pruebas primero (rojo)

- Una prueba unitaria mínima en `test/` que importe el paquete `iptv_app` y compruebe un valor trivial (por ejemplo, el nombre de la app); se ejecuta antes de crear el código y se ve fallar por la razón correcta.
- Criterio verificable del entorno: `flutter doctor -v` sin errores bloqueantes para Android y Windows; `flutter build apk --debug` y `flutter build windows --debug` terminan con éxito.

## Criterios de aceptación

- `flutter doctor -v` muestra Android y Windows listos; lo que quede en amarillo o no se pueda verificar se anota en `estado.md`.
- El proyecto compila y corre en Windows y en Android (emulador o dispositivo); se muestra evidencia.
- `flutter analyze` y `flutter test` quedan en verde.
- `.gitignore` incluye `PLAN-DE-TAREA.md` y no hay credenciales ni listas reales en el repositorio.
- La estructura de `lib/` coincide con `docs/03-arquitectura.md`.

## Evidencia

La respuesta de cierre incluye: versiones capturadas, salida de `flutter doctor -v`, salida roja y verde de la prueba, resultado de compilar en Android y en Windows, y el commit inicial. Lo que no se haya podido probar se dice.

## Notas para quien planifica

Si Flutter aún no está instalado al empezar, la tarea espera: el agente no instala Flutter por su cuenta (lo asumió el humano en D12). Si Visual Studio exige administrador y no se puede instalar, se detiene y se pregunta.
