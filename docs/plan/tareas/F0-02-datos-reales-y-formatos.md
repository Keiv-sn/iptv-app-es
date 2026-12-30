# F0-02 · Inspeccionar los datos reales M3U, EPG y Xtream
<!-- tarea: id=F0-02 fase=0 depende=F0-01 genera=docs/04-formatos-de-entrada.md -->

> Antes de empezar: `AGENTS.md`, `docs/01-contexto-y-decisiones.md` y `docs/02-alcance-y-calidad.md`. Haz **solo** esta tarea.
> **Depende de:** F0-01 · **Rama:** `f0-02-datos-reales-y-formatos`

## Objetivo

Leer la lista M3U, el EPG y la cuenta Xtream reales que entregue el humano, y dejar escritos en `docs/04-formatos-de-entrada.md` los formatos y las diferencias reales que condicionan el diseño. Sin código de producción.

## Alcance

- Recibir del humano los accesos en local (URL M3U, URL o archivo EPG, servidor, usuario y contraseña Xtream). No pegarlos en el repositorio ni en documentos.
- Inspeccionar la lista M3U: cabecera, atributos (`tvg-id`, `tvg-logo`, `group-title`), separador de extensiones, canales duplicados, calidad de las URLs y tamaño del archivo. Reportar solo datos anonimizados.
- Inspeccionar el EPG: tamaño, compresión, formato de fechas y husos horarios, cantidad de canales y programas, cómo se mapea con `tvg-id` y qué canales quedan sin guía.
- Inspeccionar la API Xtream: endpoints de autenticación, categorías y canales en vivo, campos útiles y límites observados.
- Registrar códecs y contenedores de algunos streams de muestra (con `mediainfo` o `ffprobe` si están disponibles) y si el proveedor permite CORS (dato relevante para la fase web).
- Escribir `docs/04-formatos-de-entrada.md` con formatos, reglas y decisiones, y anotar en `estado.md` los hechos verificados con fuente y fecha.

## Fuera de alcance

- Escribir código de la app o de los lectores.
- Descargar o almacenar listas o EPG completos en el repositorio.
- Contratar servicios nuevos o pagar nada.

## Pruebas primero (rojo)

Esta tarea no produce código. El criterio verificable inicial es una lista de comprobación escrita antes de mirar los datos (M3U, EPG, Xtream, códecs, CORS); cada ítem se marca solo con evidencia real (comando ejecutado, muestra anonimizada o respuesta observada). Lo que no se pueda comprobar queda como "no verificado".

## Criterios de aceptación

- `docs/04-formatos-de-entrada.md` describe los formatos reales de M3U, EPG y Xtream con ejemplos anonimizados y las reglas que los lectores de la fase 1 deben cumplir.
- Cada hecho medido queda en `estado.md` con fuente y fecha; lo no verificado está dicho.
- No hay credenciales, dominios del proveedor ni listas reales en el repositorio (se comprueba con `git status` y una búsqueda).
- El humano aprobó el informe de diferencias de la fase 0.

## Evidencia

La respuesta de cierre trae: conteos de canales, grupos y programas; dos o tres líneas M3U y entradas EPG anonimizadas; endpoints Xtream observados; códecs detectados; resultado de la comprobación de CORS; y el informe de diferencias con 2 opciones y su consecuencia cuando algo difiera de lo supuesto. El humano registra la puerta PF0 en `estado.md`.

## Notas para quien planifica

Si el humano aún no consigue la lista, esta tarea queda bloqueada (⛔) sin empezar. No se diseña el lector a ciegas ni se inventan formatos de ejemplo que parezcan reales; los ejemplos de `docs/04-formatos-de-entrada.md` se rotulan como anonimizados.
