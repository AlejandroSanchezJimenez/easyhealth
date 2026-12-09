import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors_ext.dart';
import '../../../../core/utils/search_utils.dart';
import '../../../../shared/widgets/async_view.dart';
import '../../../../shared/widgets/info_chip.dart';
import '../../../auth/auth_providers.dart';
import '../../../auth/domain/app_user.dart';
import '../../../diseases/diseases_providers.dart';
import '../../../exercises/domain/exercise.dart';
import '../../../exercises/exercises_providers.dart';
import '../../../profile/equipment_provider.dart';
import '../widgets/content_actions.dart';
import '../widgets/status_chip.dart';
import '../widgets/teacher_search_field.dart';

class TeacherExercisesPage extends ConsumerStatefulWidget {
  const TeacherExercisesPage({super.key});

  @override
  ConsumerState<TeacherExercisesPage> createState() =>
      _TeacherExercisesPageState();
}

class _TeacherExercisesPageState extends ConsumerState<TeacherExercisesPage> {
  final _query = TextEditingController();
  String? _filterDiseaseId;
  String? _filterEquipment;
  bool _onlyWarmup = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _matchesEquipmentFilter(List<String> equipment, String target) {
    if (target == 'Sin material') {
      return equipment.isEmpty || equipment.contains('Sin material');
    }
    return equipment.contains(target);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(allExercisesProvider);
    final diseases = ref.watch(allDiseasesProvider).valueOrNull ?? const [];
    final diseaseName = {for (final d in diseases) d.id: d.name};
    final isAdmin = ref.watch(currentUserProvider)?.role == UserRole.admin;
    final q = _query.text.trim();

    return Scaffold(
      body: AsyncView(
        value: async,
        builder: (list) {
          if (list.isEmpty) {
            return const Center(
                child: Text('No hay ejercicios. Crea el primero.'));
          }
          final filtered = list.where((e) {
            if (_onlyWarmup && !e.isWarmup) return false;
            if (_filterDiseaseId != null &&
                !e.diseaseIds.contains(_filterDiseaseId)) {
              return false;
            }
            if (_filterEquipment != null &&
                !_matchesEquipmentFilter(e.equipment, _filterEquipment!)) {
              return false;
            }
            if (q.isEmpty) return true;
            final enf =
                e.diseaseIds.map((id) => diseaseName[id] ?? id).join(' ');
            return containsNormalized(e.name, q) ||
                containsNormalized(e.description, q) ||
                containsNormalized(enf, q) ||
                (e.isWarmup && containsNormalized('calentamiento', q));
          }).toList();

          return Column(
            children: [
              TeacherSearchField(
                controller: _query,
                hintText: 'Buscar ejercicio o enfermedad...',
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
                      FilterChip(
                        avatar: const Icon(Icons.whatshot_outlined, size: 18),
                        label: const Text('Calentamiento'),
                        selected: _onlyWarmup,
                        onSelected: (v) => setState(() => _onlyWarmup = v),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'Ningún ejercicio coincide con los filtros actuales.',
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
                          final e = filtered[i];
                          final enf = e.diseaseIds
                              .map((id) => diseaseName[id] ?? id)
                              .join(', ');
                          void openActions() =>
                              _openActions(context, ref, e, isAdmin);
                          final warn = context.appColors.warning;
                          return Card(
                            color: e.isWarmup ? warn.withAlpha(24) : null,
                            shape: e.isWarmup
                                ? RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(color: warn.withAlpha(110)),
                                  )
                                : null,
                            child: ListTile(
                              title: Text(
                                e.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    [
                                      if (enf.isNotEmpty) enf,
                                      if (e.durationSeconds > 0)
                                        formatMinutes(e.durationSeconds),
                                      difficultyLabel(e.difficulty),
                                      if (e.videoId != null) 'Con vídeo',
                                    ].join(' · '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (e.isWarmup) ...[
                                    const SizedBox(height: 6),
                                    InfoChip(
                                      label: 'Calentamiento',
                                      icon: Icons.whatshot_outlined,
                                      color: warn,
                                    ),
                                  ],
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  StatusChip(status: e.status),
                                  IconButton(
                                    icon: const Icon(Icons.more_vert),
                                    tooltip: 'Acciones',
                                    onPressed: openActions,
                                  ),
                                ],
                              ),
                              onTap: () =>
                                  context.push('/teacher/exercises/${e.id}'),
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
        onPressed: () => context.push('/teacher/exercises/new'),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo'),
      ),
    );
  }

  void _openActions(
      BuildContext context, WidgetRef ref, Exercise e, bool isAdmin) {
    showContentActionsSheet(
      context: context,
      title: e.name,
      status: e.status,
      canDelete: isAdmin,
      onEdit: () => context.push('/teacher/exercises/${e.id}'),
      onSetStatus: (s) => ref.read(exerciseRemoteProvider).setStatus(e.id, s),
      onDelete: () => ref.read(exerciseRemoteProvider).delete(e.id),
    );
  }
}
