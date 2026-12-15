<!-- markdownlint-configure-file {"MD024": {"siblings_only": true}} -->
# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

### Deprecated

- `RollbackOptimisticCommand` and `QoraExtensionMethods.rollbackOptimistic`: no bridge handles them.

## [0.3.0] - 2026-11-17

### Added

- `JsonValue` and display extensions used by the overlay.
- `MutationEvent.isOptimistic`, `MutationEvent.retryCount` and `QueryEvent.dependsOnKey`.
- Protocol version constant and `ext.qora.getVersion` handshake.

## [0.2.0] - 2026-03-12

### Added

- `QueryEvent.fetchDurationMs`.

## [0.1.0] - 2026-02-28

### Added

- First release: the DevTools protocol events, commands, codecs and snapshots.
