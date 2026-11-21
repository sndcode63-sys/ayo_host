import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Result of auto-detecting a vehicle license plate in an image.
class PlateDetectionResult {
  const PlateDetectionResult({
    required this.isDetected,
    this.cx = 0.5,
    this.cy = 0.72,
    this.widthFrac = 0.22,
    this.heightFrac = 0.08,
    this.angle = 0.0,
    this.detectedText,
    this.confidenceScore = 0.0,
    this.boundingBox,
    this.imgWidth = 0,
    this.imgHeight = 0,
  });

  /// True if a license plate was identified with acceptable confidence.
  final bool isDetected;

  /// Center X as a fraction of image width (0.0 to 1.0).
  final double cx;

  /// Center Y as a fraction of image height (0.0 to 1.0).
  final double cy;

  /// Plate width as a fraction of image width (0.0 to 1.0).
  final double widthFrac;

  /// Plate height as a fraction of image height (0.0 to 1.0).
  final double heightFrac;

  /// Rotation angle in radians.
  final double angle;

  /// The recognized registration text (e.g. "BR06G1908").
  final String? detectedText;

  /// Quality/Confidence score of the detection.
  final double confidenceScore;

  /// Bounding rectangle in pixel coordinates of the original image.
  final ui.Rect? boundingBox;

  /// Source image dimensions
  final int imgWidth;
  final int imgHeight;

  static const PlateDetectionResult notFound = PlateDetectionResult(
    isDetected: false,
    cx: 0.5,
    cy: 0.72,
    widthFrac: 0.22,
    heightFrac: 0.08,
    angle: 0.0,
    confidenceScore: 0.0,
  );
}

class PlateDetectorService {
  PlateDetectorService._();
  static final PlateDetectorService instance = PlateDetectorService._();

  // Standard Indian State / UT codes (including BR for Bihar, DL for Delhi, MH for Maharashtra, etc.)
  static const Set<String> _indianStateCodes = {
    'AN', 'AP', 'AR', 'AS', 'BR', 'CG', 'CH', 'DD', 'DL', 'DN',
    'GA', 'GJ', 'HP', 'HR', 'JH', 'JK', 'KA', 'KL', 'LA', 'LD',
    'MH', 'ML', 'MN', 'MP', 'MZ', 'NL', 'OD', 'OR', 'PB', 'PY',
    'RJ', 'SK', 'TN', 'TR', 'TS', 'UK', 'UA', 'UP', 'WB', 'BH',
  };

  // Indian standard plate regex: State Code + RTO (1-2 digits) + optional series (1-3 chars) + 4 digits
  static final RegExp _standardPlateRegex = RegExp(
    r'^[A-Z]{2}[0-9]{1,2}[A-Z]{0,3}[0-9]{4}$',
  );

  // BH (Bharat) Series regex: 2 digits (year) + BH + 4 digits + 1-2 letters (e.g. 22BH1234AA)
  static final RegExp _bhSeriesRegex = RegExp(
    r'^[0-9]{2}BH[0-9]{4}[A-Z]{1,2}$',
  );

  /// Analyzes the vehicle photo [imageFile] and returns the exact coordinates of the number plate.
  Future<PlateDetectionResult> detectPlate(File imageFile, {int? imageW, int? imageH}) async {
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      // 1. ALWAYS read true image pixel dimensions from the actual image file
      int imgWidth = imageW ?? 0;
      int imgHeight = imageH ?? 0;

      if (imgWidth <= 0 || imgHeight <= 0) {
        final bytes = await imageFile.readAsBytes();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        imgWidth = frame.image.width;
        imgHeight = frame.image.height;
        frame.image.dispose();
      }

      final inputImage = InputImage.fromFile(imageFile);
      final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);

      final candidate = _findBestPlateCandidate(recognizedText, imgWidth, imgHeight);
      return candidate ?? PlateDetectionResult.notFound;
    } catch (e) {
      debugPrint('[PlateDetectorService] Error during plate detection: $e');
      return PlateDetectionResult.notFound;
    } finally {
      await textRecognizer.close();
    }
  }

  /// Automatically covers the detected number plate with brand red background
  /// and draws bold white "AYO" text centered inside.
  /// 100% automated - Zero manual touch required!
  Future<File> autoCompositeAyoPlate({
    required File imageFile,
    required PlateDetectionResult result,
  }) async {
    final bytes = await imageFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;

    final origW = image.width;
    final origH = image.height;

    // Cap long side at 2048px for upload efficiency without losing clarity
    final longSide = math.max(origW, origH).toDouble();
    final k = longSide > 2048 ? 2048 / longSide : 1.0;
    final outW = (origW * k).round();
    final outH = (origH * k).round();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // 1. Draw base photo
    canvas.drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, origW.toDouble(), origH.toDouble()),
      ui.Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );

    // 2. Compute exact target coordinates on the output canvas
    // If we have the exact bounding box in original image pixels, scale it directly:
    double plateCenterX;
    double plateCenterY;
    double plateW;
    double plateH;

    if (result.boundingBox != null && result.imgWidth > 0 && result.imgHeight > 0) {
      final scaleX = outW / result.imgWidth;
      final scaleY = outH / result.imgHeight;
      final raw = result.boundingBox!;
      plateCenterX = raw.center.dx * scaleX;
      plateCenterY = raw.center.dy * scaleY;
      // Add 35% padding horizontally and 35% vertically to completely cover real numbers, plate frame, and screws
      plateW = (raw.width * 1.35) * scaleX;
      plateH = (raw.height * 1.35) * scaleY;
    } else {
      plateCenterX = result.cx * outW;
      plateCenterY = result.cy * outH;
      plateW = outW * result.widthFrac;
      plateH = outH * result.heightFrac;
    }

    // Ensure minimum size so AYO text is clearly readable
    plateW = plateW.clamp(outW * 0.12, outW * 0.60);
    plateH = plateH.clamp(outH * 0.04, outH * 0.35);

    canvas.save();
    canvas.translate(plateCenterX, plateCenterY);
    canvas.rotate(result.angle);

    final outerRect = ui.Rect.fromCenter(center: ui.Offset.zero, width: plateW, height: plateH);
    final borderRadius = ui.Radius.circular(plateH * 0.14);
    final outerRRect = ui.RRect.fromRectAndRadius(outerRect, borderRadius);

    // 1. Solid Red Base Mask: Completely hides and blacks out real vehicle numbers (100% opacity)
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromCenter(center: ui.Offset.zero, width: plateW * 1.04, height: plateH * 1.04),
        ui.Radius.circular(plateH * 0.16),
      ),
      Paint()
        ..color = const ui.Color(0xFFE60012)
        ..style = PaintingStyle.fill,
    );

    // 2. Drop Shadow for natural depth on the bumper
    canvas.drawRRect(
      outerRRect.shift(ui.Offset(0, plateH * 0.06)),
      Paint()
        ..color = const ui.Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    // 3. Subtle metal/light border
    canvas.drawRRect(outerRRect, Paint()..color = const ui.Color(0xFFE9EAEE));

    // 4. Solid Brand Red Face: Covers real vehicle numbers 100%
    final inset = plateH * 0.07;
    final innerRect = ui.Rect.fromCenter(
      center: ui.Offset.zero,
      width: plateW - inset * 2,
      height: plateH - inset * 2,
    );
    final innerRRect = ui.RRect.fromRectAndRadius(innerRect, ui.Radius.circular(plateH * 0.10));

    canvas.drawRRect(
      innerRRect,
      Paint()
        ..shader = ui.Gradient.linear(
          ui.Offset(0, -plateH / 2),
          ui.Offset(0, plateH / 2),
          [const ui.Color(0xFFE60012), const ui.Color(0xFF99000B)],
        ),
    );

    // 5. Crisp White "AYO" Bold Text Centered Inside
    final tp = TextPainter(
      text: TextSpan(
        text: 'AYO',
        style: TextStyle(
          color: const ui.Color(0xFFFFFFFF),
          fontSize: plateH * 0.60,
          fontWeight: FontWeight.w900,
          letterSpacing: plateH * 0.05,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final maxTextW = innerRect.width * 0.88;
    if (tp.width > maxTextW) {
      final scale = maxTextW / tp.width;
      canvas.scale(scale);
    }
    tp.paint(canvas, ui.Offset(-tp.width / 2, -tp.height / 2));

    canvas.restore();

    final picture = recorder.endRecording();
    final out = await picture.toImage(outW, outH);
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    picture.dispose();
    image.dispose();

    if (data == null) throw Exception('Plate compositing failed');

    final outFile = File(
      '${Directory.systemTemp.path}/ayo_plate_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await outFile.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return outFile;
  }

  PlateDetectionResult? _findBestPlateCandidate(
      RecognizedText recognized,
      int imgW,
      int imgH,
      ) {
    if (recognized.blocks.isEmpty || imgW <= 0 || imgH <= 0) return null;

    _Candidate? best;

    // 1. Check all individual TextBlocks & TextLines
    for (final block in recognized.blocks) {
      // First check full block text (common for grouped 2-line plates e.g. "BR06G\n1908")
      final blockText = _cleanText(block.text);
      final blockScore = _scoreText(blockText, block.boundingBox, imgW, imgH);
      if (blockScore > 0) {
        final cand = _Candidate(
          rect: block.boundingBox,
          cornerPoints: block.cornerPoints,
          text: blockText,
          score: blockScore,
        );
        if (best == null || cand.score > best.score) {
          best = cand;
        }
      }

      // Check each line individually
      for (final line in block.lines) {
        final text = _cleanText(line.text);
        if (text.isEmpty) continue;

        final score = _scoreText(text, line.boundingBox, imgW, imgH);
        if (score > 0) {
          final cand = _Candidate(
            rect: line.boundingBox,
            cornerPoints: line.cornerPoints,
            text: text,
            score: score,
          );
          if (best == null || cand.score > best.score) {
            best = cand;
          }
        }
      }
    }

    // 2. Check 2-line stacked plates across all lines (e.g. Line 1: "BR06G", Line 2: "1908")
    final stackedCand = _findStackedPlateCandidate(recognized, imgW, imgH);
    if (stackedCand != null && (best == null || stackedCand.score > best.score)) {
      best = stackedCand;
    }

    // Minimum acceptable confidence score threshold
    if (best == null || best.score < 60.0) {
      return null;
    }

    // Compute angle from corner points if available
    double angle = 0.0;
    if (best.cornerPoints.length >= 2) {
      final p1 = best.cornerPoints[0];
      final p2 = best.cornerPoints[1];
      angle = math.atan2((p2.y - p1.y).toDouble(), (p2.x - p1.x).toDouble());
      // Constrain rotation to realistic bumper tilt (-35 to +35 degrees)
      if (angle.abs() > 0.61) angle = 0.0;
    }

    final rawRect = best.rect;
    final cx = (rawRect.center.dx / imgW).clamp(0.05, 0.95);
    final cy = (rawRect.center.dy / imgH).clamp(0.05, 0.95);
    final widthFrac = ((rawRect.width * 1.25) / imgW).clamp(0.12, 0.55);
    final heightFrac = ((rawRect.height * 1.30) / imgH).clamp(0.04, 0.35);

    return PlateDetectionResult(
      isDetected: true,
      cx: cx,
      cy: cy,
      widthFrac: widthFrac,
      heightFrac: heightFrac,
      angle: angle,
      detectedText: best.text,
      confidenceScore: best.score,
      boundingBox: rawRect,
      imgWidth: imgW,
      imgHeight: imgH,
    );
  }

  /// Evaluates two stacked text lines that together form a complete plate registration.
  _Candidate? _findStackedPlateCandidate(RecognizedText recognized, int imgW, int imgH) {
    final allLines = <TextLine>[];
    for (final b in recognized.blocks) {
      allLines.addAll(b.lines);
    }

    _Candidate? bestStacked;

    for (int i = 0; i < allLines.length; i++) {
      final l1 = allLines[i];
      final t1 = _cleanText(l1.text);
      if (t1.length < 2) continue;

      for (int j = 0; j < allLines.length; j++) {
        if (i == j) continue;
        final l2 = allLines[j];
        final t2 = _cleanText(l2.text);
        if (t2.length < 3) continue;

        // Check if l2 is directly below l1 (with generous tolerance for commercial plates)
        final verticalDist = l2.boundingBox.top - l1.boundingBox.bottom;
        final horizontalOverlap = math.min(l1.boundingBox.right, l2.boundingBox.right) -
            math.max(l1.boundingBox.left, l2.boundingBox.left);
        final horizontalCenterDist = (l1.boundingBox.center.dx - l2.boundingBox.center.dx).abs();

        if (verticalDist >= -20 &&
            verticalDist < l1.boundingBox.height * 2.5 &&
            (horizontalOverlap > 5 || horizontalCenterDist < l1.boundingBox.width * 0.7)) {
          final combined = t1 + t2;
          final mergedRect = ui.Rect.fromLTRB(
            math.min(l1.boundingBox.left, l2.boundingBox.left),
            math.min(l1.boundingBox.top, l2.boundingBox.top),
            math.max(l1.boundingBox.right, l2.boundingBox.right),
            math.max(l1.boundingBox.bottom, l2.boundingBox.bottom),
          );

          final score = _scoreText(combined, mergedRect, imgW, imgH);
          if (score >= 30.0) {
            final cand = _Candidate(
              rect: mergedRect,
              cornerPoints: l1.cornerPoints,
              text: '$t1 $t2',
              score: score + 20.0, // strong bonus for multi-line stacked plate coherence
            );
            if (bestStacked == null || cand.score > bestStacked.score) {
              bestStacked = cand;
            }
          }
        }
      }
    }

    return bestStacked;
  }

  /// Calculates a confidence score (0 to 100) for whether a text candidate is a license plate.
  double _scoreText(String clean, ui.Rect rect, int imgW, int imgH) {
    if (clean.length < 5 || clean.length > 14) return 0.0;

    double score = 0.0;

    // 1. Regex validation (e.g. BR06G1908, DL01AB1234, 22BH1234AA)
    if (_standardPlateRegex.hasMatch(clean)) {
      score += 80.0;
    } else if (_bhSeriesRegex.hasMatch(clean)) {
      score += 85.0;
    } else {
      // Partial match: Starts with valid state code (BR, DL, MH, etc.)
      if (clean.length >= 2) {
        final prefix = clean.substring(0, 2);
        if (_indianStateCodes.contains(prefix)) {
          score += 45.0;
        }
      }
      // Ends with 4 digits (standard Indian registration tail)
      if (RegExp(r'[0-9]{4}$').hasMatch(clean)) {
        score += 30.0;
      }
      // Contains valid numbers
      if (RegExp(r'[0-9]{3,4}').hasMatch(clean)) {
        score += 15.0;
      }
      // A real plate always has letters (state code / series). Pure numbers like
      // "12345" or "A2024" (dates, prices, signs) must not count as a plate.
      if (RegExp(r'[A-Z]').allMatches(clean).length < 2) {
        score -= 30.0;
      }
    }

    // 2. Aspect Ratio Filter:
    // Standard 1-line plate: aspect 2.2 to 5.0
    // Standard 2-line plate (like trucks / bikes): aspect 1.1 to 2.2
    final aspect = rect.width / (rect.height > 0 ? rect.height : 1.0);
    if (aspect >= 2.0 && aspect <= 5.5) {
      score += 15.0;
    } else if (aspect >= 1.0 && aspect < 2.0) {
      score += 15.0; // Two-line square plate
    } else {
      score -= 20.0; // excessively tall or thin text
    }

    // 3. Position Prior:
    // Vehicle plates are in the lower 75% of the vehicle/bumper
    final relativeY = rect.center.dy / (imgH > 0 ? imgH : 1.0);
    if (relativeY >= 0.25 && relativeY <= 0.95) {
      score += 10.0;
    } else if (relativeY < 0.15) {
      score -= 25.0; // too high up
    }

    return score;
  }

  /// Cleans text, removes whitespace/special chars, and strips 'IND' prefix if present on HSRP plates.
  String _cleanText(String input) {
    String clean = input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (clean.startsWith('IND') && clean.length >= 7) {
      clean = clean.substring(3);
    }
    return clean;
  }
}

class _Candidate {
  _Candidate({
    required this.rect,
    required this.cornerPoints,
    required this.text,
    required this.score,
  });

  final ui.Rect rect;
  final List<math.Point<int>> cornerPoints;
  final String text;
  final double score;
}
