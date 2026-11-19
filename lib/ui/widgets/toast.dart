import 'dart:async';
import 'package:flutter/material.dart';

class AppToast {
  AppToast._();

  static GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  static GlobalKey<NavigatorState>? navigatorKey;

  static OverlayEntry? _activeOverlayEntry;
  static Timer? _dismissTimer;
  static final _ValueNotifier<double> _opacity = _ValueNotifier(1.0);

  static void show(
    String message, {
    ToastType type = ToastType.info,
    Duration duration = const Duration(seconds: 4),
  }) {
    Color accent;
    IconData icon;
    switch (type) {
      case ToastType.success:
        accent = const Color(0xFF2FD071);
        icon = Icons.check_circle_rounded;
        break;
      case ToastType.error:
        accent = const Color(0xFFFF4D5A);
        icon = Icons.error_rounded;
        break;
      case ToastType.warning:
        accent = const Color(0xFFFFB020);
        icon = Icons.warning_rounded;
        break;
      case ToastType.info:
        accent = const Color(0xFF9DA3FF);
        icon = Icons.info_rounded;
        break;
    }

    final overlay = navigatorKey?.currentState?.overlay;
    if (overlay != null) {
      _showOverlayToast(
        overlay: overlay,
        message: message,
        accent: accent,
        icon: icon,
        duration: duration,
      );
      return;
    }

    final messenger = messengerKey.currentState;
    if (messenger != null) {
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: accent, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF15131A),
          elevation: 8,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: accent.withValues(alpha: 0.35)),
          ),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          duration: duration,
        ),
      );
    }
  }

  static void _showOverlayToast({
    required OverlayState overlay,
    required String message,
    required Color accent,
    required IconData icon,
    required Duration duration,
  }) {
    _dismissTimer?.cancel();
    if (_activeOverlayEntry != null && _activeOverlayEntry!.mounted) {
      _activeOverlayEntry!.remove();
    }
    _activeOverlayEntry = null;
    _opacity.value = 1.0;

    late OverlayEntry entry;

    void dismiss() {
      _dismissTimer?.cancel();
      // Fade out over 300ms, then remove
      _opacity.value = 0.0;
      Future.delayed(const Duration(milliseconds: 300), () {
        if (entry.mounted) entry.remove();
        if (_activeOverlayEntry == entry) _activeOverlayEntry = null;
      });
    }

    entry = OverlayEntry(
      builder: (context) {
        final mediaQuery = MediaQuery.of(context);
        final bottomInset = mediaQuery.viewInsets.bottom;
        final bottomPad = mediaQuery.padding.bottom;
        final effectiveBottom = bottomInset > 0 ? bottomInset + 16 : bottomPad + 24;

        return Positioned(
          left: 16,
          right: 16,
          bottom: effectiveBottom,
          child: Material(
            color: Colors.transparent,
            child: ValueListenableBuilder<double>(
              valueListenable: _opacity,
              builder: (context, opacity, child) => TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: opacity),
                duration: opacity == 0.0
                    ? const Duration(milliseconds: 300) // fade out
                    : const Duration(milliseconds: 250), // fade in
                curve: opacity == 0.0 ? Curves.easeIn : Curves.easeOutCubic,
                builder: (context, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, (1.0 - value) * 16),
                    child: child,
                  ),
                ),
                child: child,
              ),
              child: GestureDetector(
                onTap: dismiss,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF15131A),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(icon, color: accent, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          message,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    _activeOverlayEntry = entry;
    overlay.insert(entry);

    // Auto-dismiss with fade-out after duration
    _dismissTimer = Timer(duration, dismiss);
  }

  static void showSuccess(String message) {
    show(message, type: ToastType.success);
  }

  static void showError(String message) {
    show(message, type: ToastType.error, duration: const Duration(seconds: 4));
  }

  static void showInfo(String message) {
    show(message, type: ToastType.info);
  }

  static void showWarning(String message) {
    show(message, type: ToastType.warning);
  }
}

/// Lightweight ValueNotifier alias used internally to trigger fade-out rebuild.
class _ValueNotifier<T> extends ValueNotifier<T> {
  _ValueNotifier(super.value);
}

enum ToastType {
  success,
  error,
  info,
  warning,
}
