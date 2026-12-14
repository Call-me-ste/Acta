import 'package:flutter/material.dart';

import '../shared/motion.dart';
import '../../features/notes/domain/note.dart';
import '../../features/notes/note_provider.dart';
import '../../theme/design_tokens.dart';
import 'note_editor_navigation.dart';

/// Apre le note collegate dal dettaglio di un evento o di un To do.
class NoteLinksIndicator extends StatelessWidget {
  const NoteLinksIndicator({
    super.key,
    required this.noteProvider,
    required this.entityType,
    required this.entityId,
  });

  final NoteProvider noteProvider;

  /// `event` oppure `todo`.
  final String entityType;
  final String entityId;

  Future<void> _apri(BuildContext context) async {
    final note = [
      for (final link in noteProvider.linksOfEntity(entityType, entityId))
        if (noteProvider.byId(link.noteId) != null)
          noteProvider.byId(link.noteId)!,
    ];
    final scelta = await showActaDialog<Note>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Note collegate'),
        children: [
          for (final n in note)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, n),
              child: Row(
                children: [
                  const Icon(Icons.sticky_note_2_outlined,
                      size: AppSpacing.iconSmall),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      n.title.trim().isEmpty ? 'Senza titolo' : n.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (scelta == null || !context.mounted) return;
    await openNoteEditor(context, noteProvider, scelta);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: noteProvider,
      builder: (context, _) {
        final quante = noteProvider
            .linksOfEntity(entityType, entityId)
            .where((link) => noteProvider.byId(link.noteId) != null)
            .length;
        if (quante == 0) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('note-collegate'),
            onPressed: () => _apri(context),
            icon: const Icon(
              Icons.sticky_note_2_outlined,
              size: AppSpacing.iconSmall,
            ),
            label: Text('Note collegate ($quante)'),
          ),
        );
      },
    );
  }
}
