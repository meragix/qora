<!-- markdownlint-configure-file {"MD024": {"siblings_only": true}} -->
# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

## [0.6.0] - 2026-12-15

### Added

- A light theme that follows the platform brightness.
- Phone sheet with snap points; docked, resizable panel on large screens.
- Draggable launcher; the panel respects safe areas and the keyboard.
- Header status chips filter the Queries list; sort by status, update or key.
- Settings menu: theme (system, light, dark) and hiding inactive queries.
- Query details: summary line, then Data, Options and History tabs.
- Edit JSON query data in place; typed models stay read only.
- JSON explorer: search, copy value and path, ranges for large lists, keyboard.
- Timeline pause buffers events behind a "N new events" pill.
- Shortcuts: Escape closes the panel, `/` focuses the query search.
- 48 dp touch targets and screen reader labels across the panel.

### Changed

- Labels in sentence case; tabs show their row count.
- Query actions: Reset, Trigger loading, Trigger error and Restore replace Mark stale and Simulate error.
- Mutations tab: one row per mutation with its latest call, the last 200.

### Removed

- `QoraInspector` and `OverlayTracker`; use `QoraDevtoolsOverlay(client:)`.
- The dependencies on `provider` and `qora_devtools_shared`.

### Fixed

- Timeline filter ignores case on keys; the pause button shows its action.
- A mutation key that is not JSON no longer breaks the Mutations and Timeline rows.
- The mutation inspector keeps the variables once the call settles.
- Resizing across the phone breakpoint no longer breaks the panel with an Overlay error.
- Opening the panel no longer overflows the stack on web debug builds.
- Empty states are centred and clear of the panel edges.
- Mutations are listed by `mutationKey` rather than id (needs qora 1.6).
- List tabs scroll instead of wrapping; the docked list defaults to 300 px.
- On a phone, Back slides the previous screen in from the left.
- The query summary stays aligned left in a wide inspector.

## [0.5.0] - 2026-12-10

### Added

- `QoraDevtoolsOverlay(client:)`: one widget, no tracker to install.

### Changed

- Queries tab reads the cache: `initialData`, failed and infinite queries show.
- Nothing is serialized on the fetch path; data converts when opened.
- Requires `qora` 1.5.0.

### Deprecated

- `QoraInspector` and `OverlayTracker`; removal planned for 0.6.0.

### Removed

- `OverlayTracker.onQuery` and `OverlayTracker.queryHistory`.

## [0.4.0] - 2026-11-17

### Added

- Queue tab for `client.mutationQueue`; needs `QoraInspector(client:)`.

### Changed

- Requires `qora` 1.4.1 and `qora_devtools_shared` 0.3.0.

### Fixed

- Compiles again: 0.3.0 used unpublished `qora_devtools_shared` APIs.
- Failed and cancelled fetches no longer stay `loading`.
- `setQueryData`, errors and `clear()` now show in the panel as in the cache.

### Removed

- Buttons, fields and tabs that did nothing or showed made-up values.
- `OverlayTracker.onOptimistic` and `OverlayTracker.cacheSnapshot`.

## [0.3.0] - 2026-11-07

### Added

- `QoraInspector(client:)` adds Refetch, Invalidate, Remove, Mark Stale and Simulate Error actions.

### Fixed

- Installable with `qora` 1.x and current Flutter.
- Status dots update on fetch, invalidation and removal.
- The search field no longer throws on focus.

## [0.2.0] - 2026-03-12

### Added

- Data Diff tab for mutations.

## [0.1.0] - 2026-02-28

### Added

- First release: `QoraInspector` with queries, mutations and timeline panels.
