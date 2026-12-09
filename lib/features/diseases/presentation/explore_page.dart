import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors_ext.dart';
import '../../../core/utils/search_utils.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/info_chip.dart';
import '../../../shared/widgets/video_player_widget.dart';
import '../../auth/auth_providers.dart';
import '../../exercises/domain/exercise.dart';
import '../../exercises/exercises_providers.dart';
import '../../profile/equipment_provider.dart';
import '../../videos/videos_providers.dart';
import '../../workouts/domain/daily_pick.dart';
import '../../workouts/domain/workout.dart';
import '../../workouts/workouts_providers.dart';
import '../diseases_providers.dart';
import '../domain/disease.dart';
import '../selected_disease_provider.dart';

class ExplorePage extends ConsumerStatefulWidget {
  const ExplorePage({super.key});
  @override
  ConsumerState<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<ExplorePage> {
  String _q = '';
  bool _onlyMine = true;
  bool _onlyMyStage = true;
  bool _onlyMyEquipment = true;
  String? _filterDiseaseId;
  String? _filterEquipment;

  bool _match(String s) => containsNormalized(s, _q);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: DefaultTabController(
        length: 3,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Explorar',
                  style:
                      t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              TextField(
                onChanged: (v) => setState(() => _q = v.trim()),
                decoration: const InputDecoration(
                    hintText: 'Buscar condiciones, ejercicios o clases',
                    prefixIcon: Icon(Icons.search)),
              ),
            ]),
          ),
          const TabBar(tabs: [
            Tab(text: 'Condiciones'),
            Tab(text: 'Ejercicios'),
            Tab(text: 'Clases')
          ]),
          Expanded(
              child: TabBarView(
                  children: [_diseasesTab(), _exercisesTab(), _workoutsTab()])),
        ]),
      ),
    );
  }

  // ───────────── Condiciones ─────────────
  Widget _diseasesTab() {
    final selected = ref.watch(selectedDiseaseIdProvider);
    final isGeneral = selected == kGeneralTrainingId;
    final allExercises =
        ref.watch(exercisesProvider).valueOrNull ?? const <Exercise>[];
    final allWorkouts =
        ref.watch(workoutsProvider).valueOrNull ?? const <Workout>[];

    final exCounts = <String, int>{};
    for (final e in allExercises) {
      for (final id in e.diseaseIds) {
        exCounts[id] = (exCounts[id] ?? 0) + 1;
      }
    }
    final woCounts = <String, int>{};
    for (final w in allWorkouts) {
      for (final id in w.diseaseIds) {
        woCounts[id] = (woCounts[id] ?? 0) + 1;
      }
    }

    return AsyncView(
      value: ref.watch(diseasesProvider),
      builder: (list) {
        final items = list
            .where((d) =>
                _match(d.name) ||
                _match(d.shortDescription) ||
                _match(d.category ?? ''))
            .toList();

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Entrenamiento general: opción aparte, fuera de las condiciones.
            _ContentCard(
              highlighted: isGeneral,
              leading: const _Thumb(icon: Icons.all_inclusive_rounded),
              title: kGeneralTrainingLabel,
              subtitle:
                  'Te aparecerán clases de cualquiera de las condiciones, '
                  'sin filtrar por ninguna en concreto.',
              chips: [
                if (isGeneral)
                  InfoChip(
                      label: 'Seleccionado',
                      icon: Icons.check_circle,
                      color: Theme.of(context).colorScheme.primary),
              ],
              onTap: _selectGeneralTraining,
            ),
            const SizedBox(height: 24),
            Text('Condiciones',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (items.isEmpty)
              const _Empty(
                  icon: Icons.healing_outlined,
                  text: 'No hay condiciones disponibles')
            else
              for (final d in items) ...[
                () {
                  final nEx = exCounts[d.id] ?? 0;
                  final nWo = woCounts[d.id] ?? 0;
                  return _ContentCard(
                    highlighted: d.id == selected,
                    leading: _Thumb(url: d.imageUrl, icon: Icons.healing_rounded),
                    title: d.name,
                    subtitle: d.shortDescription,
                    meta: '$nEx ejercicios · $nWo clases',
                    chips: [
                      if (d.id == selected)
                        InfoChip(
                            label: 'Seleccionada',
                            icon: Icons.check_circle,
                            color: Theme.of(context).colorScheme.primary),
                    ],
                    onTap: () => _showDisease(
                      d,
                      nEx,
                      nWo,
                      d.id == selected,
                    ),
                  );
                }(),
                const SizedBox(height: 12),
              ],
          ],
        );
      },
    );
  }

  /// Selecciona el entrenamiento general y explica qué implica.
  void _selectGeneralTraining() {
    ref
        .read(selectedDiseaseIdProvider.notifier)
        .select(kGeneralTrainingId);
    ref.read(selectedDiseaseStageProvider.notifier).select(null);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        content: Text(
            'Si te apuntas a este entrenamiento, te aparecerán clases de '
            'cualquiera de las condiciones'),
        duration: Duration(seconds: 5),
      ));
  }

  /// Pregunta al usuario en qué estadio se encuentra su enfermedad.
  /// Devuelve un record `(confirmed, stage)` para distinguir cancelar de "sin especificar".
  Future<(bool, String?)> _askStageForDisease(
      String diseaseName, String? initialStage) async {
    var picked = DiseaseStage.parse(initialStage)?.label;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Estadio de la enfermedad'),
          contentPadding: const EdgeInsets.only(top: 12, bottom: 8),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  '¿En qué estadio se encuentra «$diseaseName»? '
                  'Adaptaremos los ejercicios y clases a tu situación.',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: 8),
              for (final s in DiseaseStage.values)
                RadioListTile<String?>(
                  title: Text(s.label),
                  value: s.label,
                  groupValue: picked,
                  onChanged: (v) => setDialog(() => picked = v),
                ),
              RadioListTile<String?>(
                title: const Text('Sin especificar (todos)'),
                value: null,
                groupValue: picked,
                onChanged: (v) => setDialog(() => picked = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ),
    );
    return (confirmed == true, picked);
  }

  void _showDisease(Disease d, int nEx, int nWo, bool isSel) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    final stage = ref.read(selectedDiseaseStageProvider);
    final stageLabel = DiseaseStage.parse(stage)?.label;
    final desc = d.description.isNotEmpty ? d.description : d.shortDescription;
    final maxDescHeight = MediaQuery.sizeOf(context).height * 0.35;

    _sheet(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(d.name,
            style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (d.category != null)
            InfoChip(label: d.category!, icon: Icons.label_outline),
          InfoChip(label: '$nEx ejercicios', icon: Icons.fitness_center),
          InfoChip(label: '$nWo clases', icon: Icons.class_outlined),
          if (isSel && stageLabel != null)
            InfoChip(label: stageLabel, icon: Icons.timeline_rounded),
        ]),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxDescHeight),
          child: Scrollbar(
            thumbVisibility: true,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                desc,
                style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant),
              ),
            ),
          ),
        ),
      ]),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: isSel
                ? null
                : () async {
                    final (ok, chosenStage) =
                        await _askStageForDisease(d.name, null);
                    if (!ok || !mounted) return;
                    ref.read(selectedDiseaseIdProvider.notifier).select(d.id);
                    ref
                        .read(selectedDiseaseStageProvider.notifier)
                        .select(chosenStage);
                    Navigator.of(context).pop();
                    final msg = chosenStage == null
                        ? 'Ahora entrenas para: ${d.name}'
                        : 'Ahora entrenas para: ${d.name} ($chosenStage)';
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(msg)));
                  },
            child: Text(isSel ? 'Condición seleccionada' : 'Usar esta condición'),
          ),
          if (isSel) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final (ok, chosenStage) =
                    await _askStageForDisease(d.name, stage);
                if (!ok || !mounted) return;
                ref
                    .read(selectedDiseaseStageProvider.notifier)
                    .select(chosenStage);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(chosenStage == null
                      ? 'Estadio eliminado (todos los estadios)'
                      : 'Estadio actualizado: $chosenStage'),
                ));
              },
              icon: const Icon(Icons.timeline_rounded),
              label: const Text('Cambiar estadio'),
            ),
          ],
        ],
      ),
    );
  }

  // ───────────── Ejercicios ─────────────
  Widget _exercisesTab() {
    final sel = ref.watch(selectedDiseaseIdProvider);
    final stage = ref.watch(selectedDiseaseStageProvider);
    final userEquipment = ref.watch(selectedEquipmentProvider);
    return Column(children: [
      _filterRow(sel, stage, userEquipment),
      Expanded(
        child: AsyncView(
          value: ref.watch(exercisesProvider),
          builder: (list) {
            final items = list
                .where((e) =>
                    _match(e.name) ||
                    _match(e.description) ||
                    (e.isWarmup && _match('calentamiento')))
                .where((e) =>
                    _exerciseMatchesFilter(e, sel, stage, userEquipment))
                .toList();
            if (items.isEmpty) {
              return const _Empty(
                  icon: Icons.fitness_center,
                  text: 'No hay ejercicios disponibles');
            }
            return ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final e = items[i];
                final stageText = DiseaseStage.parse(e.recommendedStage)?.label;
                final meta = [
                  if (e.durationSeconds > 0) formatMinutes(e.durationSeconds),
                  difficultyLabel(e.difficulty),
                  if (e.sets > 0 && e.reps > 0)
                    '${e.sets}×${e.reps}'
                  else ...[
                    if (e.sets > 0) '${e.sets} series',
                    if (e.reps > 0) '${e.reps} reps',
                  ],
                  if (stageText != null) stageText,
                ].join(' · ');
                return _ContentCard(
                  leading:
                      _Thumb(url: e.thumbnailUrl, icon: Icons.fitness_center),
                  title: e.name,
                  subtitle: e.description,
                  meta: meta,
                  chips: [
                    if (e.isWarmup)
                      InfoChip(
                          label: 'Calentamiento',
                          icon: Icons.whatshot_outlined,
                          color: context.appColors.warning),
                  ],
                  onTap: () => _showExercise(e),
                );
              },
            );
          },
        ),
      ),
    ]);
  }

  void _showExercise(Exercise e) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    final warn = context.appColors.warning;
    _sheet(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(e.name,
          style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (e.isWarmup)
          InfoChip(
              label: 'Calentamiento',
              icon: Icons.whatshot_outlined,
              color: warn),
        if (e.durationSeconds > 0)
          InfoChip(
              label: formatMinutes(e.durationSeconds),
              icon: Icons.timer_outlined),
        InfoChip(
            label: difficultyLabel(e.difficulty),
            icon: Icons.bar_chart_rounded),
        if (e.sets > 0)
          InfoChip(label: '${e.sets} series', icon: Icons.repeat),
        if (e.reps > 0)
          InfoChip(label: '${e.reps} reps', icon: Icons.format_list_numbered),
        for (final eq in e.equipment)
          InfoChip(label: eq, icon: Icons.sports_gymnastics),
      ]),
      if (e.videoId != null) ...[
        const SizedBox(height: 16),
        _VideoSection(videoId: e.videoId!),
      ],
      if (e.description.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text(e.description,
            style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant)),
      ],
      _Bullets(title: 'Beneficios', items: e.benefits),
      _Bullets(title: 'Instrucciones', items: e.instructions, numbered: true),
      if (e.precautions.isNotEmpty || e.contraindications.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(top: 20),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: warn.withAlpha(30),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: warn.withAlpha(120)),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.warning_amber_rounded, color: warn),
              const SizedBox(width: 8),
              Text('Seguridad',
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            ]),
            _Bullets(title: 'Precauciones', items: e.precautions, top: 10),
            _Bullets(
                title: 'Contraindicaciones',
                items: e.contraindications,
                top: 10),
          ]),
        ),
      const SizedBox(height: 16),
      Text(
          'Información orientativa. Consulta con tu profesional sanitario antes de empezar.',
          style: t.bodySmall?.copyWith(color: c.onSurfaceVariant)),
    ]));
  }

  // ───────────── Clases ─────────────
  Widget _workoutsTab() {
    final sel = ref.watch(selectedDiseaseIdProvider);
    final stage = ref.watch(selectedDiseaseStageProvider);
    final userEquipment = ref.watch(selectedEquipmentProvider);
    final downloaded = ref.watch(offlineLibraryProvider).all();
    final canManage =
        ref.watch(currentUserProvider)?.role.canManageContent ?? false;
    final exercises = (canManage
                ? ref.watch(allExercisesProvider).valueOrNull
                : ref.watch(exercisesProvider).valueOrNull) ??
            const <Exercise>[];
    final byId = {
      for (final e in exercises) e.id: e
    };
    return Column(children: [
      _filterRow(sel, stage, userEquipment),
      Expanded(
        child: AsyncView(
          value: ref.watch(workoutsProvider),
          builder: (list) {
            final items = list
                .where((w) => _match(w.name) || _match(w.description))
                .where((w) =>
                    _workoutMatchesFilter(w, sel, stage, userEquipment, byId))
                .toList();
            if (items.isEmpty) {
              return const _Empty(
                  icon: Icons.class_outlined,
                  text: 'No hay clases disponibles');
            }
            return ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final w = items[i];
                final stageText = _workoutStageLabel(w, stage, byId);
                final meta = [
                  if (w.durationSeconds > 0) formatMinutes(w.durationSeconds),
                  difficultyLabel(w.difficulty),
                  '${w.items.length} ejercicios',
                  if (stageText != 'Todos') stageText,
                ].join(' · ');
                return _ContentCard(
                  leading:
                      _Thumb(url: w.thumbnailUrl, icon: Icons.class_rounded),
                  title: w.name,
                  subtitle: w.description,
                  meta: meta,
                  chips: [
                    if (downloaded.containsKey(w.id))
                      InfoChip(
                          label: 'Descargada',
                          icon: Icons.download_done_rounded,
                          color: context.appColors.success),
                  ],
                  onTap: () => _showWorkout(w),
                );
              },
            );
          },
        ),
      ),
    ]);
  }

  bool _stageCompatible(String? contentStage, String? selectedStage) =>
      matchesStage(contentStage, selectedStage);

  bool _matchesSingleEquipment(List<String> equipment, String target) {
    if (target == 'Sin material') {
      return equipment.isEmpty || equipment.contains('Sin material');
    }
    return equipment.contains(target);
  }

  bool _exerciseMatchesFilter(
    Exercise e,
    String? selected,
    String? selectedStage,
    Set<String>? userEquipment,
  ) {
    final hasSpecificSelected =
        selected != null && selected != kGeneralTrainingId;
    if (hasSpecificSelected && _onlyMine && !e.diseaseIds.contains(selected)) {
      return false;
    }
    if (_filterDiseaseId != null && !e.diseaseIds.contains(_filterDiseaseId)) {
      return false;
    }
    if (hasSpecificSelected &&
        _onlyMyStage &&
        !_stageCompatible(e.recommendedStage, selectedStage)) {
      return false;
    }
    if (userEquipment != null &&
        _onlyMyEquipment &&
        !matchesEquipment(e.equipment, userEquipment)) {
      return false;
    }
    if (_filterEquipment != null &&
        !_matchesSingleEquipment(e.equipment, _filterEquipment!)) {
      return false;
    }
    return true;
  }

  // Verifica si una clase coincide con la condición, estadio y/o material.
  bool _workoutMatchesFilter(
    Workout w,
    String? selected,
    String? selectedStage,
    Set<String>? userEquipment,
    Map<String, Exercise> byId,
  ) {
    final hasSpecificSelected =
        selected != null && selected != kGeneralTrainingId;
    if (hasSpecificSelected && _onlyMine && !w.diseaseIds.contains(selected)) {
      return false;
    }
    if (_filterDiseaseId != null && !w.diseaseIds.contains(_filterDiseaseId)) {
      return false;
    }

    if (hasSpecificSelected && _onlyMyStage && selectedStage != null) {
      if (w.recommendedStage != null) {
        if (!_stageCompatible(w.recommendedStage, selectedStage)) return false;
      } else if (w.items.isNotEmpty) {
        final anyStageOk = w.items.any((item) {
          final e = byId[item.exerciseId];
          return e != null && _stageCompatible(e.recommendedStage, selectedStage);
        });
        if (!anyStageOk) return false;
      }
    }

    if (userEquipment != null && _onlyMyEquipment && w.items.isNotEmpty) {
      final allEquipOk = w.items.every((item) {
        final e = byId[item.exerciseId];
        return e == null || matchesEquipment(e.equipment, userEquipment);
      });
      if (!allEquipOk) return false;
    }

    if (_filterEquipment != null) {
      if (w.items.isEmpty) {
        if (_filterEquipment != 'Sin material') return false;
      } else {
        final anyMatch = w.items.any((item) {
          final e = byId[item.exerciseId];
          return e != null &&
              _matchesSingleEquipment(e.equipment, _filterEquipment!);
        });
        if (!anyMatch) return false;
      }
    }

    return true;
  }

  String _workoutStageLabel(Workout w, String? stage, Map<String, Exercise> byId) {
    final direct = DiseaseStage.parse(w.recommendedStage);
    if (direct != null) return direct.label;

    final stages = <String>{};
    for (final item in w.items) {
      final e = byId[item.exerciseId];
      final parsed = DiseaseStage.parse(e?.recommendedStage);
      if (parsed != null) {
        stages.add(parsed.label);
      }
    }

    if (stages.isEmpty) return 'Todos';
    if (stages.length == 1) return stages.first;
    return 'Mixto';
  }

  // ───────────── Detalle de clase ─────────────
  void _showWorkout(Workout w) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    final stage = ref.read(selectedDiseaseStageProvider);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final canManage =
              sheetRef.watch(currentUserProvider)?.role.canManageContent ??
                  false;
          final exercisesAsync = canManage
              ? sheetRef.watch(allExercisesProvider)
              : sheetRef.watch(exercisesProvider);
          final exercises = exercisesAsync.valueOrNull ?? const <Exercise>[];
          final byId = {for (final e in exercises) e.id: e};
          final stageText = _workoutStageLabel(w, stage, byId);

          final videoIds = <String>[];
          final partNames = <String>[];
          var sumSeconds = 0;
          if (w.videoId != null) {
            videoIds.add(w.videoId!);
            partNames.add(w.name);
            sumSeconds = w.durationSeconds;
          } else {
            for (final item in w.items) {
              final e = byId[item.exerciseId];
              if (e == null || e.videoId == null) continue;
              videoIds.add(e.videoId!);
              partNames.add(e.name);
              sumSeconds += item.seconds ?? e.durationSeconds;
            }
          }

          final pick = videoIds.isEmpty
              ? null
              : DailyPick(
                  kind: 'workout',
                  id: w.id,
                  name: w.name,
                  description: w.description,
                  durationSeconds:
                      w.durationSeconds > 0 ? w.durationSeconds : sumSeconds,
                  restSeconds: w.restSeconds,
                  videoIds: videoIds,
                  partNames: partNames,
                );

          return DraggableScrollableSheet(
            initialChildSize: 0.85,
            minChildSize: 0.45,
            maxChildSize: 0.95,
            expand: false,
            builder: (context, scrollController) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(w.name,
                            style: t.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text(
                          [
                            if (w.durationSeconds > 0)
                              formatMinutes(w.durationSeconds),
                            difficultyLabel(w.difficulty),
                            '${w.items.length} ejercicios',
                            if (w.restSeconds > 0) '${w.restSeconds}s descanso',
                            'Estadio: $stageText',
                          ].join(' · '),
                          style: t.bodySmall?.copyWith(
                            color: c.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (w.description.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(w.description,
                              style: t.bodyLarge
                                  ?.copyWith(color: c.onSurfaceVariant)),
                        ],
                        if (w.items.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Text('Ejercicios de la clase',
                              style: t.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          if (exercisesAsync.isLoading && exercises.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else
                            for (var i = 0; i < w.items.length; i++)
                              () {
                                final item = w.items[i];
                                final e = byId[item.exerciseId];
                                final sec =
                                    item.seconds ?? e?.durationSeconds ?? 0;
                                final reps = item.reps ?? e?.reps ?? 0;
                                final sub = [
                                  if (sec > 0) formatMinutes(sec),
                                  if (reps > 0) '$reps reps',
                                  if (e?.recommendedStage != null)
                                    DiseaseStage.parse(e!.recommendedStage)
                                            ?.label ??
                                        e.recommendedStage!,
                                ].join(' · ');
                                return ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    radius: 14,
                                    backgroundColor: c.primaryContainer,
                                    child: Text(
                                      '${i + 1}',
                                      style: t.labelSmall?.copyWith(
                                        color: c.onPrimaryContainer,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    e?.name ?? 'Ejercicio sin publicar',
                                    style: t.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: e == null
                                          ? c.onSurfaceVariant
                                          : null,
                                    ),
                                  ),
                                  subtitle: sub.isEmpty ? null : Text(sub),
                                );
                              }(),
                        ],
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: FilledButton.icon(
                    onPressed: pick == null
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            this.context.push('/play', extra: pick);
                          },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      pick == null
                          ? 'Sin vídeo disponible aún'
                          : 'Empezar clase',
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ───────────── Utilidades ─────────────
  Widget _filterRow(
      String? sel, String? stage, Set<String>? userEquipment) {
    final diseases = ref.watch(diseasesProvider).valueOrNull ?? const <Disease>[];
    final hasSpecificSelected = sel != null && sel != kGeneralTrainingId;
    final name = hasSpecificSelected
        ? (diseases.where((d) => d.id == sel).firstOrNull?.name ??
            'mi condición')
        : null;
    final stageLabel =
        hasSpecificSelected ? DiseaseStage.parse(stage)?.label : null;
    final filterDiseaseName = _filterDiseaseId == null
        ? null
        : diseases.where((d) => d.id == _filterDiseaseId).firstOrNull?.name;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (sel == kGeneralTrainingId)
              const InfoChip(
                label: kGeneralTrainingLabel,
                icon: Icons.all_inclusive_rounded,
              ),
            if (name != null)
              FilterChip(
                label: Text('Solo para $name'),
                selected: _onlyMine,
                onSelected: (v) => setState(() {
                  _onlyMine = v;
                  if (v) _filterDiseaseId = null;
                }),
              ),
            if (stageLabel != null)
              FilterChip(
                label: Text('Solo para mi estadio ($stageLabel)'),
                selected: _onlyMyStage,
                onSelected: (v) => setState(() => _onlyMyStage = v),
              ),
            if (userEquipment != null)
              FilterChip(
                label: const Text('Con mi material'),
                selected: _onlyMyEquipment,
                onSelected: (v) => setState(() => _onlyMyEquipment = v),
              ),
            if (diseases.isNotEmpty && (!hasSpecificSelected || !_onlyMine))
              PopupMenuButton<String?>(
                tooltip: 'Filtrar por enfermedad',
                onSelected: (v) => setState(() => _filterDiseaseId = v),
                itemBuilder: (_) => [
                  const PopupMenuItem<String?>(
                    value: null,
                    child: Text('Todas las enfermedades'),
                  ),
                  for (final d in diseases)
                    PopupMenuItem<String?>(
                      value: d.id,
                      child: Text(d.name),
                    ),
                ],
                child: Chip(
                  avatar: const Icon(Icons.healing_outlined, size: 18),
                  label: Text(filterDiseaseName ?? 'Enfermedad: Todas'),
                  deleteIcon: _filterDiseaseId == null
                      ? null
                      : const Icon(Icons.close, size: 16),
                  onDeleted: _filterDiseaseId == null
                      ? null
                      : () => setState(() => _filterDiseaseId = null),
                ),
              ),
            PopupMenuButton<String?>(
              tooltip: 'Filtrar por material',
              onSelected: (v) => setState(() => _filterEquipment = v),
              itemBuilder: (_) => [
                const PopupMenuItem<String?>(
                  value: null,
                  child: Text('Todo el material'),
                ),
                for (final eq in kEquipmentOptions)
                  PopupMenuItem<String?>(
                    value: eq,
                    child: Text(eq),
                  ),
              ],
              child: Chip(
                avatar: const Icon(Icons.fitness_center_outlined, size: 18),
                label: Text(_filterEquipment ?? 'Material: Todos'),
                deleteIcon: _filterEquipment == null
                    ? null
                    : const Icon(Icons.close, size: 16),
                onDeleted: _filterEquipment == null
                    ? null
                    : () => setState(() => _filterEquipment = null),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _sheet(Widget child, {Widget? footer}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85, // empieza un poco más bajo
          minChildSize: 0.45, // se puede arrastrar hasta aquí
          maxChildSize: 0.95, // nunca más del 95 %
          expand: false,
          builder: (context, scrollController) {
            if (footer == null) {
              return SingleChildScrollView(
                controller: scrollController, // ← importante: el mismo controller
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: child,
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                    child: child,
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: footer,
                ),
              ],
            );
          },
        );
      },
    );
  }
}

// ───────────── Widgets de apoyo ─────────────
class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.chips,
    required this.onTap,
    this.meta,
    this.highlighted = false,
  });
  final Widget leading;
  final String title, subtitle;
  final String? meta;
  final List<Widget> chips;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: highlighted
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: c.primary, width: 2))
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: t.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              t.bodySmall?.copyWith(color: c.onSurfaceVariant)),
                    ],
                    if (meta != null && meta!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        meta!,
                        style: t.labelMedium?.copyWith(
                          color: c.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (chips.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: chips),
                    ],
                  ]),
            ),
            Icon(Icons.chevron_right, color: c.outline),
          ]),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({this.url, required this.icon});
  final String? url;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget fallback() => Container(
        color: c.primaryContainer,
        child: Icon(icon, size: 28, color: c.onPrimaryContainer));
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 64,
        height: 64,
        child: (url == null || url!.isEmpty)
            ? fallback()
            : Image.network(url!,
                fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback()),
      ),
    );
  }
}

class _Bullets extends StatelessWidget {
  const _Bullets({
      required this.title,
      required this.items,
      this.numbered = false,
      this.top = 20});
  final String title;
  final List<String> items;
  final bool numbered;
  final double top;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                    width: 22,
                    child: Text(numbered ? '${i + 1}.' : '•',
                        style: TextStyle(
                            color: c.primary, fontWeight: FontWeight.w800))),
                Expanded(child: Text(items[i], style: t.bodyMedium)),
              ],
            ),
          ),
      ]),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 48, color: c.outline),
        const SizedBox(height: 10),
        Text(text,
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(color: c.onSurfaceVariant)),
      ]),
    );
  }
}

class _VideoSection extends ConsumerWidget {
  const _VideoSection({
    required this.videoId,
    this.maxHeight = 220,
  });
  final String videoId;
  final double maxHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(videosProvider).isLoading;
    final video = ref.watch(videoByIdProvider(videoId));

    if (video == null) {
      return loading
          ? const _VideoPlaceholder(loading: true)
          : const _VideoPlaceholder(text: 'Vídeo no disponible');
    }
    if (video.downloadUrl.trim().isEmpty) {
      return const _VideoPlaceholder(text: 'El vídeo no tiene una URL válida');
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: AppVideoPlayer(
          key: ValueKey(video.downloadUrl),
          url: video.downloadUrl,
          forceAspectRatio: 16 / 9,
          maxHeight: maxHeight,
        ),
      ),
    );
  }
}

class _VideoPlaceholder extends StatelessWidget {
  const _VideoPlaceholder({this.text, this.loading = false});
  final String? text;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      height: 180,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: loading
          ? const CircularProgressIndicator()
          : Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.videocam_off_outlined, color: c.outline, size: 36),
              const SizedBox(height: 8),
              Text(text ?? '',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: c.onSurfaceVariant)),
            ]),
    );
  }
}