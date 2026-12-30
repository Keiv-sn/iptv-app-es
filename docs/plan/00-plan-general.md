# Plan general · iptv-app

> Parte de las decisiones de `docs/01-contexto-y-decisiones.md`. Todo avance se registra en `estado.md`.

## Fases

| Fase | Resultado | Tareas | Puerta |
|---|---|---|---|
| **0 · Verificación** | Entorno listo, proyecto base compilando en Android y Windows, formatos reales decididos | F0-01 y F0-02 | PF0 |
| **1 · Datos y almacenamiento** | Lógica probada de M3U, Xtream, EPG, SQLite, favoritos y búsqueda | F1-01 a F1-05 | PF1 |
| **2 · Reproductor** | Reproducción en vivo con `media_kit` y zapping ≤ 2 s | F2-01 y F2-02 | PF2 |
| **3 · Interfaz** | Pantallas, diseño adaptable, EPG, favoritos y búsqueda | F3-01 a F3-05 | PF3 |
| **4 · Calidad y entrega v1** | Umbrales medidos, APK Android y build Windows release | F4-01 y F4-02 | PF4 |
| **5 · Películas y series (VOD)** | Catálogo y reproducción de VOD por Xtream Codes | F5-01 y F5-02 | PF5 |
| **6 · Versión web** | Reproductor web (`<video>` + hls.js), interfaz adaptable y despliegue | F6-01 y F6-02 | PF6 |
| **7 · LG webOS** | Viabilidad decidida y app webOS si es viable | F7-01 y F7-02 | PF7 |

Regla: **no se empieza una fase mientras la puerta de la anterior no esté cerrada.** Las tareas de una fase se escriben en detalle **al abrirla**, no antes (planificación rodante).

La v1 son las fases 0 a 4; las fases 5 a 7 son futuras.

## Mapa de dependencias

```
F0-01 → F0-02
F0-02 → F1-01, F1-02, F1-03
F1-01 → F1-04, F1-05
F1-02, F1-03, F1-05 → F2-01 → F2-02 → F3-03
F1-03, F1-05 → F3-01 → F3-02 → F3-05
F1-04, F3-03 → F3-04
F3-04, F3-05 → F4-01 → F4-02
F4-02 → F5-01 → F5-02
F4-02 → F6-01 → F6-02 → F7-01 → F7-02
```

## Roles de los agentes

| Rol | Hace | No hace |
|---|---|---|
| **Planificador** | Lee la tarea y escribe `PLAN-DE-TAREA.md`: pruebas primero, pasos, archivos, dudas | Escribir código de producción |
| **Constructor** | Sigue el plan con TDD, commits pequeños y evidencia | Salirse del alcance; decidir puertas |
| **Revisor** | Revisa sin haber escrito el código y ejecuta él mismo la verificación | Corregir en silencio |
| **Humano** | Aprueba planes y resultados, cierra puertas, entrega datos y accesos | — |

Los mensajes de arranque de cada rol están en `Core Directives/mensajes-de-arranque.md`.

## Riesgos principales

| Riesgo | Qué lo cubre |
|---|---|
| Proveedor con CORS o códecs incompatibles o formatos raros | F0-02 lee los datos reales antes de diseñar; hechos por verificar |
| Interfaz o memoria saturadas con 10.000 canales y un EPG grande | SQLite, isolates, listas virtualizadas y umbrales medidos en F4-01 |
| El reproductor se filtra a la interfaz y bloquea la web | Interfaz `Reproductor` obligatoria y revisión |
| Credenciales de listas filtradas al repositorio | Regla 10 de `AGENTS.md` y revisión |
| Fases futuras (VOD, web, webOS) contaminan la v1 | Planificación rodante y puertas de fase |

## Cómo se retoma el trabajo

Siempre desde `estado.md` (qué está hecho, qué puertas están cerradas, qué sigue). Dentro de una tarea, desde `PLAN-DE-TAREA.md`.
