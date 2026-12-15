import 'package:flutter/foundation.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_tree.dart';

/// State of a JSON explorer that outlives its widget: open branches, search,
/// selection and an edit in progress.
///
/// Hold one per inspected value (per query, for instance) above anything
/// that disposes the explorer, such as a tab view: switching tabs or
/// queries then keeps what was open and the text being typed.
class JsonExplorerController extends ChangeNotifier {
  /// Creates a controller. Branches up to [autoExpandDepth] levels deep
  /// start open; 0 shows the first level closed.
  JsonExplorerController({this.autoExpandDepth = 0});

  /// Branch levels open until the user opens or closes one.
  final int autoExpandDepth;

  Object? _root;
  final _expanded = <String>{};
  final _collapsed = <String>{};
  bool _expandAll = false;

  String _query = '';
  List<JsonMatch> _matches = const [];
  Set<String> _searchOpen = const {};
  int _matchIndex = -1;

  String? _selectedId;
  List<Object>? _selectedPath;
  ({List<Object> path, int start})? _selectedChunk;

  bool _editing = false;
  Object? _editOriginal;
  String? _editError;
  String? _notice;

  /// Bumped on every change, so the explorer can cache its rows.
  int get revision => _revision;
  int _revision = 0;

  @override
  void notifyListeners() {
    _revision++;
    super.notifyListeners();
  }

  // ── Data ───────────────────────────────────────────────────────────────────

  /// The value shown, already converted to JSON-like data.
  Object? get root => _root;

  /// Sets the value shown. Called by the explorer when its data changes;
  /// does not notify, since the explorer rebuilds anyway.
  ///
  /// An edit stays open while the value it started from is unchanged, so a
  /// refetch that touches another field does not throw away the draft. When
  /// that value changed or disappeared, the edit closes with a [notice].
  ///
  /// [owner] identifies the explorer showing the value, so that a [detach]
  /// from an explorer being disposed cannot wipe what a newer one attached.
  void attach(Object? root, {Object? owner}) {
    _owner = owner;
    if (identical(root, _root)) return;
    _root = root;
    _revision++;
    if (_query.isNotEmpty) _runSearch(keepIndex: true);
    final chunk = _selectedChunk;
    if (chunk != null) {
      // A range past the end of a list that shrank no longer exists.
      final container = jsonValueAt(root, chunk.path).value;
      final count = switch (container) {
        final List<Object?> l => l.length,
        final Map<Object?, Object?> m => m.length,
        _ => 0,
      };
      if (count <= jsonChunkSize || chunk.start >= count) _clearSelection();
      return;
    }
    final path = _selectedPath;
    if (path == null) return;
    final at = jsonValueAt(root, path);
    if (!at.found) {
      if (_editing) _notice = 'The value was removed while you edited it.';
      _clearSelection();
      return;
    }
    if (_editing && at.value != _editOriginal) {
      _notice = 'The value changed while you edited it; the draft was '
          'dropped.';
      _stopEditing();
    }
  }

  // ── Expansion ──────────────────────────────────────────────────────────────

  /// Drops the value and the search results while no explorer shows them,
  /// so a controller kept per query does not hold a converted tree. The
  /// next [attach] rebuilds them; the search text, selection and draft stay.
  void detach(Object? owner) {
    if (!identical(owner, _owner)) return;
    _owner = null;
    _root = null;
    _revision++;
    _matches = const [];
    _matchSet = const {};
    _searchOpen = const {};
  }

  Object? _owner;

  /// Whether the branch or chunk [id], at [depth], shows its children.
  ///
  /// A branch the user closed stays closed, even when the search would open
  /// it; a new search text or stepping to a match inside reopens it.
  bool isOpen(String id, int depth) {
    if (_collapsed.contains(id)) return false;
    if (_searchOpen.contains(id)) return true;
    if (_expandAll || _expanded.contains(id)) return true;
    return depth < autoExpandDepth;
  }

  /// Opens or closes [row].
  void toggle(JsonRow row) {
    if (!row.expandable) return;
    if (row.open) {
      _expanded.remove(row.id);
      _collapsed.add(row.id);
    } else {
      _collapsed.remove(row.id);
      _expanded.add(row.id);
    }
    notifyListeners();
  }

  /// Opens every branch and chunk.
  void expandAll() {
    _expandAll = true;
    _collapsed.clear();
    notifyListeners();
  }

  /// Closes every branch, back to the first level.
  void collapseAll() {
    _expandAll = false;
    _expanded.clear();
    _collapsed.clear();
    _searchOpen = const {};
    // Branches open by default close too.
    if (autoExpandDepth > 0) {
      for (final row in flattenJson(_root, isOpen: isOpen)) {
        if (row.expandable) _collapsed.add(row.id);
      }
    }
    notifyListeners();
  }

  // ── Search ─────────────────────────────────────────────────────────────────

  /// The current search text.
  String get query => _query;

  /// Matching nodes, in display order.
  List<JsonMatch> get matches => _matches;

  /// Index of the current match in [matches], or -1.
  int get matchIndex => _matchIndex;

  /// Whether [id] matches the search.
  bool isMatch(String id) => _matchSet.contains(id);
  Set<String> _matchSet = const {};

  /// Searches keys and values; opens the branches holding matches and
  /// selects the first one.
  void search(String query) {
    if (query == _query) return;
    _query = query;
    _runSearch(keepIndex: false);
    // A new search text is a new intent: it reopens what it needs.
    _collapsed.removeAll(_searchOpen);
    notifyListeners();
  }

  /// Moves to the next match, wrapping around.
  void nextMatch() => _stepMatch(1);

  /// Moves to the previous match, wrapping around.
  void previousMatch() => _stepMatch(-1);

  void _stepMatch(int step) {
    // While editing, the selection is pinned: moving the counter alone
    // would make the two disagree.
    if (_matches.isEmpty || _editing) return;
    _matchIndex = (_matchIndex + step) % _matches.length;
    _selectMatch();
    notifyListeners();
  }

  void _runSearch({required bool keepIndex}) {
    final result = searchJson(_root, _query);
    _matches = result.matches;
    _matchSet = {for (final m in result.matches) m.id};
    _searchOpen = result.open;
    if (_matches.isEmpty) {
      _matchIndex = -1;
      return;
    }
    if (!keepIndex && !_editing) {
      _matchIndex = 0;
      _selectMatch();
    } else {
      // New data, or a search while editing: the selection stays where it
      // is, so the counter points at it when it is a match, nowhere
      // otherwise, and Next goes to the first match.
      _matchIndex = _matches.indexWhere((m) => m.id == _selectedId);
    }
  }

  void _selectMatch() {
    if (_editing) return;
    final match = _matches[_matchIndex];
    // Collapse all or a closed branch may hide it: reopen its way.
    _collapsed.removeAll(match.ancestors);
    _searchOpen = {..._searchOpen, ...match.ancestors};
    _selectedId = match.id;
    _selectedPath = match.path;
    _selectedChunk = null;
  }

  // ── Selection ──────────────────────────────────────────────────────────────

  /// The selected node id.
  String? get selectedId => _selectedId;

  /// Map keys and list indexes of the selected node; `null` for a chunk,
  /// which has no value of its own to show.
  List<Object>? get selectedPath => _selectedPath;

  /// Selects [row]. Ignored while editing, so a stray tap cannot drop a
  /// draft.
  void select(JsonRow row) {
    if (_editing) return;
    if (_selectedId == row.id) return;
    _selectedId = row.id;
    final isChunk = row.kind == JsonRowKind.chunk;
    _selectedPath = isChunk ? null : row.path;
    _selectedChunk = isChunk
        ? (
            path: row.path,
            start: int.parse(row.id.substring(row.id.lastIndexOf('/#') + 2))
          )
        : null;
    _notice = null;
    notifyListeners();
  }

  /// Clears the selection, any edit and the notice: what closing the
  /// detail bar does.
  void clearSelection() {
    _clearSelection();
    _notice = null;
    notifyListeners();
  }

  void _clearSelection() {
    _selectedId = null;
    _selectedPath = null;
    _selectedChunk = null;
    _stopEditing();
  }

  // ── Editing ────────────────────────────────────────────────────────────────

  /// Whether the selected value is being edited.
  bool get editing => _editing;

  /// The text being typed. The editor writes it on each keystroke without
  /// a rebuild, so it survives the explorer being disposed.
  String draft = '';

  /// Why the last save was refused.
  String? get editError => _editError;

  /// Something the user should know about the last edit, such as a draft
  /// dropped because the value changed.
  String? get notice => _notice;

  /// Starts editing the selected value, with [initialText] as the draft.
  void startEditing(String initialText) {
    final path = _selectedPath;
    if (path == null) return;
    _editing = true;
    _editOriginal = jsonValueAt(_root, path).value;
    draft = initialText;
    _editError = null;
    _notice = null;
    notifyListeners();
  }

  /// Shows why a save was refused, keeping the draft.
  void refuse(String reason) {
    _editError = reason;
    notifyListeners();
  }

  /// Closes the editor after a save or a cancel.
  void stopEditing() {
    _stopEditing();
    notifyListeners();
  }

  void _stopEditing() {
    _editing = false;
    _editOriginal = null;
    draft = '';
    _editError = null;
  }
}
