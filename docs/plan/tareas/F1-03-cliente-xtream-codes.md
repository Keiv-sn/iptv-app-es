# F1-03 · Cliente Xtream Codes (canales en vivo)
<!-- tarea: id=F1-03 fase=1 depende=F0-02,F1-01 genera=- -->

> Antes de empezar: `AGENTS.md`, la sección Xtream de `docs/04-formatos-de-entrada.md` y las capas de `docs/03-arquitectura.md`.
> **Depende de:** F0-02, F1-01 · **Rama:** `f1-03-cliente-xtream-codes`

## Objetivo

Implementar en `lib/datos/` un cliente Xtream Codes para canales en vivo que autentique, descargue categorías y canales y los guarde con el repositorio de F1-01, según la API estándar y sin cuenta real todavía (decisión D17).

## Alcance

- Construir URLs de `player_api.php` (autenticación y acciones `get_live_categories` y `get_live_streams`) y de reproducción en vivo (`/live/usuario/clave/id` o extensión configurable) a partir de servidor, puerto, usuario y contraseña.
- Parsear respuestas de la API estándar (categorías, canales en vivo, campos útiles como id, nombre, logo, categoría, `epg_channel_id`) de forma tolerante: respuestas vacías, campos ausentes, JSON inválido, HTTP no 200, tiempo de espera y credenciales rechazadas con error claro.
- Mapear a los modelos de dominio y guardar por lotes en SQLite mediante el repositorio de F1-01; las credenciales viven solo en la base local y nunca se escriben en registros, errores ni pruebas.
- Pruebas con un servidor HTTP local (`HttpServer`) que simule `player_api.php` con respuestas ficticias de forma estándar: autenticación correcta e incorrecta, categorías, canales, errores y timeout; prueba de reconstrucción de URL de stream.
- Como no hay cuenta real, los endpoints quedan "no verificados" en `estado.md`; cuando el humano entregue una cuenta se agrega una prueba local contra el servidor real sin subir credenciales.

## Fuera de alcance

- VOD, series, catch-up, grabación o interfaz de configuración (fases 3 y 5).
- Probar con credenciales reales dentro del repositorio.

## Pruebas primero (rojo)

- Pruebas de construcción de URLs, parseo de categorías y canales, errores (HTTP, JSON inválido, autenticación fallida, timeout), guardado en SQLite en memoria y verificación de que ningún mensaje de error contiene usuario ni contraseña; fallan sin el cliente.

## Criterios de aceptación

- Autenticación, categorías, canales y URL de reproducción cubiertos con pruebas en verde contra el servidor simulado.
- Canales y categorías quedan guardados y consultables desde SQLite.
- Credenciales ficticias en las pruebas; ninguna credencial real ni dominio del proveedor en el repositorio.
- `flutter analyze` y `flutter test` en verde.

## Evidencia

Salida roja y verde, lista de pruebas del cliente, ejemplo del contrato simulado usado (ficticio) y comandos de verificación.
