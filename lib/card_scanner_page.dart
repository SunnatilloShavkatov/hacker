import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:hacker/card_scan_parser.dart';
import 'package:hacker/card_scanner_geometry.dart';
import 'package:image/image.dart' as img;

class CardScannerPage extends StatefulWidget {
  const CardScannerPage({super.key});

  @override
  State<CardScannerPage> createState() => _CardScannerPageState();
}

class _CardScannerPageState extends State<CardScannerPage> with WidgetsBindingObserver {
  final GlobalKey _previewViewportKey = GlobalKey();
  final GlobalKey _guideKey = GlobalKey();
  final TextRecognizer _textRecognizer = TextRecognizer();
  final TextEditingController _cardNumberController = TextEditingController();
  final TextEditingController _expiryController = TextEditingController();

  CameraController? _cameraController;
  CardScanResult? _scanResult;

  bool _isInitializing = true;
  bool _isScanning = false;
  bool _isTorchEnabled = false;
  String _statusText = 'Preparing camera...';
  String? _errorText;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initializeCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_cameraController?.dispose());
    unawaited(_textRecognizer.close());
    _cardNumberController.dispose();
    _expiryController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive) {
      _cameraController = null;
      unawaited(controller.dispose());
      return;
    }

    if (state == AppLifecycleState.resumed && _cameraController == null) {
      unawaited(_initializeCamera());
    }
  }

  Future<void> _initializeCamera() async {
    if (mounted) {
      setState(() {
        _isInitializing = true;
        _errorText = null;
        _statusText = 'Preparing camera...';
      });
    }

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw StateError('No camera found on this device.');
      }

      final selectedCamera = _pickBackCamera(cameras);
      final controller = CameraController(selectedCamera, ResolutionPreset.veryHigh, enableAudio: false);

      await controller.initialize();
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      await controller.setFlashMode(FlashMode.off);

      final previousController = _cameraController;
      if (!mounted) {
        await controller.dispose();
        await previousController?.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _isInitializing = false;
        _isTorchEnabled = false;
        _statusText = 'Place the card inside the frame and tap Scan.';
      });

      await previousController?.dispose();
    } on CameraException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isInitializing = false;
        _errorText = error.description ?? error.code;
        _statusText = 'Camera could not be opened.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isInitializing = false;
        _errorText = error.toString();
        _statusText = 'Camera could not be opened.';
      });
    }
  }

  CameraDescription _pickBackCamera(List<CameraDescription> cameras) {
    for (final camera in cameras) {
      if (camera.lensDirection == CameraLensDirection.back) {
        return camera;
      }
    }

    return cameras.first;
  }

  Future<void> _toggleTorch() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final nextTorchState = !_isTorchEnabled;
    try {
      await controller.setFlashMode(nextTorchState ? FlashMode.torch : FlashMode.off);
      if (!mounted) {
        return;
      }

      setState(() {
        _isTorchEnabled = nextTorchState;
      });
    } on CameraException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorText = error.description ?? error.code;
      });
    }
  }

  Future<void> _scanCard() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized || _isScanning || controller.value.isTakingPicture) {
      return;
    }

    setState(() {
      _isScanning = true;
      _errorText = null;
      _statusText = 'Reading card...';
    });

    XFile? photo;
    File? croppedPhoto;

    try {
      final scanRegion = _resolveScanRegion();
      photo = await controller.takePicture();
      var result = const CardScanResult(rawText: '');

      if (scanRegion != null) {
        croppedPhoto = await _cropPhotoToGuide(photo.path, scanRegion.guideRect, scanRegion.viewportSize);
        final croppedText = await _recognizeTextFromPath(croppedPhoto.path);
        result = extractCardScanResult(croppedText);
      }

      if (!result.hasMatch) {
        final fullText = await _recognizeTextFromPath(photo.path);
        result = extractCardScanResult(fullText);
      }

      if (!mounted) {
        return;
      }

      _applyScanResult(result);

      setState(() {
        _scanResult = result;
        _isScanning = false;
        _statusText = result.hasMatch
            ? 'Review the extracted fields before using them.'
            : 'Card details were not found. Try again with better light.';
        _errorText = result.hasMatch ? null : 'No valid card number or expiry date was detected.';
      });
    } on CameraException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isScanning = false;
        _errorText = error.description ?? error.code;
        _statusText = 'Capture failed.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isScanning = false;
        _errorText = error.toString();
        _statusText = 'Text recognition failed.';
      });
    } finally {
      if (photo != null) {
        try {
          await File(photo.path).delete();
        } catch (_) {}
      }
      if (croppedPhoto != null) {
        try {
          await croppedPhoto.delete();
        } catch (_) {}
      }
    }
  }

  void _applyScanResult(CardScanResult result) {
    if (result.cardNumber case final cardNumber?) {
      _cardNumberController.text = _formatCardNumber(cardNumber);
    }

    if (result.expiryDate case final expiryDate?) {
      _expiryController.text = expiryDate;
    }
  }

  String _formatCardNumber(String value) {
    final buffer = StringBuffer();

    for (var index = 0; index < value.length; index += 1) {
      if (index > 0 && index % 4 == 0) {
        buffer.write(' ');
      }
      buffer.write(value[index]);
    }

    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Card Scanner')),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ColoredBox(
              color: const Color(0xFF101417),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final guideRect = calculateGuideRect(constraints.biggest);

                  return Stack(
                    key: _previewViewportKey,
                    fit: StackFit.expand,
                    children: <Widget>[
                      _buildCameraPreview(constraints.biggest),
                      IgnorePointer(
                        child: Stack(
                          children: <Widget>[
                            Positioned.fill(
                              child: CustomPaint(painter: _GuideMaskPainter(guideRect: guideRect, borderRadius: 24)),
                            ),
                            Positioned(
                              top: 32,
                              left: 24,
                              right: 24,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.48),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    _statusText,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white),
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fromRect(
                              rect: guideRect,
                              child: DecoratedBox(
                                key: _guideKey,
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.white, width: 3),
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.25),
                                      blurRadius: 24,
                                      spreadRadius: 4,
                                    ),
                                  ],
                                ),
                                child: const Align(
                                  alignment: Alignment.bottomLeft,
                                  child: Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Text(
                                      'Keep card number and expiry date visible',
                                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: <BoxShadow>[
                BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, -6)),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _isInitializing ? null : _scanCard,
                          icon: _isScanning
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.document_scanner_outlined),
                          label: Text(_isScanning ? 'Scanning...' : 'Scan card'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton.filledTonal(
                        onPressed: _isInitializing ? null : _toggleTorch,
                        icon: Icon(_isTorchEnabled ? Icons.flash_on : Icons.flash_off),
                        tooltip: _isTorchEnabled ? 'Turn flash off' : 'Turn flash on',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _cardNumberController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Card number',
                      hintText: '8600 1234 5678 9012',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _expiryController,
                    keyboardType: TextInputType.datetime,
                    decoration: const InputDecoration(
                      labelText: 'Expiry date',
                      hintText: 'MM/YY',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_errorText case final errorText?) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(errorText, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                  ],
                  if (_scanResult case final scanResult?) ...<Widget>[
                    const SizedBox(height: 12),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: EdgeInsets.zero,
                      title: const Text('OCR text'),
                      subtitle: const Text('Use this to debug missed reads'),
                      children: <Widget>[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SelectableText(
                            scanResult.rawText.isEmpty ? 'No text detected.' : scanResult.rawText,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraPreview(Size viewportSize) {
    if (_isInitializing) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }

    if (_errorText != null && _cameraController == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _errorText!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
        child: Text('Camera is not ready yet.', style: TextStyle(color: Colors.white)),
      );
    }

    final previewSize = _previewSourceSize(controller);
    if (previewSize == null) {
      return CameraPreview(controller);
    }

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: previewSize.width, height: previewSize.height, child: CameraPreview(controller)),
      ),
    );
  }

  Future<String> _recognizeTextFromPath(String path) async {
    final inputImage = InputImage.fromFilePath(path);
    final recognizedText = await _textRecognizer.processImage(inputImage);
    return recognizedText.text;
  }

  _ScanRegion? _resolveScanRegion() {
    final previewBox = _previewViewportKey.currentContext?.findRenderObject() as RenderBox?;
    final guideBox = _guideKey.currentContext?.findRenderObject() as RenderBox?;

    if (previewBox == null || guideBox == null) {
      return null;
    }

    final previewOrigin = previewBox.localToGlobal(Offset.zero);
    final guideOrigin = guideBox.localToGlobal(Offset.zero);

    return _ScanRegion(
      viewportSize: previewBox.size,
      guideRect: Rect.fromLTWH(
        guideOrigin.dx - previewOrigin.dx,
        guideOrigin.dy - previewOrigin.dy,
        guideBox.size.width,
        guideBox.size.height,
      ),
    );
  }

  Size? _previewSourceSize(CameraController controller) {
    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return null;
    }

    return Size(previewSize.height, previewSize.width);
  }

  Future<File> _cropPhotoToGuide(String path, Rect guideRect, Size viewportSize) async {
    final bytes = await File(path).readAsBytes();
    final decodedImage = img.decodeImage(bytes);
    if (decodedImage == null) {
      throw StateError('Failed to decode captured image.');
    }

    final normalizedImage = img.bakeOrientation(decodedImage);
    final controller = _cameraController;
    final previewSize = controller == null
        ? Size(normalizedImage.width.toDouble(), normalizedImage.height.toDouble())
        : _previewSourceSize(controller);

    final cropRect = mapGuideRectToImageRect(
      guideRect: guideRect,
      viewportSize: viewportSize,
      previewSourceSize: previewSize ?? Size(normalizedImage.width.toDouble(), normalizedImage.height.toDouble()),
      imageSize: Size(normalizedImage.width.toDouble(), normalizedImage.height.toDouble()),
      paddingScale: 0.12,
    );

    final cropped = img.copyCrop(
      normalizedImage,
      x: cropRect.left.round(),
      y: cropRect.top.round(),
      width: cropRect.width.round(),
      height: cropRect.height.round(),
    );

    final output = File('${Directory.systemTemp.path}/card-scan-${DateTime.now().microsecondsSinceEpoch}.jpg');
    await output.writeAsBytes(img.encodeJpg(cropped, quality: 92), flush: true);
    return output;
  }
}

class _ScanRegion {
  const _ScanRegion({required this.viewportSize, required this.guideRect});

  final Size viewportSize;
  final Rect guideRect;
}

class _GuideMaskPainter extends CustomPainter {
  const _GuideMaskPainter({required this.guideRect, required this.borderRadius});

  final Rect guideRect;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final overlayPaint = Paint()..color = Colors.black.withValues(alpha: 0.28);
    final overlayPath = Path()..addRect(Offset.zero & size);
    final cutoutPath = Path()..addRRect(RRect.fromRectAndRadius(guideRect, Radius.circular(borderRadius)));

    final mask = Path.combine(PathOperation.difference, overlayPath, cutoutPath);
    canvas.drawPath(mask, overlayPaint);
  }

  @override
  bool shouldRepaint(covariant _GuideMaskPainter oldDelegate) =>
      oldDelegate.guideRect != guideRect || oldDelegate.borderRadius != borderRadius;
}
