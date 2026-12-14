import 'package:flutter/foundation.dart';

import 'domain/note_link.dart';

class ItemNoteDraft extends ChangeNotifier {
  ItemNoteDraft(Iterable<NoteLink> links)
      : _original = {for (final link in links) link.noteId},
        _linked = {for (final link in links) link.noteId};

  final Set<String> _original;
  final Set<String> _linked;
  Iterable<String> get linked => _linked;
  Set<String> get added => _linked.difference(_original);
  Set<String> get removed => _original.difference(_linked);
  bool get changed => !setEquals(_linked, _original);

  void link(String id) {
    if (_linked.add(id)) notifyListeners();
  }

  void unlink(String id) {
    if (_linked.remove(id)) notifyListeners();
  }
}
