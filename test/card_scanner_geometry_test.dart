import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hacker/card_scanner_geometry.dart';

void main() {
  test('calculateGuideRect keeps card aspect ratio and centers it', () {
    final rect = calculateGuideRect(const Size(400, 700));

    expect(rect.center.dx, closeTo(200, 0.01));
    expect(rect.center.dy, closeTo(350, 0.01));
    expect(rect.width / rect.height, closeTo(cardGuideAspectRatio, 0.001));
  });

  test('mapGuideRectToImageRect respects cover scaling and padding', () {
    final cropRect = mapGuideRectToImageRect(
      guideRect: const Rect.fromLTWH(20, 236.47, 360, 227.06),
      viewportSize: const Size(400, 700),
      previewSourceSize: const Size(720, 1280),
      imageSize: const Size(3000, 4000),
      paddingScale: 0.12,
    );

    expect(cropRect.left, greaterThanOrEqualTo(0));
    expect(cropRect.top, closeTo(1285, 80));
    expect(cropRect.right, lessThanOrEqualTo(3000));
    expect(cropRect.bottom, lessThanOrEqualTo(4000));
    expect(cropRect.center.dx, closeTo(1500, 40));
    expect(cropRect.height, closeTo(1430, 120));
  });
}
