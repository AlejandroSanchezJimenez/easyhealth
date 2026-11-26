import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/search_utils.dart';
import '../../../../shared/widgets/async_view.dart';
import '../../../auth/auth_providers.dart';
import '../../../auth/domain/app_user.dart';
import '../../../diseases/diseases_providers.dart';
import '../../../diseases/domain/disease.dart';
import '../widgets/content_actions.dart';
import '../widgets/status_chip.dart';
import '../widgets/teacher_search_field.dart';

class TeacherDiseasesPage extends ConsumerStatefulWidget {
  const TeacherDiseasesPage({super.key});

  @override
  ConsumerState<TeacherDiseasesPage> createState() =>
      _TeacherDiseasesPageState();
}

class _TeacherDiseasesPageState extends ConsumerState<TeacherDiseasesPage> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(allDiseasesProvider);
    final isAdmin = ref.watch(currentUserProvider)?.role == UserRole.admin;
    final q = _query.text.trim();

    return Scaffold(
      body: AsyncView(
        value: async,
        builder: (list) {
          if (list.isEmpty) {
            return const Center(
                child: Text('No hay enfermedades. Crea la primera.'));
          }
          final filtered = q.isEmpty
              ? list
              : list
                  .where((d) =>
                      containsNormalized(d.name, q) ||
                      containsNormalized(d.shortDescription, q) ||
                      containsNormalized(d.category ?? '', q))
                  .toList();

          return Column(
            children: [
              TeacherSearchField(
                controller: _query,
                hintText: 'Buscar enfermedad...',
                onChanged: (_) => setState(() {}),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'Ninguna enfermedad coincide con «${_query.text.trim()}».',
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
                          final d = filtered[i];
                          void openActions() =>
                              _openActions(context, ref, d, isAdmin);
                          return Card(
                            child: ListTile(
                              title: Text(d.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                d.shortDescription.isNotEmpty
                                    ? d.shortDescription
                                    : d.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  StatusChip(status: d.status),
                                  IconButton(
                                    icon: const Icon(Icons.more_vert),
                                    tooltip: 'Acciones',
                                    onPressed: openActions,
                                  ),
                                ],
                              ),
                              onTap: () =>
                                  context.push('/teacher/diseases/${d.id}'),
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
        onPressed: () => context.push('/teacher/diseases/new'),
        icon: const Icon(Icons.add),
        label: const Text('Nueva'),
      ),
    );
  }

  void _openActions(
      BuildContext context, WidgetRef ref, Disease d, bool isAdmin) {
    showContentActionsSheet(
      context: context,
      title: d.name,
      status: d.status,
      canDelete: isAdmin,
      onEdit: () => context.push('/teacher/diseases/${d.id}'),
      onSetStatus: (s) => ref.read(diseaseRemoteProvider).setStatus(d.id, s),
      onDelete: () => ref.read(diseaseRemoteProvider).delete(d.id),
    );
  }
}
