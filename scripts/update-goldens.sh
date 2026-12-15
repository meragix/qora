#!/bin/bash
#
# Regenerates the golden images of qora_devtools_overlay on Linux, with the
# Flutter version CI uses, so they match what CI compares against.
#
# Needs Docker. The repository is copied into the container, never mounted,
# so the local .dart_tool keeps its paths; only the PNGs come back.
# Flutter is cached in a Docker volume after the first run.
#
# Usage: scripts/update-goldens.sh

set -euo pipefail

[ ! -f "pubspec.yaml" ] && { echo "Run this script from the project root" >&2; exit 1; }
command -v docker &> /dev/null || { echo "Docker not found" >&2; exit 1; }

FLUTTER_VERSION=$(grep -m1 'flutter-version:' .github/workflows/_flutter_package.yml | awk '{print $2}')
GOLDENS=packages/devtools/overlay/test/goldens
mkdir -p "$GOLDENS"

docker run --rm --platform linux/amd64 \
  -v "$PWD":/src:ro \
  -v "$PWD/$GOLDENS":/out \
  -v "qora-flutter-$FLUTTER_VERSION":/opt/flutter \
  -e FLUTTER_VERSION="$FLUTTER_VERSION" \
  -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
  ubuntu:24.04 bash -euo pipefail -c '
    apt-get update -qq
    apt-get install -y -qq curl git xz-utils unzip ca-certificates > /dev/null
    # The stamp is written last: an interrupted download never leaves a
    # half-extracted SDK that a later run would take for a good one.
    if [ ! -f /opt/flutter/.qora-installed ]; then
      echo "Downloading Flutter $FLUTTER_VERSION..."
      curl -fSL --retry 5 --retry-all-errors -C - -o /tmp/flutter.tar.xz \
        "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"
      mkdir -p /tmp/sdk
      tar -xJf /tmp/flutter.tar.xz -C /tmp/sdk
      find /opt/flutter -mindepth 1 -delete
      cp -a /tmp/sdk/flutter/. /opt/flutter/
      touch /opt/flutter/.qora-installed
    fi
    git config --global --add safe.directory "*"
    export PATH=/opt/flutter/bin:$PATH
    mkdir /work
    tar -C /src --exclude=.dart_tool --exclude=build --exclude=node_modules \
      --exclude=docs -cf - . | tar -C /work -xf -
    cd /work/packages/devtools/overlay
    flutter test --update-goldens test/panel_golden_test.dart
    cp test/goldens/*.png /out/
    chown "$HOST_UID:$HOST_GID" /out/*.png
  '

echo "Goldens updated in $GOLDENS. Review the images before committing."
