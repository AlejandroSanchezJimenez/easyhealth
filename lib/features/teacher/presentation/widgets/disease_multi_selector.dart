import 'package:flutter/material.dart';

import '../../../../core/utils/search_utils.dart';
import '../../../diseases/domain/disease.dart';

/// Selector múltiple de enfermedades con buscador y resumen visible de las
/// seleccionadas justo debajo del campo de búsqueda.
class DiseaseMultiSelector extends StatelessWidget {
  const DiseaseMultiSelector({
    super.key,
    required this.diseases,
    required this.selectedIds,
    required this.queryController,
    required this.onQueryChanged,
    required this.onToggle,
  });

  final List<Disease> diseases;
  final Set<String> selectedIds;
  final TextEditingController queryController;
  final VoidCallback onQueryChanged;
  final void Function(String diseaseId, bool selected) onToggle;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final q = queryController.text.trim();
    final filtered = q.isEmpty
        ? diseases
        : diseases.where((d) => containsNormalized(d.name, q)).toList();
    final byId = {for (final d in diseases) d.id: d};
    final selectedList = [
      for (final id in selectedIds)
        if (byId[id] != null) byId[id]!,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: queryController,
          onChanged: (_) => onQueryChanged(),
          decoration: InputDecoration(
            hintText: 'Buscar enfermedad...',
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            suffixIcon: q.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      queryController.clear();
                      onQueryChanged();
                    },
                  ),
          ),
        ),
        if (selectedList.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            'Seleccionadas (${selectedList.length})',
            style: t.labelMedium?.copyWith(
              color: c.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in selectedList)
                InputChip(
                  label: Text(d.name),
                  backgroundColor: c.primaryContainer,
                  labelStyle: TextStyle(
                    color: c.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                  deleteIconColor: c.onPrimaryContainer,
                  onDeleted: () => onToggle(d.id, false),
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: SingleChildScrollView(
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Ninguna enfermedad coincide con «$q».',
                      style: TextStyle(color: c.onSurfaceVariant),
                    ),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final d in filtered)
                        FilterChip(
                          label: Text(d.name),
                          selected: selectedIds.contains(d.id),
                          onSelected: (sel) => onToggle(d.id, sel),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}
