import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora_devtools_overlay/src/ui/shell/shell_geometry.dart';

void main() {
  group('settleSheet', () {
    test('a slow release goes to the nearest snap point', () {
      expect(settleSheet(0.45), 0.4);
      expect(settleSheet(0.6), 0.7);
      expect(settleSheet(0.9), 1.0);
    });

    test('a release below the dismiss fraction closes', () {
      expect(settleSheet(0.2), isNull);
    });

    test('a fling moves to the next snap point in its direction', () {
      expect(settleSheet(0.72, velocity: 2), 1.0);
      expect(settleSheet(0.68, velocity: -2), 0.4);
      expect(settleSheet(0.7, velocity: -2), 0.4);
      expect(settleSheet(1.0, velocity: 2), 1.0);
    });

    test('a downward fling from the lowest snap point closes', () {
      expect(settleSheet(0.4, velocity: -2), isNull);
    });
  });

  group('docked panel', () {
    const area = Size(1200, 800);

    test('defaults to 60 % of the height at the bottom', () {
      expect(
        dockedRect(PanelDock.bottom, area, null),
        const Rect.fromLTRB(0, 320, 1200, 800),
      );
    });

    test('a side panel defaults to 40 % of the width', () {
      expect(
        dockedRect(PanelDock.right, area, null),
        const Rect.fromLTRB(720, 0, 1200, 800),
      );
      expect(
        dockedRect(PanelDock.left, area, null),
        const Rect.fromLTRB(0, 0, 480, 800),
      );
    });

    test('the extent stays between the minimum and an app strip', () {
      expect(clampDockedExtent(PanelDock.top, area, 10), minDockedExtent);
      expect(clampDockedExtent(PanelDock.top, area, 5000), 752);
    });
  });

  test('a full sheet stops below the status bar', () {
    expect(
      sheetRect(const Size(390, 800), 50, 1),
      const Rect.fromLTRB(0, 50, 390, 800),
    );
  });

  test('a panel pads only the screen edges it touches', () {
    const area = Size(1200, 800);
    const safe = EdgeInsets.fromLTRB(10, 20, 30, 40);
    expect(
      panelSafePadding(const Rect.fromLTRB(720, 0, 1200, 800), area, safe),
      const EdgeInsets.fromLTRB(0, 20, 30, 40),
    );
    expect(
      panelSafePadding(const Rect.fromLTRB(0, 320, 1200, 800), area, safe),
      const EdgeInsets.fromLTRB(10, 0, 30, 40),
    );
  });

  test('the launcher stays inside the safe area', () {
    const area = Size(390, 800);
    const safe = EdgeInsets.only(top: 50, bottom: 34);
    expect(
      launcherOffset(area: area, safe: safe, right: false, top: -100),
      const Offset(launcherMargin, 50 + launcherMargin),
    );
    expect(
      launcherOffset(area: area, safe: safe, right: true, top: 5000),
      const Offset(390 - launcherMargin - launcherSize,
          800 - 34 - launcherMargin - launcherSize),
    );
  });

  test('changing the dock forgets the extent of the other axis', () {
    final settings = ShellSettings()..dockedExtent = 300;
    settings.dock = PanelDock.right;
    expect(settings.dockedExtent, isNull);
  });
}
