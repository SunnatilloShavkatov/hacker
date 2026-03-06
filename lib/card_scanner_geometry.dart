import 'dart:math' as math;
import 'dart:ui';

const double cardGuideAspectRatio = 85.60 / 53.98;

Rect calculateGuideRect(Size viewportSize) {
  final maxWidth = math.max(0, viewportSize.width - 40).toDouble();
  final maxHeight = math.max(0, viewportSize.height - 180).toDouble();
  final width = math.min(maxWidth, maxHeight * cardGuideAspectRatio);
  final height = width / cardGuideAspectRatio;

  return Rect.fromCenter(center: viewportSize.center(Offset.zero), width: width, height: height);
}

Rect mapGuideRectToImageRect({
  required Rect guideRect,
  required Size viewportSize,
  required Size previewSourceSize,
  required Size imageSize,
  double paddingScale = 0,
}) {
  final scale = math.max(viewportSize.width / previewSourceSize.width, viewportSize.height / previewSourceSize.height);

  final displayedWidth = previewSourceSize.width * scale;
  final displayedHeight = previewSourceSize.height * scale;
  final horizontalOverflow = math.max(0, displayedWidth - viewportSize.width) / 2;
  final verticalOverflow = math.max(0, displayedHeight - viewportSize.height) / 2;

  final previewRect = Rect.fromLTWH(
    (guideRect.left + horizontalOverflow) / scale,
    (guideRect.top + verticalOverflow) / scale,
    guideRect.width / scale,
    guideRect.height / scale,
  );

  var imageRect = Rect.fromLTWH(
    (previewRect.left / previewSourceSize.width) * imageSize.width,
    (previewRect.top / previewSourceSize.height) * imageSize.height,
    (previewRect.width / previewSourceSize.width) * imageSize.width,
    (previewRect.height / previewSourceSize.height) * imageSize.height,
  );

  if (paddingScale > 0) {
    imageRect = _expandRect(imageRect, paddingScale);
  }

  return _clampRect(imageRect, imageSize);
}

Rect _expandRect(Rect rect, double paddingScale) {
  final expandedWidth = rect.width * (1 + paddingScale);
  final expandedHeight = rect.height * (1 + paddingScale);

  return Rect.fromCenter(center: rect.center, width: expandedWidth, height: expandedHeight);
}

Rect _clampRect(Rect rect, Size bounds) {
  final left = rect.left.clamp(0.0, bounds.width);
  final top = rect.top.clamp(0.0, bounds.height);
  final right = rect.right.clamp(0.0, bounds.width);
  final bottom = rect.bottom.clamp(0.0, bounds.height);

  return Rect.fromLTRB(left, top, right, bottom);
}
