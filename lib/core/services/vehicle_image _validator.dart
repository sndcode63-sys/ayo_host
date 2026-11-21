import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart'
    show ImageLabeler, ImageLabelerOptions, ImageLabel;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart'
    show InputImage;

/// Result of checking whether a listing photo really shows a car / bike.
class VehicleVerdict {
  const VehicleVerdict({
    required this.ok,
    this.title = '',
    this.message = '',
    this.labels = const [],
  });

  final bool ok;
  final String title;
  final String message;

  /// Top ML Kit labels (debug / logging only).
  final List<String> labels;

  static const VehicleVerdict accepted = VehicleVerdict(ok: true);
}

/// On-device "is this a car / bike photo?" gate (Zoomcar-style).
///
/// Uses ML Kit **Image Labeling** (object / scene labels). The plate OCR model
/// (`google_mlkit_text_recognition`) can only read text - it can NOT tell a car
/// from a selfie, a wall or a screenshot, which is why bad photos got through.
class VehicleImageValidator {
  VehicleImageValidator._();
  static final VehicleImageValidator instance = VehicleImageValidator._();

  // Car specific
  static const _carWords = <String>[
    'car', 'sedan', 'suv', 'hatchback', 'van', 'minivan', 'truck', 'pickup truck',
    'jeep', 'taxi', 'sports car', 'supercar', 'luxury vehicle', 'station wagon',
    'compact car', 'mid-size car', 'full-size car', 'family car', 'city car',
    'off-road vehicle', 'crossover', 'coupe', 'convertible', 'limousine',
  ];

  // Bike specific
  static const _bikeWords = <String>[
    'motorcycle', 'motorbike', 'motor scooter', 'scooter', 'moped', 'dirt bike',
    'bicycle', 'cruiser', 'handlebar', 'kickstand', 'motorcycle accessories',
    'bicycle wheel', 'bicycle part', 'saddle',
  ];

  // Neutral vehicle clues (valid for both cars and bikes)
  static const _genericVehicleWords = <String>[
    'vehicle', 'motor vehicle', 'land vehicle', 'automotive', 'automotive design',
    'automotive exterior', 'automotive tire', 'automotive lighting', 'auto part',
    'wheel', 'tire', 'tyre', 'rim', 'alloy wheel', 'spoke', 'bumper', 'headlight',
    'hood', 'windshield', 'grille', 'fender', 'license plate',
    'vehicle registration plate', 'exhaust', 'mirror',
  ];

  // Cockpit / dashboard / seats clues for INTERIOR slots
  static const _interiorWords = <String>[
    'steering wheel', 'steering', 'dashboard', 'speedometer', 'odometer', 'gauge',
    'instrument cluster', 'gear stick', 'gear shift', 'center console', 'console',
    'car seat', 'seat belt', 'headrest', 'cockpit', 'rear-view mirror',
    'rearview mirror', 'air vent', 'infotainment', 'vehicle door', 'car door',
    'tachometer', 'fuel gauge', 'handlebar',
  ];

  static bool _hasWord(String label, String word) {
    final l = label.toLowerCase().trim();
    if (l == word) return true;
    return RegExp('\\b${RegExp.escape(word)}\\b').hasMatch(l);
  }

  static double _best(List<ImageLabel> labels, List<String> words) {
    var best = 0.0;
    for (final l in labels) {
      for (final w in words) {
        if (_hasWord(l.label, w)) {
          if (l.confidence > best) best = l.confidence;
          break;
        }
      }
    }
    return best;
  }

  static int _weakCount(List<ImageLabel> labels, List<String> words, double min) {
    var n = 0;
    for (final l in labels) {
      if (l.confidence < min) continue;
      if (words.any((w) => _hasWord(l.label, w))) n++;
    }
    return n;
  }

  /// Validates that [file] shows a car / bike (or, for [interior] slots, a vehicle cabin / console).
  ///
  /// Fails OPEN (accepts) only if ML Kit itself crashes, so a device problem can't block hosts.
  Future<VehicleVerdict> validate(
      File file, {
        required bool isBike,
        required bool interior,
      }) async {
    final labeler = ImageLabeler(options: ImageLabelerOptions(confidenceThreshold: 0.30));
    try {
      final labels = await labeler.processImage(InputImage.fromFile(file));
      final top = (labels.toList()..sort((a, b) => b.confidence.compareTo(a.confidence)))
          .take(8)
          .map((l) => '${l.label} ${(l.confidence * 100).toStringAsFixed(0)}%')
          .toList();
      debugPrint('[VehicleImageValidator] interior=$interior bike=$isBike labels=$top');

      final car = _best(labels, _carWords);
      final bike = _best(labels, _bikeWords);
      final generic = _best(labels, _genericVehicleWords);
      final cabin = _best(labels, _interiorWords);
      final anyVehicleWeak = _weakCount(
        labels,
        [..._carWords, ..._bikeWords, ..._genericVehicleWords, ..._interiorWords],
        0.30,
      );

      if (interior) {
        final ok = cabin >= 0.40 ||
            car >= 0.50 ||
            bike >= 0.50 ||
            generic >= 0.50 ||
            anyVehicleWeak >= 2;
        if (ok) return VehicleVerdict.accepted;
        return VehicleVerdict(
          ok: false,
          title: isBike ? 'Not a bike console photo' : 'Not a car interior photo',
          message: isBike
              ? 'This photo does not look like your bike. Please take a clear photo of the bike\'s speedometer / odometer console.'
              : 'This photo does not look like a car interior. Please take a clear photo of the dashboard / seats inside your car.',
          labels: top,
        );
      }

      // Exterior
      final anyVehicle = car >= 0.50 ||
          bike >= 0.50 ||
          generic >= 0.50 ||
          anyVehicleWeak >= 2;
      if (!anyVehicle) {
        return VehicleVerdict(
          ok: false,
          title: 'Photo Rejected: No Vehicle Found',
          message: 'Only clear photos of a car or a bike are accepted. '
              'Selfies, documents, screenshots, random objects and empty places are not allowed.',
          labels: top,
        );
      }

      // Soft type-mismatch check (only when the model is very sure of the OTHER type)
      if (isBike && car >= 0.75 && bike < 0.30) {
        return VehicleVerdict(
          ok: false,
          title: 'This looks like a car',
          message: 'You are listing a BIKE, but this photo shows a car. Please upload a photo of your bike.',
          labels: top,
        );
      }
      if (!isBike && bike >= 0.75 && car < 0.30 && generic < 0.50) {
        return VehicleVerdict(
          ok: false,
          title: 'This looks like a bike',
          message: 'You are listing a CAR, but this photo shows a bike. Please upload a photo of your car.',
          labels: top,
        );
      }
      return VehicleVerdict.accepted;
    } catch (e) {
      debugPrint('[VehicleImageValidator] ML Kit error (accepting photo): $e');
      return VehicleVerdict.accepted;
    } finally {
      await labeler.close();
    }
  }
}
