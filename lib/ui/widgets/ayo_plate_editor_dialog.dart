import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../core/services/plate_detector_service.dart';
import '../../core/theme/app_colors.dart';

/// Vehicle photo editor: Automatically detects the vehicle number plate,
/// covers it with a brand red badge, and centers crisp white "AYO" text.
/// The plate is then drawn permanently into the photo at high resolution
/// and that composited image is uploaded.
class AyoPlateEditorDialog extends StatefulWidget {
  const AyoPlateEditorDialog({
    super.key,
    required this.imageFile,
    this.title = 'Place AYO Plate on Vehicle',
    this.slotName,
  });

  final File imageFile;
  final String title;
  final String? slotName;

  static Future<File?> show(
    BuildContext context, {
    required File imageFile,
    String title = 'Place AYO Plate on Vehicle',
    String? slotName,
  }) {
    return Navigator.push<File?>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => AyoPlateEditorDialog(
          imageFile: imageFile,
          title: title,
          slotName: slotName,
        ),
      ),
    );
  }

  @override
  State<AyoPlateEditorDialog> createState() => _AyoPlateEditorDialogState();
}

/// Plate placement, stored relative to the photo so preview and export match exactly.
class _PlateSpec {
  _PlateSpec();

  double cx = 0.5; // centre x, 0..1 of photo width
  double cy = 0.72; // centre y, 0..1 of photo height
  double widthFrac = 0.22; // plate width as fraction of photo width
  double angle = 0.0; // radians
  double aspect = 3.4; // width : height
}

const double _kDefaultPlateAspect = 3.4; // default width : height for standard Indian plates

/// Draws the photo and the AYO plate. Used by BOTH the live preview and the final export.
void _paintComposite(Canvas canvas, Size size, ui.Image image, _PlateSpec? plate) {
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.high,
  );
  if (plate == null) return;

  final aspect = plate.aspect > 0 ? plate.aspect : _kDefaultPlateAspect;
  final w = size.width * plate.widthFrac;
  final h = w / aspect;

  canvas.save();
  canvas.translate(plate.cx * size.width, plate.cy * size.height);
  canvas.rotate(plate.angle);

  final outer = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: w, height: h),
    Radius.circular(h * 0.14),
  );

  // Soft contact shadow so the plate sits naturally on the bumper
  canvas.drawRRect(
    outer.shift(Offset(0, h * 0.05)),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 0.08),
  );

  // Subtle clean metal / outer frame
  canvas.drawRRect(outer, Paint()..color = const Color(0xFFE9EAEE));

  // Red plate face: AYO Brand Red with subtle depth gradient
  final inset = h * 0.07;
  final face = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: w - inset * 2, height: h - inset * 2),
    Radius.circular(h * 0.10),
  );
  canvas.drawRRect(
    face,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, -h / 2),
        Offset(0, h / 2),
        [AppColors.primary, Color.lerp(AppColors.primary, Colors.black, 0.18)!],
      ),
  );

  // Bold white AYO text, perfectly auto-fitted and centered on the plate face
  final tp = TextPainter(
    text: TextSpan(
      text: 'AYO',
      style: TextStyle(
        color: Colors.white,
        fontSize: h * 0.62,
        fontWeight: FontWeight.w900,
        letterSpacing: h * 0.06,
        height: 1.0,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final maxTextW = face.width * 0.86;
  if (tp.width > maxTextW) {
    final scale = maxTextW / tp.width;
    canvas.scale(scale);
  }
  tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));

  canvas.restore();
}

class _PhotoPainter extends CustomPainter {
  _PhotoPainter(this.image, this.plate);

  final ui.Image image;
  final _PlateSpec? plate;

  @override
  void paint(Canvas canvas, Size size) => _paintComposite(canvas, size, image, plate);

  @override
  bool shouldRepaint(covariant _PhotoPainter old) => true;
}

class _AyoPlateEditorDialogState extends State<AyoPlateEditorDialog> {
  ui.Image? _image;
  String? _loadError;
  bool _isProcessing = false;
  bool _isScanning = false;
  PlateDetectionResult? _detectionResult;
  final _PlateSpec _plate = _PlateSpec();

  // Gesture baselines
  late double _baseW;
  late double _baseAngle;
  late Offset _dragStartFocal;
  late double _startCx;
  late double _startCy;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _loadImage() async {
    try {
      final bytes = await widget.imageFile.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _image = frame.image);

      // Trigger automatic number plate detection
      _runPlateDetection(frame.image.width, frame.image.height);
    } catch (e) {
      if (mounted) setState(() => _loadError = 'Could not open this photo.');
    }
  }

  Future<void> _runPlateDetection(int imgW, int imgH) async {
    if (!mounted) return;
    setState(() => _isScanning = true);
    try {
      final result = await PlateDetectorService.instance.detectPlate(
        widget.imageFile,
        imageW: imgW,
        imageH: imgH,
      );
      if (!mounted) return;

      setState(() {
        _isScanning = false;
        _detectionResult = result;
        if (result.isDetected) {
          _plate.cx = result.cx;
          _plate.cy = result.cy;
          _plate.widthFrac = result.widthFrac;
          _plate.angle = result.angle;
          if (result.boundingBox != null && result.boundingBox!.height > 0) {
            final aspect = result.boundingBox!.width / result.boundingBox!.height;
            _plate.aspect = aspect.clamp(1.1, 4.5);
          }
        }
      });
    } catch (e) {
      debugPrint('[AyoPlateEditor] Auto-detection error: $e');
      if (mounted) setState(() => _isScanning = false);
    }
  }

  void _resetToDetected() {
    final res = _detectionResult;
    if (res != null && res.isDetected) {
      setState(() {
        _plate.cx = res.cx;
        _plate.cy = res.cy;
        _plate.widthFrac = res.widthFrac;
        _plate.angle = res.angle;
        if (res.boundingBox != null && res.boundingBox!.height > 0) {
          final aspect = res.boundingBox!.width / res.boundingBox!.height;
          _plate.aspect = aspect.clamp(1.1, 4.5);
        }
      });
    }
  }

  /// Renders the photo + plate at high resolution (long side capped at 2048px).
  Future<void> _applyAndReturn() async {
    final image = _image;
    if (image == null) return;
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    try {
      final longSide = math.max(image.width, image.height).toDouble();
      final k = longSide > 2048 ? 2048 / longSide : 1.0;
      final outW = (image.width * k).round();
      final outH = (image.height * k).round();

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      _paintComposite(canvas, Size(outW.toDouble(), outH.toDouble()), image, _plate);
      final picture = recorder.endRecording();
      final out = await picture.toImage(outW, outH);
      final data = await out.toByteData(format: ui.ImageByteFormat.png);
      out.dispose();
      picture.dispose();
      if (data == null) throw Exception('encode failed');

      final file = File(
        '${Directory.systemTemp.path}/ayo_plate_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      if (mounted) Navigator.pop(context, file);
    } catch (e) {
      debugPrint('AYO plate render failed: $e');
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not apply AYO plate. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0E13),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F0E13),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          widget.title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        actions: [
          if (_detectionResult?.isDetected == true)
            IconButton(
              tooltip: 'Reset to Auto-detected Plate',
              icon: const Icon(Icons.auto_fix_high_rounded, color: Colors.amberAccent),
              onPressed: _resetToDetected,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildDetectionBanner(),
            Expanded(child: _buildCanvas()),
            _buildControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildDetectionBanner() {
    if (_isScanning) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: const Color(0xFF1E1A29),
        child: const Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'AI scanning for vehicle number plate...',
                style: TextStyle(color: Color(0xFFE2E4E8), fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      );
    }

    if (_detectionResult?.isDetected == true) {
      final text = _detectionResult!.detectedText;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: const Color(0xFF12281A),
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF34D399), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text != null && text.isNotEmpty
                    ? 'Plate auto-detected: $text — Red AYO plate applied.'
                    : 'Vehicle number plate auto-detected and covered with Red AYO plate.',
                style: const TextStyle(color: Color(0xFFD1FAE5), fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.white.withValues(alpha: 0.08),
      child: const Row(
        children: [
          Icon(Icons.touch_app_rounded, color: AppColors.primary, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Drag to move, pinch to resize, or use sliders below if adjustment is needed.',
              style: TextStyle(color: Color(0xFFE2E4E8), fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCanvas() {
    final image = _image;
    if (_loadError != null) {
      return Center(child: Text(_loadError!, style: const TextStyle(color: Colors.white70)));
    }
    if (image == null) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    return Padding(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, box) {
          final imgAspect = image.width / image.height;
          var w = box.maxWidth;
          var h = w / imgAspect;
          if (h > box.maxHeight) {
            h = box.maxHeight;
            w = h * imgAspect;
          }
          final size = Size(w, h);
          return Center(
            child: SizedBox(
              width: w,
              height: h,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: (d) {
                    _baseW = _plate.widthFrac;
                    _baseAngle = _plate.angle;
                    _dragStartFocal = d.localFocalPoint;
                    _startCx = _plate.cx;
                    _startCy = _plate.cy;
                  },
                  onScaleUpdate: (d) {
                    setState(() {
                      if (d.pointerCount == 1) {
                        // Smooth 1-finger relative slide
                        final dx = (d.localFocalPoint.dx - _dragStartFocal.dx) / size.width;
                        final dy = (d.localFocalPoint.dy - _dragStartFocal.dy) / size.height;
                        _plate.cx = (_startCx + dx).clamp(0.0, 1.0);
                        _plate.cy = (_startCy + dy).clamp(0.0, 1.0);
                      } else if (d.pointerCount > 1) {
                        // 2-finger pinch to resize & rotate
                        _plate.widthFrac = (_baseW * d.scale).clamp(0.04, 0.6);
                        _plate.angle = _baseAngle + d.rotation;
                        final dx = (d.localFocalPoint.dx - _dragStartFocal.dx) / size.width;
                        final dy = (d.localFocalPoint.dy - _dragStartFocal.dy) / size.height;
                        _plate.cx = (_startCx + dx).clamp(0.0, 1.0);
                        _plate.cy = (_startCy + dy).clamp(0.0, 1.0);
                      }
                    });
                  },
                  child: CustomPaint(
                    size: size,
                    painter: _PhotoPainter(image, _plate),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildControls() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xFF181620),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _sliderRow(
            label: 'Size',
            value: _plate.widthFrac,
            min: 0.04,
            max: 0.6,
            onChanged: (v) => setState(() => _plate.widthFrac = v),
          ),
          _sliderRow(
            label: 'Tilt',
            value: _plate.angle.clamp(-0.8, 0.8),
            min: -0.8,
            max: 0.8,
            onChanged: (v) => setState(() => _plate.angle = v),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white24),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(context, null),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: (_isProcessing || _image == null) ? null : _applyAndReturn,
                  child: _isProcessing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_rounded, color: Colors.white, size: 18),
                            SizedBox(width: 6),
                            Text(
                              'Apply & Upload',
                              style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 44,
          child: Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            activeColor: AppColors.primary,
            inactiveColor: Colors.white24,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
