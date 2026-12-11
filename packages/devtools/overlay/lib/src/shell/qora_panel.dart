import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/shell/panel_body.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/shell/panel_keyboard.dart';
import 'package:qora_devtools_overlay/src/shell/panel_header.dart';
import 'package:qora_devtools_overlay/src/shell/shell_geometry.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_overlay/src/design/responsive.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_search_focus.dart';

/// The DevTools panel and its placement.
///
/// Below [kMobileBreakpoint] it is a sheet that snaps to [sheetSnaps] and
/// closes when dragged down. On larger screens it docks to the edge chosen
/// in [ShellSettings.dock] and resizes by dragging its inner edge. Either
/// way it sits above the keyboard, pads the screen edges it touches, and
/// covers only its own rect, so the rest of the app stays usable.
class QoraPanel extends StatefulWidget {
  const QoraPanel({super.key, required this.onClose, required this.settings});

  final VoidCallback onClose;

  /// Placement and size, kept by the host across openings.
  final ShellSettings settings;

  /// The panel surface, for tests.
  static const surfaceKey = ValueKey('qora-panel-surface');

  /// The drag handle of the phone sheet, for tests.
  static const sheetHandleKey = ValueKey('qora-panel-sheet-handle');

  /// The resize edge of the docked panel, for tests.
  static const resizeHandleKey = ValueKey('qora-panel-resize-handle');

  @override
  State<QoraPanel> createState() => _QoraPanelState();
}

class _QoraPanelState extends State<QoraPanel> {
  /// True while a finger or the mouse moves the panel: it then follows
  /// without animation.
  bool _dragging = false;

  /// Phone or desktop, from the last build; read by the content entry.
  bool _isPhone = false;

  /// Height the sheet may use, from the last build; converts drag pixels
  /// into fractions.
  double _sheetSpace = 1;

  /// Size of the screen above the keyboard, from the last build.
  Size _area = Size.zero;

  /// Rebuilds the content entry, which does not rebuild with this widget.
  final _contentRebuild = ValueNotifier(0);

  /// Moves the content [Overlay] instead of recreating it when the layout
  /// switches between sheet and docked panel, so focus and tab state stay.
  final _overlayKey = GlobalKey();

  /// Target of the `/` shortcut.
  final _search = QuerySearchFocus();

  ShellSettings get _settings => widget.settings;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettings);
  }

  @override
  void didUpdateWidget(QoraPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings) {
      oldWidget.settings.removeListener(_onSettings);
      widget.settings.addListener(_onSettings);
    }
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettings);
    _search.dispose();
    _contentRebuild.dispose();
    super.dispose();
  }

  void _onSettings() {
    setState(() {});
    _contentRebuild.value++;
  }

  bool get _isExpanded => _isPhone
      ? _settings.sheetFraction >= 1
      : clampDockedExtent(_settings.dock, _area, _settings.dockedExtent) >=
          maxDockedExtent(_settings.dock, _area);

  void _toggleExpand() {
    if (_isPhone) {
      _settings.sheetFraction = _isExpanded ? 0.7 : 1;
    } else {
      _settings.dockedExtent =
          _isExpanded ? null : maxDockedExtent(_settings.dock, _area);
    }
  }

  Widget _buildContent(BuildContext context) {
    return Column(
      children: [
        PanelHeader(
          onClose: widget.onClose,
          isExpanded: _isExpanded,
          onToggleExpand: _toggleExpand,
          dock: _isPhone ? null : _settings.dock,
          onDockChanged: (dock) => _settings.dock = dock,
        ),
        const Divider(height: 1),
        const Expanded(child: PanelBody()),
      ],
    );
  }

  // Phone sheet

  void _onSheetDrag(DragUpdateDetails d) {
    setState(() => _dragging = true);
    _settings.sheetFraction =
        (_settings.sheetFraction - d.delta.dy / _sheetSpace).clamp(0.05, 1.0);
  }

  void _onSheetDragEnd(DragEndDetails d) {
    setState(() => _dragging = false);
    final settled = settleSheet(
      _settings.sheetFraction,
      velocity: -d.velocity.pixelsPerSecond.dy / _sheetSpace,
    );
    if (settled == null) {
      // Reopen at the default height, not at the dismissed one.
      _settings.sheetFraction = 0.7;
      widget.onClose();
    } else {
      _settings.sheetFraction = settled;
    }
  }

  // Docked panel

  void _onResize(DragUpdateDetails d) {
    setState(() => _dragging = true);
    final dock = _settings.dock;
    final current = clampDockedExtent(dock, _area, _settings.dockedExtent);
    final grow = switch (dock) {
      PanelDock.bottom => -d.delta.dy,
      PanelDock.top => d.delta.dy,
      PanelDock.left => d.delta.dx,
      PanelDock.right => -d.delta.dx,
    };
    _settings.dockedExtent = clampDockedExtent(dock, _area, current + grow);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final area = Size(
      media.size.width,
      media.size.height - media.viewInsets.bottom,
    );
    final isPhone = media.size.width < kMobileBreakpoint;
    if (isPhone != _isPhone || area != _area) {
      _isPhone = isPhone;
      _area = area;
      // The header reads both; refresh it after this frame's build.
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _contentRebuild.value++);
    }
    _sheetSpace = area.height - media.padding.top;

    final rect = isPhone
        ? sheetRect(area, media.padding.top, _settings.sheetFraction)
        : dockedRect(_settings.dock, area, _settings.dockedExtent);
    final safe = panelSafePadding(rect, area, media.padding);
    final theme = DevtoolsTheme.of(context);

    final themed = Theme(
      data: _materialTheme(theme),
      child: Localizations(
        locale: const Locale('en', 'US'),
        delegates: const [
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        child: PanelScope<QuerySearchFocus>(
          notifier: _search,
          child: PanelShortcuts(
            onClose: widget.onClose,
            search: _search,
            // Overlay provides the ancestor required by TextField (and other
            // focus-aware widgets) for selection handles and autocorrect UI.
            child: _ContentOverlay(
              key: _overlayKey,
              builder: _buildContent,
              rebuild: _contentRebuild,
            ),
          ),
        ),
      ),
    );

    // The content lays out against the panel, not the screen: a side panel
    // narrower than the breakpoint gets the phone layout, and insets the
    // shell already applied are not applied twice.
    final content = LayoutBuilder(
      builder: (context, constraints) => MediaQuery(
        data: media.copyWith(
          size: constraints.biggest,
          padding: EdgeInsets.zero,
          viewPadding: EdgeInsets.zero,
          viewInsets: EdgeInsets.zero,
        ),
        child: themed,
      ),
    );

    return AnimatedPositioned.fromRect(
      rect: rect,
      duration: _dragging ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: Material(
        key: QoraPanel.surfaceKey,
        color: theme.colors.panel,
        elevation: DevtoolsSpacing.sm,
        child: Padding(
          padding: safe,
          child: isPhone
              ? Column(
                  children: [
                    _SheetHandle(
                      onDrag: _onSheetDrag,
                      onDragEnd: _onSheetDragEnd,
                    ),
                    // While dragged down to close, the sheet gets shorter than
                    // its content: lay the content out at a usable height and
                    // clip it instead of overflowing.
                    Expanded(
                      child: ClipRect(
                        child: LayoutBuilder(
                          builder: (context, c) {
                            final h = c.maxHeight < _minContentHeight
                                ? _minContentHeight
                                : c.maxHeight;
                            return OverflowBox(
                              alignment: Alignment.topCenter,
                              minHeight: h,
                              maxHeight: h,
                              child: content,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                )
              : Stack(
                  children: [
                    Positioned.fill(child: content),
                    _ResizeEdge(
                      dock: _settings.dock,
                      onDrag: _onResize,
                      onDragEnd: () => setState(() => _dragging = false),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Height below which the sheet content is clipped rather than squeezed.
const _minContentHeight = 240.0;

ThemeData _materialTheme(DevtoolsThemeData theme) {
  final colors = theme.colors;
  final scheme = theme.brightness == Brightness.light
      ? ColorScheme.light(
          primary: colors.accent,
          onPrimary: colors.onAccent,
          surface: colors.panel,
          onSurface: colors.textPrimary,
          error: colors.statusError,
          onError: colors.onAccent,
        )
      : ColorScheme.dark(
          primary: colors.accent,
          onPrimary: colors.onAccent,
          surface: colors.panel,
          onSurface: colors.textPrimary,
          error: colors.statusError,
          onError: colors.onAccent,
        );
  return ThemeData(
    useMaterial3: true,
    brightness: theme.brightness,
    scaffoldBackgroundColor: colors.background,
    colorScheme: scheme,
    disabledColor: colors.divider,
    cardColor: colors.panel,
    tabBarTheme: TabBarThemeData(
      labelColor: colors.textPrimary,
      unselectedLabelColor: colors.textMuted,
      indicatorColor: colors.accent,
      dividerColor: colors.border,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStateProperty.all(colors.border),
      trackColor: WidgetStateProperty.all(colors.background),
    ),
    dividerTheme: DividerThemeData(color: colors.border, thickness: 1),
    iconTheme: IconThemeData(color: colors.textMuted),
  );
}

/// Grab bar at the top of the phone sheet.
class _SheetHandle extends StatelessWidget {
  const _SheetHandle({required this.onDrag, required this.onDragEnd});

  final GestureDragUpdateCallback onDrag;
  final GestureDragEndCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final colors = DevtoolsTheme.of(context).colors;
    return GestureDetector(
      key: QoraPanel.sheetHandleKey,
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: onDrag,
      onVerticalDragEnd: onDragEnd,
      child: SizedBox(
        height: 20,
        width: double.infinity,
        child: Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: colors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }
}

/// Invisible 8 dp strip on the inner edge of a docked panel that resizes it.
class _ResizeEdge extends StatelessWidget {
  const _ResizeEdge({
    required this.dock,
    required this.onDrag,
    required this.onDragEnd,
  });

  final PanelDock dock;
  final GestureDragUpdateCallback onDrag;
  final VoidCallback onDragEnd;

  static const _hitWidth = 8.0;

  @override
  Widget build(BuildContext context) {
    final vertical = dock == PanelDock.bottom || dock == PanelDock.top;
    final handle = MouseRegion(
      cursor: vertical
          ? SystemMouseCursors.resizeRow
          : SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        key: QoraPanel.resizeHandleKey,
        behavior: HitTestBehavior.translucent,
        onVerticalDragUpdate: vertical ? onDrag : null,
        onVerticalDragEnd: vertical ? (_) => onDragEnd() : null,
        onHorizontalDragUpdate: vertical ? null : onDrag,
        onHorizontalDragEnd: vertical ? null : (_) => onDragEnd(),
      ),
    );
    return switch (dock) {
      PanelDock.bottom =>
        Positioned(top: 0, left: 0, right: 0, height: _hitWidth, child: handle),
      PanelDock.top => Positioned(
          bottom: 0, left: 0, right: 0, height: _hitWidth, child: handle),
      PanelDock.left => Positioned(
          right: 0, top: 0, bottom: 0, width: _hitWidth, child: handle),
      PanelDock.right =>
        Positioned(left: 0, top: 0, bottom: 0, width: _hitWidth, child: handle),
    };
  }
}

/// The [Overlay] TextField and menus need, holding the panel content in an
/// entry it owns.
///
/// An [OverlayEntry] stays attached to an [Overlay] that is disposed without
/// removing it, so an entry reused by a recreated Overlay throws "already
/// present in a different Overlay". Each state here makes its own entry and
/// removes it on dispose.
class _ContentOverlay extends StatefulWidget {
  const _ContentOverlay({
    super.key,
    required this.builder,
    required this.rebuild,
  });

  final WidgetBuilder builder;

  /// Notifies when the content must rebuild without this widget changing.
  final Listenable rebuild;

  @override
  State<_ContentOverlay> createState() => _ContentOverlayState();
}

class _ContentOverlayState extends State<_ContentOverlay> {
  late final OverlayEntry _entry =
      OverlayEntry(builder: (context) => widget.builder(context));

  @override
  void initState() {
    super.initState();
    widget.rebuild.addListener(_entry.markNeedsBuild);
  }

  @override
  void didUpdateWidget(_ContentOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rebuild != widget.rebuild) {
      oldWidget.rebuild.removeListener(_entry.markNeedsBuild);
      widget.rebuild.addListener(_entry.markNeedsBuild);
    }
  }

  @override
  void dispose() {
    widget.rebuild.removeListener(_entry.markNeedsBuild);
    _entry
      ..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Overlay(initialEntries: [_entry]);
}
