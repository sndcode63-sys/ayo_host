import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/services/push_service.dart';
import '../../../core/services/toast_service.dart';
import '../../../state/controllers.dart';
import '../../widgets/chrome.dart';
import '../earnings/earnings_screen.dart';
import '../documents/vehicle_documents_screen.dart';
import '../menu/more_menu_screen.dart';
import '../notifications/notifications_screen.dart';
import '../trips/scan_handover_screen.dart';
import '../trips/upcoming_trips_screen.dart';
import 'dashboard_screen.dart';
import 'fleet_screen.dart';

/// Hosts the 3 bottom-nav tabs: Dashboard, Fleet, More.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  static const route = '/home';

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  Timer? _notificationPollTimer;
  DateTime? _lastBackPressTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DashboardController>().load(silent: true);
      context.read<ProfileController>().load(silent: true);

      // Push: register FCM token with backend and keep the unread badge fresh.
      final notifications = context.read<NotificationController>();
      PushService.onActivity = () {
        notifications.syncLatestNotifications();
      };
      PushService.onNotificationTapped = (payload) {
        if (!mounted) return;
        final type = (payload ?? '').toUpperCase();
        if (type.contains('HANDOVER') || type.contains('SCAN')) {
          Navigator.pushNamed(context, ScanHandoverScreen.route);
        } else if (type.contains('TRIP') || type.contains('BOOKING')) {
          Navigator.pushNamed(context, UpcomingTripsScreen.route);
        } else if (type.contains('PAYOUT') || type.contains('EARNING')) {
          Navigator.pushNamed(context, EarningsScreen.route);
        } else if (type.contains('DOCUMENT') || type.contains('VEHICLE')) {
          Navigator.pushNamed(context, VehicleDocumentsScreen.route);
        } else {
          Navigator.pushNamed(context, NotificationsScreen.route);
        }
      };
      notifications.load();
      PushService.init();

      // Background periodic check: auto-sync new notifications from API every 30 seconds
      _notificationPollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) {
          context.read<NotificationController>().syncLatestNotifications();
        }
      });
    });
  }

  @override
  void dispose() {
    _notificationPollTimer?.cancel();
    super.dispose();
  }

  void _handlePopInvoked(bool didPop, dynamic result) {
    if (didPop) return;

    // 1. If host is on Fleet or More menu, pressing back returns to Home/Dashboard first
    if (_index != 0) {
      setState(() => _index = 0);
      return;
    }

    // 2. Double-tap back button to exit on Home/Dashboard
    final now = DateTime.now();
    if (_lastBackPressTime == null || now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      ToastService.showInfo('Press back again to exit');
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const DashboardScreen(),
      const FleetScreen(),
      const MoreMenuScreen(),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _handlePopInvoked,
      child: Scaffold(
        extendBody: true,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.fastEaseInToSlowEaseOut,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            final scale = Tween<double>(begin: 0.98, end: 1.0).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            );
            return FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: scale,
                child: child,
              ),
            );
          },
          child: KeyedSubtree(
            key: ValueKey<int>(_index),
            child: pages[_index],
          ),
        ),
        bottomNavigationBar: AyoBottomNav(
          currentIndex: _index,
          onTap: (i) => setState(() => _index = i),
        ),
      ),
    );
  }
}
