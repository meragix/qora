# qora_devtools_overlay

<a href="https://pub.dev/packages/qora_devtools_overlay"><img src="https://img.shields.io/pub/v/qora_devtools_overlay.svg" alt="pub.dev"></a>
<a href="https://github.com/meragix/qora/actions/workflows/overlay.yml"><img src="https://img.shields.io/github/actions/workflow/status/meragix/qora/overlay.yml?branch=main&label=ci" alt="CI"></a>

In-app debug overlay for [Qora](https://pub.dev/packages/qora). Injects a floating button and a panel with Queries, Mutations, Queue and Timeline tabs into the running Flutter app.

Part of the [Qora monorepo](https://github.com/meragix/qora).

Zero overhead in release builds: `QoraDevtoolsOverlay` returns its `child` unchanged and the overlay is tree-shaken by the Dart compiler.

## Features

- **Queries**: one row per cache entry, infinite queries included, with its status (fetching, paused, error, inactive, stale, fresh), observers and time left before it goes stale. Details show the cached data in a searchable explorer (copy value or path, edit JSON leaves), the options and the cache metadata, with Invalidate, Reset, Remove, Trigger loading, Trigger error and Restore actions.
- **Mutations**: pending and settled mutations, with their variables, result or error, and duration.
- **Queue**: the calls waiting in `client.mutationQueue` (Qora 1.4): status (queued, sending, blocked, held, failed), attempts, scope, last error and variables. Read only: retrying or discarding stays in the app.
- **Timeline**: fetches, cancellations, invalidations, `setQueryData` writes, mutations and cache clears, in order. Pausing keeps the new events aside until you resume.

On desktop, Escape closes the panel and `/` focuses the query search. On touch screens, controls have 48 dp targets.

## Getting started

```yaml
dependencies:
  qora_devtools_overlay: ^0.5.0
```

Add it to `dependencies`, not `dev_dependencies`: `main.dart` imports it. It costs nothing in release builds.

## Usage

```dart
import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_flutter/qora_flutter.dart';

void main() {
  final client = QoraClient();

  runApp(
    QoraDevtoolsOverlay(
      client: client,
      child: QoraScope.auto(client: client, child: const MyApp()),
    ),
  );
}
```

`QoraInspector` and `OverlayTracker` were removed in 0.6.0: drop the tracker from `QoraClient` and use `QoraDevtoolsOverlay(client: ...)`.

## How it works

The Queries tab reads the cache through the debug API of `qora` 1.5 (`debugQuerySnapshots()` and `debugCacheEvents`), so it shows every entry, including `setQueryData`, `initialData`, failed and infinite queries. Hydrated data appears once the app reads its key. It refreshes at most once per frame and does nothing while the panel is closed. Data is converted for display only when opened in the inspector.

The Mutations and Timeline tabs come from a tracker the overlay attaches with `client.addTracker()`, next to any tracker of the app. It keeps the last 200 timeline events and the last 200 mutations, each with its latest call, and serializes nothing. The Queue tab reads `client.mutationQueue`.

## Additional information

- Source: [packages/devtools/overlay](https://github.com/meragix/qora/tree/main/packages/devtools/overlay)
- Issues: [github.com/meragix/qora/issues](https://github.com/meragix/qora/issues)
- Part of the Qora DevTools suite:
  [qora_devtools_extension](https://pub.dev/packages/qora_devtools_extension) ·
  [qora_devtools_shared](https://pub.dev/packages/qora_devtools_shared)
