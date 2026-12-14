part of 'note_provider.dart';

class LinkedItemUnavailable implements Exception {
  const LinkedItemUnavailable(this.message);

  final String message;
}

extension NoteProviderLinks on NoteProvider {
  /// Called inside the item's transaction. Deltas preserve changes made
  /// elsewhere to links the user left alone.
  void writeItemLinks(ItemNoteDraft draft, String type, String itemId) {
    if (!_db.entities.exists(type, itemId)) {
      throw const LinkedItemUnavailable(
          'Questo elemento non è più disponibile.');
    }
    for (final id in draft.added) {
      if (_db.notes.byId(id) == null) {
        throw const LinkedItemUnavailable(
          'Una nota selezionata non è più disponibile. Rimuovi il collegamento e riprova.',
        );
      }
      _insertLink(id, type, itemId);
    }
    for (final id in draft.removed) {
      _deleteLink(NoteLink.idFor(id, type, itemId));
    }
  }

  void _insertLink(String noteId, String type, String entityId) {
    final id = NoteLink.idFor(noteId, type, entityId);
    if (_db.notes.linkById(id) != null) return;
    final now = DateTime.now();
    final deleted = _db.meta.get('deleted:note_link:$id');
    final deletedVersion = int.tryParse(deleted?.split(',').first ?? '') ?? 0;
    final pendingVersion = _db.outbox.pendingClock('note_link', id)?.$1 ?? 0;
    final link = NoteLink(
      id: id,
      noteId: noteId,
      entityType: type,
      entityId: entityId,
      version:
          (deletedVersion > pendingVersion ? deletedVersion : pendingVersion) +
              1,
      createdAt: now,
      updatedAt: now,
    );
    final payload = link.toParams();
    _db.notes.insertLink(payload);
    _enqueueLink(id, link.version, now, payload);
  }

  void _deleteLink(String id) {
    final row = _db.notes.linkById(id);
    if (row == null) return;
    final version = (row['version'] as int? ?? 1) + 1;
    final now = DateTime.now();
    _db.notes.deleteLink(id);
    _db.meta
        .set('deleted:note_link:$id', '$version,${now.millisecondsSinceEpoch}');
    _enqueueLink(id, version, now, null);
  }

  void _enqueueLink(
      String id, int version, DateTime now, Map<String, Object?>? payload) {
    _db.outbox.enqueue(
      operationId: NoteProvider._uuid.v4(),
      entity: 'note_link',
      entityId: id,
      operation: payload == null ? 'delete' : 'upsert',
      version: version,
      updatedAt: now.millisecondsSinceEpoch,
      payload: payload ?? const {},
    );
  }
}
