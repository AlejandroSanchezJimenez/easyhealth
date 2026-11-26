# Revisión #001 — Auditoría General de Kineo (EasyHealth)

- **Fecha:** 2026-11-26
- **Estado:** Completada y verificada (`flutter analyze`, `flutter test`, `node functions/streak_stats.test.js`)
- **Equipo:** `kineo-team` (`flutter-expert`, `firebase-expert`, `qa-reviewer`)

---

## Bloque 1 — Seguridad y Contratos Firebase

### R001-01 · Permiso `delete` para `teacher` en `diseases`, `exercises` y `workouts`
- **Categoría:** Seguridad / Firebase | **Prioridad:** Crítica
- **Archivo:** `docs/firestore.rules` (L286, L299, L312) + `lib/shared/data/content_repository.dart` (L44)
- **Problema:** `allow delete: if isAdmin();` impide a los usuarios con rol `teacher` borrar contenido desde el panel de maestro (`PERMISSION_DENIED`), aunque sí pueden crearlo y editarlo (`canManage`).
- **Propuesta:** Permitir `allow delete: if canManage(resource.data);` en `diseases`, `exercises` y `workouts` (igual que en `videos`), o bien ocultar el botón **Eliminar** en la UI si el usuario no es `admin`.
- **Decisión [R001-01]:** Aprobada Opción B — Mantener `allow delete: if isAdmin();` en `docs/firestore.rules` y ocultar el botón **Eliminar** en el panel de maestro cuando el usuario no tenga rol `admin`.

### R001-02 · Vulnerabilidad de suplantación y auto-aceptación en `friends/{friendId}`
- **Categoría:** Seguridad / Firebase | **Prioridad:** Crítica
- **Archivo:** `docs/firestore.rules` (L171-L190)
- **Problema:** En `create` no se valida que `request.auth.uid` sea `uid` ni `friendId` y permite crear directamente con `status == 'accepted'`. En `update` no se impide que quien envió la solicitud (`requestedBy == request.auth.uid`) la auto-acepte.
- **Propuesta:** Exigir en `create` que `request.auth.uid == uid || request.auth.uid == friendId` y `status == 'pending'`; y en `update` exigir `resource.data.requestedBy != request.auth.uid` para aceptar.
- **Decisión [R001-02]:** Aprobado — No debe poder auto-aceptarse; solo puede aceptar el otro amigo (`resource.data.requestedBy != request.auth.uid`) y cerrar `create` a los implicados con `status == 'pending'`.

### R001-03 · Validación de esquema en `userProfiles/{uid}`, `inviteCodes/{code}` y `users/{uid}`
- **Categoría:** Seguridad / Firebase | **Prioridad:** Alta
- **Archivo:** `docs/firestore.rules` (L55-L60, L69-L83, L104-L110)
- **Problema:** `userProfiles/{uid}` permite `allow write` sin restringir campos; `inviteCodes/{code}` en `update` no verifica que `request.resource.data.uid == request.auth.uid`; `users/{uid}` en `update` no valida el tipo de `photoUrl`.
- **Propuesta:** Restringir claves permitidas y validar tipos (`isNullOrString`, `updatedAt == request.time`, `uid` inmutable en `inviteCodes`).
- **Decisión [R001-03]:** Aprobado — Añadir validación estricta de esquema y tipos en `docs/firestore.rules`.

### R001-04 · Cálculo de rachas en Cloud Functions (zona horaria UTC y lectura completa)
- **Categoría:** Lógica / Rendimiento Firebase | **Prioridad:** Media
- **Archivo:** `functions/index.js` (L33-L56) + `functions/streak_stats.js` (L11-L19)
- **Problema:** `computeStats(secondsByDay, new Date())` usa la fecha UTC del servidor frente al `dateKey` local del móvil (posible desfase de ±1 día cerca de medianoche), y `recompute(uid)` lee toda la subcolección `history` en cada sesión nueva.
- **Propuesta:** Evitar el desfase de zona horaria respecto al `dateKey` local y optimizar `recompute(uid)` para no leer innecesariamente todo el historial.
- **Decisión [R001-04]:** Aprobado — Arreglarlo ahora en esta reestructuración.

---

## Bloque 2 — Lógica y UX Funcional en Flutter

### R001-05 · Implementar detalle y reproducción de clase en `_showWorkout`
- **Categoría:** Lógica / UX | **Prioridad:** Crítica
- **Archivo:** `lib/features/diseases/presentation/explore_page.dart` (L565-L571)
- **Problema:** Al pulsar una clase en *Explorar → Clases*, solo muestra un `SnackBar('Clase: ...')` en lugar de abrir su ficha.
- **Propuesta:** Implementar la hoja de detalle de clase mostrando descripción, estadio, lista ordenada de ejercicios (`w.items` con `byId`) y un botón para reproducir la clase en `DailyPlayerPage`.
- **Decisión [R001-05]:** Aprobado — Implementar la hoja de detalle de clase con descripción, estadio, lista ordenada de ejercicios y botón para reproducir.

### R001-06 · Retirar o limitar `_NotificationTestCard` de `HomePage`
- **Categoría:** Lógica / UX | **Prioridad:** Crítica
- **Archivo:** `lib/features/streak/presentation/home_page.dart` (L64, L158-L201)
- **Problema:** La tarjeta de prueba `"Probar avisos"` / `"Enviar"` aparece siempre en la pantalla principal para todos los pacientes.
- **Propuesta:** Eliminarla de `HomePage` (o moverla a `ProfilePage` visible solo bajo `kDebugMode`).
- **Decisión [R001-06]:** Aprobado con matiz — Comentar `_NotificationTestCard` en `HomePage` (solo para debug, sin eliminar el código por si se necesita en pruebas).

### R001-07 · Guardado seguro de sesión y manejo de vídeo no disponible en `DailyPlayerPage`
- **Categoría:** Lógica / Fiabilidad | **Prioridad:** Crítica
- **Archivo:** `lib/features/workouts/presentation/daily_player_page.dart` (L43-L63, L77-L88, L189-L192)
- **Problema:** `completeSession(...)` se llama sin `await` ni `try/catch` (muestra `"¡Entrenamiento completado!"` aunque falle la escritura). Además, si falta el vídeo (`video == null && local == null`), el usuario queda bloqueado sin botón para saltar o volver.
- **Propuesta:** Esperar `completeSession` con estado de guardado y `try/catch` (con reintento), y añadir acción de salto/salida si un vídeo no está disponible.
- **Decisión [R001-07]:** Aprobado — Esperar `completeSession` con estado de guardado, `try/catch` con reintento y añadir acción de salto/salida si un vídeo no está disponible.

### R001-08 · Contraste del chip de estadio, separador y etiqueta de entrenamiento en `ProfilePage`
- **Categoría:** Estética / Lógica | **Prioridad:** Crítica
- **Archivo:** `lib/features/profile/presentation/profile_page.dart` (L84-L111) + `lib/features/diseases/selected_disease_provider.dart` (L15-L18)
- **Problema:** El `InfoChip` de estadio usa `color: c.primaryContainer` sobre fondo `surfaceContainer` (bajo contraste ilegible). En `Mi condición`, el nombre y el estadio se concatenan sin separador (`'Artritis Estadio I'`), y el modo general se llama `"Entrenamiento general"` en Explorar pero `"Entrenamiento personal"` en Perfil.
- **Propuesta:** Cambiar el color del chip a `c.primary` / `c.onPrimaryContainer`, añadir separador ` · `, y unificar la etiqueta del entrenamiento general.
- **Decisión [R001-08]:** Aprobado — Corregir contraste del chip de estadio (`c.primary` / `c.onPrimaryContainer`), añadir separador ` · ` y unificar la etiqueta del entrenamiento general.

### R001-09 · Mejoras en formularios y listados del panel de maestro
- **Categoría:** Lógica / UX | **Prioridad:** Alta
- **Archivos:** `lib/features/teacher/presentation/exercises/exercise_form_page.dart`, `workout_form_page.dart`, `teacher_*_page.dart`
- **Problema:**
  - `Dificultad (1-3)` es un `TextField` numérico libre sin validación de rango.
  - En `WorkoutFormPage`, no se avisa si una clase se guarda sin vídeo propio ni ejercicios con vídeo (`dailyPickProvider` la ignorará).
  - En los listados de maestro, las acciones (Editar, Publicar, Archivar, Eliminar) solo aparecen con `onLongPress`, sin icono visible (`⋮`).
- **Propuesta:** Usar `SegmentedButton<int>` para dificultad (`1 / 2 / 3`), mostrar advertencia en `WorkoutFormPage` si no hay vídeos reproducibles, añadir botón `IconButton(Icons.more_vert)` en cada tarjeta del panel de maestro y extraer un helper común para acciones CRUD.
- **Decisión [R001-09]:** Aprobado — Usar `SegmentedButton<int>` (`1/2/3`) para dificultad, avisar si una clase no tiene vídeos reproducibles, añadir botón visible `⋮` en listados de maestro y extraer helper común para acciones CRUD.

### R001-10 · Conteos de condiciones en `ExplorePage` y advertencias de `mounted`/errores técnicos
- **Categoría:** Lógica / Calidad | **Prioridad:** Media
- **Archivos:** `explore_page.dart` (L150-L158), `login_page.dart` (L68-L90), `friends_page.dart` (L303), varios `SnackBar` con `$e`
- **Problema:** `_exerciseCountForDisease` / `_workoutCountForDisease` llaman `ref.watch` dentro de helpers; `LoginPage` llama `setState` en `catch` sin `mounted`; `FriendsPage` usa `f.displayName` (puede estar vacío) en el diálogo de borrar amigo; se muestran excepciones crudas (`$e`) al usuario.
- **Propuesta:** Precalcular conteos en `build`, añadir guards `if (!mounted) return;`, usar el nombre resuelto en `FriendsPage` y mostrar mensajes amigables en errores.
- **Decisión [R001-10]:** Aprobado — Precalcular conteos en `build`, añadir guards `if (!mounted) return;` en `LoginPage`, usar el nombre resuelto en `FriendsPage` y mostrar mensajes amigables en errores.

---

## Bloque 3 — Estética (Evitar *AI Slop*) y Limpieza

### R001-11 · Reducir exceso de `InfoChip` idénticos en `ExplorePage` y `HomePage`
- **Categoría:** Estética | **Prioridad:** Alta
- **Archivos:** `explore_page.dart` (L348-L370, L481-L501), `home_page.dart` (L38-L55, L275-L359)
- **Problema:** Cada tarjeta apila 5–6 `InfoChip` grises iguales (duración, dificultad, series, reps, vídeo, estadio) con el mismo peso visual; y `HomePage` repite `KINEO` sobre el saludo.
- **Propuesta:** Sustituir las filas de chips de metadatos por una línea tipográfica limpia (`12 min · Fácil · 3×12`) y reservar un único badge semántico por tarjeta solo para estados clave (`Seleccionada`, `Descargada`, `Completado hoy`).
- **Decisión [R001-11]:** Aprobado — Sustituir filas de chips de metadatos por línea tipográfica limpia, dejar un único badge semántico por estado clave y limpiar cabecera repetitiva de `HomePage`.

### R001-12 · Jerarquía visual en `ProgressPage` (evitar grid 2×2 uniforme)
- **Categoría:** Estética | **Prioridad:** Alta
- **Archivo:** `lib/features/streak/presentation/progress_page.dart` (L53-L92, L243-L276)
- **Problema:** Las 4 métricas usan 4 `_StatCard` exactamente iguales en cuadrícula 2×2, sin destacar la racha actual frente a las métricas secundarias.
- **Propuesta:** Dar protagonismo a la racha actual en un bloque principal y agrupar las métricas secundarias (récord, días activos, tiempo total) en una barra o fila compacta.
- **Decisión [R001-12]:** Aprobado con matiz — Mantener el grupo de 4 tarjetas en `ProgressPage`, pero diferenciar la tarjeta de racha actual con otro background para darle protagonismo visual.

### R001-13 · Escala tonal, tipografía en `AppTheme` y tokens de color en `FriendsPage`
- **Categoría:** Estética | **Prioridad:** Alta
- **Archivos:** `lib/app/theme/app_theme.dart` (L24-L54), `lib/features/friends/presentation/friends_page.dart` (L271-L272, L370-L386), `lib/shared/widgets/home_shell.dart` (L22-L31)
- **Problema:** `surfaceContainer*` repite colores idénticos y todas las `Card` comparten el mismo borde, aplanando la jerarquía; `FriendsPage` usa `Colors.orange` hardcodeado en lugar de `context.appColors.streak` y no usa `onSecondaryContainer` en `_PendingTile`; `HomeShell` no define `selectedIcon` relleno.
- **Propuesta:** Diferenciar niveles de superficie y escala tipográfica en `AppTheme`, usar tokens de `appColors`/`colorScheme` en `FriendsPage` y añadir `selectedIcon` en `HomeShell`.
- **Decisión [R001-13]:** Aprobado — Diferenciar niveles de superficie y escala tipográfica en `AppTheme`, usar tokens de tema en `FriendsPage` y añadir `selectedIcon` en `HomeShell`.

### R001-14 · Limpieza de código muerto, documentación obsoleta y `test/widget_test.dart`
- **Categoría:** Limpieza / QA | **Prioridad:** Alta
- **Archivos:** `lib/features/profile/presentation/profile_page_backup.dart`, `IMPLEMENTATION_GUIDE.md`, `test/widget_test.dart`
- **Problema:** Hay una copia de respaldo sin usar (`profile_page_backup.dart`), una guía obsoleta (`IMPLEMENTATION_GUIDE.md` con `Principiante/Intermedio/Avanzado`) y `test/widget_test.dart` está roto e impide que `flutter test` y `flutter analyze` pasen limpios.
- **Propuesta:** Eliminar `profile_page_backup.dart` e `IMPLEMENTATION_GUIDE.md`, y sustituir `test/widget_test.dart` por tests reales (por ejemplo, tests unitarios de `DiseaseStage.parse`, `matchesStage`, `matchesCondition` y `DailyWorkoutGenerator`).
- **Decisión [R001-14]:** Aprobado — Eliminar `profile_page_backup.dart` e `IMPLEMENTATION_GUIDE.md`, y sustituir `test/widget_test.dart` por tests reales de lógica de negocio (`DiseaseStage.parse`, `matchesStage`, `matchesCondition`, `DailyWorkoutGenerator`).
