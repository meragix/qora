import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/explorer_controller.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_explorer.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_tree.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// Values taller than this scroll inside the detail bar.
const _maxValueHeight = 120.0;

/// The selected node under the tree: its path and type, the whole value,
/// copy actions, and the editor of a leaf.
///
/// Selecting is separate from editing so a tap never changes data; on a
/// touch screen, this bar is also where copy lives, since there is no
/// hover.
class NodeDetail extends StatelessWidget {
  /// Creates the bar.
  const NodeDetail({
    super.key,
    required this.controller,
    required this.onEdit,
    required this.copied,
    required this.onCopy,
  });

  /// The explorer state.
  final JsonExplorerController controller;

  /// Applies an edit; `null` when the data is read only.
  final JsonEditCallback? onEdit;

  /// What was just copied (`value` or `path`), to confirm it.
  final String? copied;

  /// Puts text on the clipboard and records what it was.
  final void Function(String text, String what) onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    final colors = theme.colors;
    final path = controller.selectedPath;
    final notice = controller.notice;
    final at = path == null ? null : jsonValueAt(controller.root, path);
    // The selection is checked against new data on attach; a value not
    // found here only means the bar shows nothing for it.
    final found = at?.found ?? false;
    final value = at?.value;
    final isLeaf = value is! Map && value is! List;
    final canEdit = onEdit != null &&
        path != null &&
        isLeaf &&
        (value is! double || value.isFinite);

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 8),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (notice != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    notice,
                    style: theme.text.small.copyWith(color: colors.warning),
                  ),
                ),
                if (path == null)
                  ExplorerIconButton(
                    icon: LucideIcons.x,
                    tooltip: 'Dismiss',
                    onTap: controller.clearSelection,
                  ),
              ],
            ),
          if (path != null && found) ...[
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: path.isEmpty ? 'value' : formatJsonPath(path),
                        style:
                            theme.text.code.copyWith(color: colors.textPrimary),
                      ),
                      TextSpan(
                        text: '  ${describeJsonValue(value)}',
                        style:
                            theme.text.small.copyWith(color: colors.textMuted),
                      ),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!controller.editing) ...[
                  ExplorerIconButton(
                    icon: copied == 'value'
                        ? LucideIcons.check
                        : LucideIcons.copy,
                    tooltip: copied == 'value' ? 'Copied' : 'Copy value',
                    onTap: () => onCopy(jsonCopyText(value), 'value'),
                  ),
                  ExplorerIconButton(
                    icon:
                        copied == 'path' ? LucideIcons.check : LucideIcons.link,
                    tooltip: copied == 'path' ? 'Copied' : 'Copy path',
                    onTap: path.isEmpty
                        ? null
                        : () => onCopy(formatJsonPath(path), 'path'),
                  ),
                  if (canEdit)
                    ExplorerIconButton(
                      icon: LucideIcons.pencil,
                      tooltip: 'Edit value',
                      onTap: () => controller.startEditing(
                        value is String ? value : jsonCopyText(value),
                      ),
                    ),
                ],
                ExplorerIconButton(
                  icon: LucideIcons.x,
                  tooltip: controller.editing ? 'Cancel edit' : 'Close',
                  onTap: controller.editing
                      ? controller.stopEditing
                      : controller.clearSelection,
                ),
              ],
            ),
            if (controller.editing)
              _Editor(
                key: ValueKey(controller.selectedId),
                controller: controller,
                original: value,
                onEdit: onEdit!,
              )
            else
              // A branch shows as capped JSON: its rows are already in the
              // tree, but a bar with only a size reads as empty. Copy value
              // still copies the whole branch.
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: _maxValueHeight),
                child: SingleChildScrollView(
                  child: SelectableText(
                    isLeaf
                        ? (value is String ? value : jsonCopyText(value))
                        : jsonPreviewText(value),
                    style:
                        theme.text.code.copyWith(color: colors.textSecondary),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// A short type and size, such as `String, 12 chars` or `List, 3 items`.
String describeJsonValue(Object? value) => switch (value) {
      null => 'null',
      final String s => 'String, ${s.length} chars',
      final Map<Object?, Object?> m => 'Map, ${m.length} keys',
      final List<Object?> l => 'List, ${l.length} items',
      _ => value.runtimeType.toString(),
    };

/// The editor of the selected leaf, by type: two choices for a bool, a
/// field otherwise (multi-line for a string that has line breaks).
class _Editor extends StatefulWidget {
  const _Editor({
    super.key,
    required this.controller,
    required this.original,
    required this.onEdit,
  });

  final JsonExplorerController controller;
  final Object? original;
  final JsonEditCallback onEdit;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final TextEditingController _text =
      TextEditingController(text: widget.controller.draft);

  // The tree holds focus when Edit is tapped, so autofocus would be
  // ignored: ask for it once the editor is laid out.
  final _focus = FocusNode(debugLabel: 'JsonExplorer editor');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  bool get _multiline =>
      widget.original is String && (widget.original! as String).contains('\n');

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _save() {
    final Object? value;
    try {
      value = parseLeaf(_text.text, widget.original);
    } on FormatException catch (e) {
      widget.controller.refuse(
        e.message.startsWith('Enter')
            ? e.message
            : 'Enter a number, true, false, null or a quoted string.',
      );
      return;
    }
    _apply(value);
  }

  void _apply(Object? value) {
    final path = widget.controller.selectedPath;
    if (path == null) return;
    final error = widget.onEdit(path, value);
    if (error == null) {
      widget.controller.stopEditing();
    } else {
      widget.controller.refuse(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    final colors = theme.colors;
    final error = widget.controller.editError;
    final original = widget.original;

    final Widget input;
    if (original is bool) {
      input = CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape):
              widget.controller.stopEditing,
        },
        child: Focus(
            focusNode: _focus,
            child: Row(
              children: [
                for (final choice in [true, false])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('$choice', style: theme.text.code),
                      selected: choice == original,
                      // Writing the same value would still drop a restore point.
                      onSelected: (_) => choice == original
                          ? widget.controller.stopEditing()
                          : _apply(choice),
                    ),
                  ),
              ],
            )),
      );
    } else {
      input = CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape):
              widget.controller.stopEditing,
          const SingleActivator(LogicalKeyboardKey.enter, meta: true): _save,
          const SingleActivator(LogicalKeyboardKey.enter, control: true): _save,
        },
        child: TextField(
          controller: _text,
          focusNode: _focus,
          minLines: _multiline ? 2 : 1,
          maxLines: _multiline ? 6 : 1,
          // A text keyboard, not a number pad: a number can be replaced by
          // null or a quoted string, and the iOS pad has no minus key.
          keyboardType:
              _multiline ? TextInputType.multiline : TextInputType.text,
          textInputAction:
              _multiline ? TextInputAction.newline : TextInputAction.done,
          onChanged: (text) => widget.controller.draft = text,
          onSubmitted: _multiline ? null : (_) => _save(),
          style: theme.text.code.copyWith(color: colors.textPrimary),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: colors.inputBackground,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            border: OutlineInputBorder(
              borderSide: BorderSide(color: colors.inputBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: error == null ? colors.inputBorder : colors.danger,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: error == null ? colors.accent : colors.danger,
              ),
            ),
          ),
        ),
      );
    }

    final hint = original is String
        ? 'Saved as a string.'
        : original is bool
            ? null
            : 'A JSON value: 42, true, "text" or null.';

    return Padding(
      padding: const EdgeInsets.only(top: 6, right: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          input,
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  error ?? hint ?? '',
                  style: theme.text.small.copyWith(
                    color: error == null ? colors.textMuted : colors.danger,
                  ),
                ),
              ),
              TextButton(
                onPressed: widget.controller.stopEditing,
                child: const Text('Cancel'),
              ),
              if (original is! bool)
                FilledButton(
                  onPressed: _save,
                  child: const Text('Save'),
                ),
            ],
          ),
          Text(
            'Edits change the cache only, not the server.',
            style: theme.text.smallMuted,
          ),
        ],
      ),
    );
  }
}
