# Kineo (EasyHealth) — Reglas del Proyecto

App Flutter de ejercicio terapéutico enfocada en enfermedades y estadios clínicos, con Firebase como backend principal.

## Arquitectura y Stack
- **Cliente Flutter** (`lib/`): arquitectura *feature-first* (`domain/`, `data/`, `presentation/`) + providers Riverpod (`flutter_riverpod`) y navegación declarativa (`go_router` en `lib/app/routes.dart`).
- **Núcleo compartido**: `lib/core/` (`providers.dart`, `constants/firestore_paths.dart`, `utils/`) y `lib/shared/` (`models/content_status.dart`, `data/content_repository.dart`, `widgets/`).
- **Backend Firebase**:
  - Reglas de seguridad en `docs/firestore.rules` (referenciado por `firebase.json`).
  - Cloud Functions en `functions/` (`index.js`, `streak_stats.js`, tests en `streak_stats.test.js`).

## Invariantes de Coherencia
1. **Estadios de enfermedad (`DiseaseStage`)**: única fuente de verdad en `lib/features/diseases/selected_disease_provider.dart` (`Estadio I · Leve`, `Estadio II · Moderado`, `Estadio III · Avanzado`, `Estadio IV · Severo`). No duplicar el `enum` en otras pantallas.
2. **Filtrado por condición y estadio**: usar `matchesCondition` y `matchesStage` de `selected_disease_provider.dart`. Un usuario con estadio configurado solo debe recibir contenido de su mismo estadio o marcado para todos (`null`).
3. **CRUD de contenido (`ContentRemote<T>`)**: enfermedades, ejercicios y clases comparten `ContentRemote` en `lib/shared/data/content_repository.dart` y `ContentStatus` (`draft`, `published`, `archived`), más `delete(id)`.
4. **Contratos Firestore**: cualquier campo añadido a `toMap()`/`fromMap()` o nueva operación de escritura/borrado debe ser compatible con `docs/firestore.rules` y `functions/`.

## Equipo de Agentes (Modo por Defecto)
**Por defecto, toda tarea de desarrollo, fix, refactor o auditoría en este proyecto DEBE trabajarse usando el equipo de agentes `kineo-team`** (`.agents/plugins/kineo-team/`), activando su skill `kineo-team` y coordinando a los agentes correspondientes (salvo preguntas puramente informativas de 1 sola lectura):
- `orchestrator`: planifica, reparte trabajo y asegura coherencia entre capas.
- `flutter-expert`: implementa UI, Riverpod, GoRouter y modelos Dart.
- `firebase-expert`: revisa/actualiza `docs/firestore.rules`, `functions/` y contratos de datos.
- `qa-reviewer`: audita regresiones y ejecuta `flutter analyze` / tests antes de cerrar cualquier tarea.
