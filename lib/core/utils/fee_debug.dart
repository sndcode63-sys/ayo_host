import 'dart:convert';

import 'package:flutter/foundation.dart';

/// GREEN console logs for the whole listing-fee flow.
///
/// Console me filter karo:  FEE-DEBUG
/// Logs sirf debug mode me aate hain. Release me bhi chahiye toh
/// `FeeDebug.enabled = true;` kar do (main.dart me).
class FeeDebug {
  FeeDebug._();

  static bool enabled = kDebugMode;

  /// true  -> agar backend order ka amount admin fee (is vehicle type ki) se alag ho,
  ///          toh Razorpay KHULEGA HI NAHI (user ko galat fee charge nahi hogi).
  /// false -> sirf green MISMATCH log aayega, payment chalega.
  static bool blockOnMismatch = true;

  static const String _green = '\u001b[32m';
  static const String _boldGreen = '\u001b[1;32m';
  static const String _reset = '\u001b[0m';

  /// Normal green line.
  static void log(String step, String message) => _emit(_green, step, message);

  /// Bold green line: final decision / mismatch / fallback.
  static void highlight(String step, String message) =>
      _emit(_boldGreen, step, message);

  static void _emit(String color, String step, String message) {
    if (!enabled) return;
    final text = '[FEE-DEBUG][$step] $message';
    // Long lines are chunked so every chunk keeps the green colour.
    const chunk = 700;
    for (var i = 0; i < text.length; i += chunk) {
      final end = (i + chunk < text.length) ? i + chunk : text.length;
      debugPrint('$color${text.substring(i, end)}$_reset', wrapWidth: 2000);
    }
  }

  /// Safe JSON for logging.
  static String encode(Object? data) {
    try {
      return jsonEncode(data);
    } catch (_) {
      return '$data';
    }
  }

  /// `₹499 (49900 paise)` — for logs.
  static String paise(int paise) => '${inr(paise)} ($paise paise)';

  /// `₹499` / `₹499.50` — also used in UI strings.
  static String inr(int paise) =>
      '₹${(paise / 100).toStringAsFixed(paise % 100 == 0 ? 0 : 2)}';
}
