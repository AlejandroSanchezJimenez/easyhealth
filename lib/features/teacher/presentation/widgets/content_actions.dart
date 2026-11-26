import 'package:flutter/material.dart';

import '../../../../shared/models/content_status.dart';

/// Hoja de acciones compartida para enfermedades, ejercicios y clases del maestro.
void showContentActionsSheet({
  required BuildContext context,
  required String title,
  required ContentStatus status,
  required bool canDelete,
  required VoidCallback onEdit,
  required Future<void> Function(ContentStatus) onSetStatus,
  required Future<void> Function() onDelete,
}) {
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Editar'),
            onTap: () {
              Navigator.pop(ctx);
              onEdit();
            },
          ),
          if (status != ContentStatus.published)
            ListTile(
              leading: const Icon(Icons.publish_outlined),
              title: const Text('Publicar'),
              onTap: () async {
                Navigator.pop(ctx);
                await onSetStatus(ContentStatus.published);
              },
            ),
          if (status == ContentStatus.published)
            ListTile(
              leading: const Icon(Icons.unpublished_outlined),
              title: const Text('Pasar a borrador'),
              onTap: () async {
                Navigator.pop(ctx);
                await onSetStatus(ContentStatus.draft);
              },
            ),
          if (status != ContentStatus.archived)
            ListTile(
              leading: const Icon(Icons.archive_outlined),
              title: const Text('Archivar'),
              onTap: () async {
                Navigator.pop(ctx);
                await onSetStatus(ContentStatus.archived);
              },
            ),
          if (canDelete)
            ListTile(
              leading: Icon(Icons.delete_outline,
                  color: Theme.of(ctx).colorScheme.error),
              title: Text(
                'Eliminar',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDeleteContent(
                  context: context,
                  title: title,
                  onDelete: onDelete,
                );
              },
            ),
        ],
      ),
    ),
  );
}

Future<void> _confirmDeleteContent({
  required BuildContext context,
  required String title,
  required Future<void> Function() onDelete,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Eliminar «$title»'),
      content: const Text(
        'Esta acción eliminará el elemento de forma permanente y no se puede deshacer.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(ctx).colorScheme.error,
            foregroundColor: Theme.of(ctx).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await onDelete();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('«$title» eliminado')),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo eliminar. Comprueba tus permisos o conexión.')),
      );
    }
  }
}
