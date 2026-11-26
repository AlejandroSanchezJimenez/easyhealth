import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/search_utils.dart';
import '../../../../shared/widgets/async_view.dart';
import '../../../../shared/widgets/info_chip.dart';
import '../../../auth/auth_providers.dart';
import '../../../auth/domain/app_user.dart';
import '../../../diseases/diseases_providers.dart';
import '../../../exercises/domain/exercise.dart';
import '../../../exercises/exercises_providers.dart';
import '../../../profile/equipment_provider.dart';
import '../../../workouts/domain/workout.dart';
import '../../../workouts/workouts_providers.dart';
import '../widgets/content_actions.dart';
import '../widgets/status_chip.dart';
import '../widgets/teacher_search_field.dart';

class TeacherWorkoutsPage extends ConsumerStatefulWidget {
  const TeacherWorkoutsPage({super.key});

  @override
  ConsumerState<TeacherWorkoutsPage> createState() =>
      _TeacherWorkoutsPageState();
}

class _TeacherWorkoutsPageState extends ConsumerState<TeacherWorkoutsPage> {
  final _query = TextEditingController();
  String? _filterDiseaseId;
  String? _filterEquipment;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _matchesEquipmentFilter(
      Workout w, Map<String, Exercise> byId, String target) {
    if (w.items.isEmpty) return target == 'Sin material';
    return w.items.any((item) {
      final e = byId[item.exerciseId];
      if (e == null) return false;
      if (target == 'Sin material') {
        return e.equipment.isEmpty || e.equipment.contains('Sin material');
      }
      return e.equipment.contains(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(allWorkoutsProvider);
    final diseases = ref.watch(allDiseasesProvider).valueOrNull ?? const [];
    final diseaseName = {for (final d in diseases) d.id: d.name};
    final exercises =
        ref.watch(allExercisesProvider).valueOrNull ?? const <Exercise>[];
    final byId = {for (final e in exercises) e.id: e};
    final isAdmin = ref.watch(currentUserProvider)?.role == UserRole.admin;
    final q = _query.text.trim();

    return Scaffold(
      body: AsyncView(
        value: async,
        builder: (list) {
          if (list.isEmpty) {
            return const Center(child: Text('No hay clases. Crea la primera.'));
          }
          final filtered = list.where((w) {
            if (_filterDiseaseId != null &&
                !w.diseaseIds.contains(_filterDiseaseId)) {
              return false;
            }
            if (_filterEquipment != null &&
                !_matchesEquipmentFilter(w, byId, _filterEquipment!)) {
              return false;
            }
            if (q.isEmpty) return true;
            return containsNormalized(w.name, q) ||
                containsNormalized(w.description, q);
          }).toList();

          return Column(
            children: [
              TeacherSearchField(
                controller: _query,
                hintText: 'Buscar clase...',
                onChanged: (_) => setState(() {}),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (diseases.isNotEmpty)
                        PopupMenuButton<String?>(
                          tooltip: 'Filtrar por enfermedad',
                          onSelected: (v) =>
                              setState(() => _filterDiseaseId = v),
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
                            avatar:
                                const Icon(Icons.healing_outlined, size: 18),
                            label: Text(_filterDiseaseId == null
                                ? 'Enfermedad: Todas'
                                : (diseaseName[_filterDiseaseId] ??
                                    'Enfermedad')),
                            deleteIcon: _filterDiseaseId == null
                                ? null
                                : const Icon(Icons.close, size: 16),
                            onDeleted: _filterDiseaseId == null
                                ? null
                                : () =>
                                    setState(() => _filterDiseaseId = null),
                          ),
                        ),
                      PopupMenuButton<String?>(
                        tooltip: 'Filtrar por material',
                        onSelected: (v) =>
                            setState(() => _filterEquipment = v),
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
                          avatar: const Icon(Icons.fitness_center_outlined,
                              size: 18),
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
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'Ninguna clase coincide con los filtros actuales.',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final w = filtered[i];
                          void openActions() =>
                              _openActions(context, ref, w, isAdmin);
                          return Card(
                            child: ListTile(
                              title: Text(w.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                [
                                  '${w.items.length} ejercicios',
                                  if (w.durationSeconds > 0)
                                    formatMinutes(w.durationSeconds),
                                  difficultyLabel(w.difficulty),
                                ].join(' · '),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  StatusChip(status: w.status),
                                  IconButton(
                                    icon: const Icon(Icons.more_vert),
                                    tooltip: 'Acciones',
                                    onPressed: openActions,
                                  ),
                                ],
                              ),
                              onTap: () =>
                                  context.push('/teacher/workouts/${w.id}'),
                              onLongPress: openActions,
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/teacher/workouts/new'),
        icon: const Icon(Icons.add),
        label: const Text('Nueva'),
      ),
    );
  }

  void _openActions(
      BuildContext context, WidgetRef ref, Workout w, bool isAdmin) {
    showContentActionsSheet(
      context: context,
      title: w.name,
      status: w.status,
      canDelete: isAdmin,
      onEdit: () => context.push('/teacher/workouts/${w.id}'),
      onSetStatus: (s) => ref.read(workoutRemoteProvider).setStatus(w.id, s),
      onDelete: () => ref.read(workoutRemoteProvider).delete(w.id),
    );
  }
}
