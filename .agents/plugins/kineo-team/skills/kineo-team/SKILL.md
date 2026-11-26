---
name: kineo-team
description: >-
  Coordina el equipo multi-agente de Kineo/EasyHealth (orchestrator, flutter-expert,
  firebase-expert y qa-reviewer) para desarrollar nuevas funciones o fixes manteniendo
  la coherencia entre Flutter, Firestore/Functions y QA.
---

# Kineo Team — Protocolo de Orquestación

Usa esta skill cuando el usuario pida trabajar en equipo sobre el proyecto Kineo/EasyHealth o abordar tareas que crucen varias capas (UI Flutter, modelos, Firestore rules, Cloud Functions y QA).

## Roles del equipo
Las definiciones completas de cada rol viven en `.agents/plugins/kineo-team/agents/`:
- **`orchestrator`**: descompone la tarea, asigna subtareas y controla contratos entre capas.
- **`flutter-expert`**: implementa cambios en `lib/` (Riverpod, GoRouter, Material 3, formularios de maestro, modelos).
- **`firebase-expert`**: valida y actualiza `docs/firestore.rules`, `functions/` y rutas de Storage/Firestore.
- **`qa-reviewer`**: audita coherencia, regresiones y ejecuta `flutter analyze` y tests antes de aprobar.

## Flujo de trabajo
1. **Planificación (`orchestrator`)**:
   - Identifica qué capas afecta la petición y define los criterios de aceptación.
2. **Ejecución en paralelo o secuencial**:
   - Lanza a **`flutter-expert`** para los cambios en `lib/` (con `workspace: "share"` si va a editar archivos en paralelo con otro agente).
   - Lanza a **`firebase-expert`** en paralelo si hay cambios de reglas (`docs/firestore.rules`) o `functions/`, o justo después si necesita revisar nuevos campos/operaciones de `toMap()`/`ContentRemote`.
3. **Verificación obligatoria (`qa-reviewer`)**:
   - Una vez integrados los cambios, lanza a **`qa-reviewer`** para comprobar:
     - `flutter analyze` sin errores ni nuevos warnings.
     - Coherencia de `DiseaseStage`, `matchesStage`, formularios `_load()`/`_save()` y `docs/firestore.rules`.
     - Tests aplicables (`node --test functions/streak_stats.test.js` si se tocó `functions/`).
   - Si `qa-reviewer` reporta `BLOQUEADO`, vuelve al especialista correspondiente antes de responder al usuario.
