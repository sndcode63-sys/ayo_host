import '../../widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/services/toast_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/animation_utils.dart';
import '../../../data/models/models.dart';
import '../../../state/controllers.dart';
import '../../widgets/cards.dart';
import '../../widgets/inputs.dart';
import '../earnings/earnings_screen.dart';
import '../notifications/notifications_screen.dart';
import '../../widgets/app_image_view.dart';
import '../account/account_details_screen.dart';
import 'fleet_screen.dart';
import '../documents/vehicle_documents_screen.dart';
import '../onboarding/host_profile_setup_screen.dart';
import '../onboarding/payout_setup_screen.dart';
import '../onboarding/vehicle_details_screen.dart';
import '../trips/scan_handover_screen.dart';
import '../trips/upcoming_trips_screen.dart';

/// AYO Host Dashboard — revenue, fleet stats, next handover, My Fleet, current geolocation.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static final _money = NumberFormat.currency(symbol: '₹', decimalDigits: 0);
  String _categoryFilter = 'ALL'; // ALL / CAR / BIKE

  void _showVehicleDetailsSheet(BuildContext context, Vehicle vehicle) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.fieldBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 80,
                      height: 60,
                      color: AppColors.fieldFill,
                      child: AppImageView(
                        url: vehicle.imageUrl,
                        width: 80,
                        height: 60,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F3F6),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                vehicle.isBike ? '🏍️ Bike' : '🚗 Car',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF1E2022)),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                vehicle.name,
                                style: AppText.screenTitle.copyWith(fontSize: 18),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${vehicle.year} · ${vehicle.bodyType} · ${vehicle.transmission}',
                          style: AppText.body.copyWith(fontSize: 11, color: AppColors.textMuted),
                        ),
                        if (vehicle.plate.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            vehicle.plate,
                            style: AppText.captionCaps.copyWith(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ],
                    ),
                  ),
                  StatusPill.auto(vehicle.status),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              _DetailRow(label: 'Daily Rate', value: '₹${vehicle.dailyRate.toInt()} / day'),
              _DetailRow(label: 'Hourly Rate', value: vehicle.hourlyRate > 0 ? '₹${vehicle.hourlyRate.toInt()} / hr' : 'Not Enabled'),
              _DetailRow(label: 'Pickup Address', value: (vehicle.address?.isNotEmpty == true) ? vehicle.address! : 'Location not specified'),
              _DetailRow(label: 'Listing Status', value: vehicle.status),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => VehicleDocumentsScreen(vehicleId: vehicle.id),
                          ),
                        );
                      },
                      icon: const Icon(Icons.description_outlined, size: 16),
                      label: const Text('Documents & Review'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dash = context.watch<DashboardController>();
    final allVehicles = dash.vehicles;
    final carVehicles = allVehicles.where((v) => !v.isBike).toList();
    final bikeVehicles = allVehicles.where((v) => v.isBike).toList();

    final filteredVehicles = switch (_categoryFilter) {
      'CAR' => carVehicles,
      'BIKE' => bikeVehicles,
      _ => allVehicles,
    };

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).padding.bottom + 88,
          right: 4,
        ),
        child: ScaleOnPress(
          onTap: () {
            context.read<OnboardingController>().resetVehicleDraft();
            Navigator.pushNamed(context, VehicleDetailsScreen.route);
          },
          child: FloatingActionButton(
            heroTag: 'dashboard_add_vehicle_fab',
            elevation: 6,
            onPressed: () {
              context.read<OnboardingController>().resetVehicleDraft();
              Navigator.pushNamed(context, VehicleDetailsScreen.route);
            },
            backgroundColor: const Color(0xFFFE001A),
            shape: const CircleBorder(),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
          ),
        ),
      ),
      body: (dash.stats == null && dash.loading)
          ? const DashboardShimmer()
          : RefreshIndicator(
              color: const Color(0xFFFE001A),
              onRefresh: () => context.read<DashboardController>().load(),
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  // Top Red Header Container
                  _RedHeaderContainer(dash: dash),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 88),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const SizedBox(height: 12),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 90),
                      child: _OnboardingStatusBanner(status: dash.onboardingStatus),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 140),
                      child: _RevenueCard(stats: dash.stats, money: _money),
                    ),
                    const SizedBox(height: 12),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 190),
                      child: _StatsRow(stats: dash.stats),
                    ),
                    const SizedBox(height: 18),
                    if (dash.activeTrips.isNotEmpty) ...[
                      SectionHeader(
                        title: 'Active Trips',
                        trailing: '${dash.activeTrips.length} Live',
                      ),
                      const SizedBox(height: 10),
                      for (final t in dash.activeTrips) ...[
                        _TripActionCard(trip: t, isActive: true),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 10),
                    ],
                    if (dash.upcomingTrips.isNotEmpty) ...[
                      GestureDetector(
                        onTap: () => Navigator.pushNamed(context, UpcomingTripsScreen.route),
                        child: SectionHeader(
                          title: 'Upcoming Trips & Handover',
                          trailing: 'View All (${dash.upcomingTrips.length})',
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final t in dash.upcomingTrips.take(2)) ...[
                        _TripActionCard(trip: t, isActive: false),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 10),
                    ],
                    SectionHeader(
                      title: 'My Fleet',
                      trailing: '${allVehicles.length} Listed',
                      trailingColor: AppColors.textMuted,
                    ),
                    const SizedBox(height: 8),
                    // Category Filter Tabs
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _DashboardFilterChip(
                            label: 'All (${allVehicles.length})',
                            selected: _categoryFilter == 'ALL',
                            onTap: () => setState(() => _categoryFilter = 'ALL'),
                          ),
                          const SizedBox(width: 8),
                          _DashboardFilterChip(
                            label: 'Cars 🚗 (${carVehicles.length})',
                            selected: _categoryFilter == 'CAR',
                            onTap: () => setState(() => _categoryFilter = 'CAR'),
                          ),
                          const SizedBox(width: 8),
                          _DashboardFilterChip(
                            label: 'Bikes 🏍️ (${bikeVehicles.length})',
                            selected: _categoryFilter == 'BIKE',
                            onTap: () => setState(() => _categoryFilter = 'BIKE'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (filteredVehicles.isEmpty)
                      AppCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(
                              _categoryFilter == 'BIKE' ? Icons.two_wheeler_outlined : Icons.directions_car_outlined,
                              size: 48,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              dash.vehiclesLoadFailed
                                  ? "Couldn't load vehicles"
                                  : (_categoryFilter == 'BIKE'
                                      ? 'No bikes listed yet'
                                      : _categoryFilter == 'CAR'
                                          ? 'No cars listed yet'
                                          : 'No vehicles listed yet'),
                              style: AppText.sectionTitle,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              dash.vehiclesLoadFailed
                                  ? 'Pull down to refresh and try again'
                                  : 'Tap + button to list your ${_categoryFilter == "BIKE" ? "bike" : "vehicle"} on Ayo',
                              style: AppText.body.copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final v in filteredVehicles) ...[
                        _CarTile(
                          vehicle: v,
                          onTap: () => _showVehicleDetailsSheet(context, v),
                        ),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Official Red Header Container matching Image 3 (Strictly NO car image overlay as requested)
/// Fully dynamic: Interactive Date & Time pickers, Dynamic GPS/Profile Location, Dynamic Avatar, Dynamic Name
class _RedHeaderContainer extends StatefulWidget {
  const _RedHeaderContainer({required this.dash});

  final DashboardController dash;

  @override
  State<_RedHeaderContainer> createState() => _RedHeaderContainerState();
}

class _RedHeaderContainerState extends State<_RedHeaderContainer> {
  String? _selectedCity;
  bool _isLocating = false;

  @override
  void initState() {
    super.initState();
    _loadSavedCity();
  }

  Future<void> _loadSavedCity() async {
    final saved = await SecureStorageService.getSelectedCity();
    if (saved != null && saved.trim().isNotEmpty && mounted) {
      setState(() {
        _selectedCity = saved.trim();
      });
    }
  }

  Future<void> _updateCity(String city) async {
    setState(() {
      _selectedCity = city;
    });
    await SecureStorageService.saveSelectedCity(city);
    ToastService.showSuccess('Host Location set to $city');
  }

  Future<void> _detectGpsLocation() async {
    setState(() => _isLocating = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        ToastService.showWarning('Location permission is needed to detect current city');
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );

      final placemarks = await placemarkFromCoordinates(pos.latitude, pos.longitude);
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final city = place.locality?.isNotEmpty == true
            ? place.locality!
            : (place.subAdministrativeArea?.isNotEmpty == true
                ? place.subAdministrativeArea!
                : (place.administrativeArea ?? 'Location'));

        if (mounted) {
          await _updateCity(city);
        }
      }
    } catch (e) {
      ToastService.showInfo('Could not detect live GPS city. Showing profile city.');
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _showLocationPicker(String currentCity) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _LocationPickerModal(
        currentCity: currentCity,
        onSelectCity: (city) => _updateCity(city),
        onDetectGps: _detectGpsLocation,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final hostProfile = widget.dash.hostProfile;

    // 1. Dynamic Location: selectedCity ?? profile city ?? auth host city ?? 'Select Location'
    final locationText = _selectedCity ??
        (hostProfile?.city.isNotEmpty == true
            ? hostProfile!.city
            : (auth.host?.city.isNotEmpty == true
                ? auth.host!.city
                : 'Select Location'));

    // 2. Dynamic Host Name:
    final firstName = hostProfile?.firstName.trim();
    final authName = auth.user?.name?.trim();
    final statsName = widget.dash.stats?.hostName.trim();
    final hostName = (firstName != null && firstName.isNotEmpty)
        ? firstName
        : (authName != null && authName.isNotEmpty)
            ? authName.split(' ').first
            : (statsName != null && statsName.isNotEmpty)
                ? statsName.split(' ').first
                : 'Host';

    // 3. Dynamic Avatar:
    final avatarUrl = hostProfile?.avatarUrl ?? hostProfile?.photoUrl ?? auth.host?.avatarUrl;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;
    String initials = 'H';
    if (hostProfile?.initials.isNotEmpty == true) {
      initials = hostProfile!.initials;
    } else if (hostName.isNotEmpty) {
      initials = hostName[0].toUpperCase();
    }

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFFFE001A),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: Color(0x33FE001A),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Bar: Location on left, Notification & Profile on right
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Location Dropdown
                  InkWell(
                    onTap: () => _showLocationPicker(locationText),
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _isLocating
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Icon(Icons.location_on_rounded, color: Colors.white, size: 20),
                          const SizedBox(width: 4),
                          Text(
                            locationText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 20),
                        ],
                      ),
                    ),
                  ),

                  // Notification Bell & Profile Avatar
                  Row(
                    children: [
                      // Notification Bell in white circle
                      Builder(
                        builder: (ctx) {
                          final unread = ctx.watch<NotificationController>().unread;
                          return InkWell(
                            onTap: () => Navigator.pushNamed(ctx, NotificationsScreen.route),
                            borderRadius: BorderRadius.circular(22),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  const Icon(
                                    Icons.notifications_none_rounded,
                                    size: 22,
                                    color: Color(0xFF1E2022),
                                  ),
                                  if (unread > 0)
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: Container(
                                        width: 8,
                                        height: 8,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFFE001A),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 10),

                      // Profile Avatar
                      InkWell(
                        onTap: () async {
                          final dashCtrl = context.read<DashboardController>();
                          await Navigator.pushNamed(context, AccountDetailsScreen.route);
                          if (mounted) {
                            dashCtrl.load();
                          }
                        },
                        borderRadius: BorderRadius.circular(22),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: Colors.white,
                            backgroundImage: hasAvatar ? NetworkImage(avatarUrl) : null,
                            child: hasAvatar
                                ? null
                                : Text(
                                    initials,
                                    style: const TextStyle(
                                      color: Color(0xFFFE001A),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // 2. Greeting (Strictly NO car image overlay as requested)
              Text(
                'Hello, $hostName 👋',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Ready to host today? Manage your fleet & earnings',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingStatusBanner extends StatelessWidget {
  const _OnboardingStatusBanner({this.status});

  final OnboardingStatus? status;

  @override
  Widget build(BuildContext context) {
    if (status == null) return const SizedBox.shrink();

    final isProfilePending = !status!.profileCompleted && status!.profile == null;
    final isPayoutPending = status!.profileCompleted && !status!.payoutCompleted && status!.kycStatus == 'NOT_STARTED';
    final isKycReviewing = status!.kycStatus == 'PENDING';
    final isVerified = status!.kycStatus == 'VERIFIED' || status!.onboardingCompleted;

    if (isProfilePending) {
      return AppCard(
        color: AppColors.warningSoft,
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AppColors.warning,
              radius: 18,
              child: Icon(Icons.person_outline_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Step 1 Remaining: Profile Setup', style: AppText.sectionTitle.copyWith(fontSize: 13, color: AppColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text('Set up name, DOB, and profile photo to start', style: AppText.body.copyWith(fontSize: 10.5, color: AppColors.textSecondary)),
                ],
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => Navigator.pushNamed(context, HostProfileSetupScreen.route),
              child: const Text('Complete', style: TextStyle(color: Colors.white, fontSize: 11)),
            ),
          ],
        ),
      );
    }

    if (isPayoutPending) {
      return AppCard(
        color: AppColors.warningSoft,
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AppColors.warning,
              radius: 18,
              child: Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Step 2 Remaining: Payout Setup', style: AppText.sectionTitle.copyWith(fontSize: 13, color: AppColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text('Link UPI or Bank Account for automatic payouts', style: AppText.body.copyWith(fontSize: 10.5, color: AppColors.textSecondary)),
                ],
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => Navigator.pushNamed(context, PayoutSetupScreen.route),
              child: const Text('Configure', style: TextStyle(color: Colors.white, fontSize: 11)),
            ),
          ],
        ),
      );
    }

    if (isKycReviewing) {
      final msg = status!.message.isNotEmpty
          ? status!.message
          : 'Your host KYC verification is in progress. Our team will verify your details within 24 hours.';
      return AppCard(
        color: AppColors.primarySoft,
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AppColors.primary,
              radius: 18,
              child: Icon(Icons.hourglass_top_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('KYC Verification Pending', style: AppText.sectionTitle.copyWith(fontSize: 13, color: AppColors.primary)),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('24h SLA', style: AppText.captionCaps.copyWith(color: Colors.white, fontSize: 8)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(msg, style: AppText.body.copyWith(fontSize: 10.5, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (isVerified) {
      return AppCard(
        color: AppColors.successSoft,
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AppColors.success,
              radius: 16,
              child: Icon(Icons.check_rounded, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Host Account Verified 🟢', style: AppText.sectionTitle.copyWith(fontSize: 13, color: AppColors.success)),
                  Text('Your host account is active. List vehicles to start earning on AYO.', style: AppText.body.copyWith(fontSize: 10, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _RevenueCard extends StatelessWidget {
  const _RevenueCard({required this.stats, required this.money});

  final DashboardStats? stats;
  final NumberFormat money;

  @override
  Widget build(BuildContext context) {
    final change = stats?.revenueChangePercent ?? 0;
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, EarningsScreen.route),
      child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card + 4),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.inkRaised, AppColors.ink],
        ),
        border: Border.all(color: AppColors.inkBorder),
        boxShadow: AppShadows.floating,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total host revenue',
                style: AppText.body.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF2FD071).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.trending_up_rounded,
                        size: 14, color: Color(0xFF2FD071)),
                    const SizedBox(width: 4),
                    Text(
                      '${change >= 0 ? '+' : ''}${change.toStringAsFixed(1)}%',
                      style: AppText.captionCaps.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF2FD071),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            money.format(stats?.totalRevenue ?? 0),
            style: AppText.screenTitle.copyWith(
              fontSize: 38,
              letterSpacing: -1.2,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'This month',
            style: AppText.captionCaps
                .copyWith(color: Colors.white.withValues(alpha: 0.5)),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    size: 18, color: Colors.white70),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '₹${(stats?.pendingPayout ?? 0).toInt()} pending payout${(stats?.payoutDate ?? '').isNotEmpty ? ' ${stats!.payoutDate}' : ''}',
                    style: AppText.body.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 20, color: Colors.white54),
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.stats});

  final DashboardStats? stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Active fleet', style: AppText.captionCaps),
                    const Icon(Icons.directions_car_filled_rounded,
                        size: 15, color: AppColors.primary),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${stats?.activeRides ?? 0} / ${stats?.totalVehicles ?? 0}',
                  style: AppText.screenTitle.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 2),
                Text('Active vehicles live',
                    style: AppText.body.copyWith(fontSize: 10)),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Occupancy', style: AppText.captionCaps),
                    const Icon(Icons.timelapse_rounded,
                        size: 15, color: AppColors.textMuted),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${stats?.occupancyPercent.toStringAsFixed(0) ?? '0'}%',
                  style: AppText.screenTitle.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 2),
                Text('Top host rating',
                    style: AppText.body.copyWith(fontSize: 10)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DashboardFilterChip extends StatelessWidget {
  const _DashboardFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ScaleOnPress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _CarTile extends StatelessWidget {
  const _CarTile({required this.vehicle, required this.onTap});

  final Vehicle vehicle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: AutoSlideVehicleImageCarousel(
              photos: vehicle.photos,
              fallbackUrl: vehicle.imageUrl,
              height: 175,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F3F6),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              vehicle.isBike ? '🏍️ Bike' : '🚗 Car',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF1E2022)),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              vehicle.name,
                              style: AppText.sectionTitle.copyWith(fontSize: 14),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        vehicle.displayPrice,
                        style: AppText.body.copyWith(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
                StatusPill.auto(vehicle.status),
                const SizedBox(width: 6),
                const Icon(Icons.chevron_right_rounded,
                    size: 18, color: AppColors.textMuted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppText.body.copyWith(fontSize: 11, color: AppColors.textMuted)),
          Flexible(
            child: Text(
              value,
              style: AppText.body.copyWith(fontSize: 11, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}


/// Active trip -> "End Trip"; upcoming trip -> "Cancel Trip".
class _TripActionCard extends StatelessWidget {
  const _TripActionCard({required this.trip, required this.isActive});

  final Trip trip;
  final bool isActive;

  Future<void> _confirmEnd(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End this trip?'),
        content: const Text('Confirm the car has been returned. If it is returned after the booked time, a late fee is charged automatically.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not yet')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('End Trip')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final ctrl = context.read<DashboardController>();
      final done = await ctrl.endTrip(trip.id);
      final late = ctrl.lastLateReturn;
      if (done && late != null && context.mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Late Return ⚠️'),
            content: Text(
              '${late['message'] ?? 'Vehicle returned late.'}\n\nLate hours: ${late['late_hours']}\nLate fee: ₹${late['late_fee_inr']}',
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
          ),
        );
      }
    }
  }

  Future<void> _confirmCancel(BuildContext context) async {
    final reasonController = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this trip?'),
        content: AppTextField(
          label: 'Reason',
          hint: 'Why are you cancelling?',
          controller: reasonController,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep trip')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cancel Trip')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final reason = reasonController.text.trim();
      await context.read<DashboardController>().cancelTrip(trip.id, reason.isEmpty ? 'Cancelled by host' : reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('MMM dd, hh:mm a');
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(trip.vehicle, style: AppText.sectionTitle.copyWith(fontSize: 13.5)),
          const SizedBox(height: 2),
          Text('Guest: ${trip.customer.name}', style: AppText.body.copyWith(fontSize: 11.5)),
          Text('${fmt.format(trip.startTime.toLocal())} → ${fmt.format(trip.endTime.toLocal())}',
              style: AppText.body.copyWith(fontSize: 11, color: AppColors.textMuted)),
          if (trip.cashDuePaise > 0) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.payments_outlined, size: 14, color: Color(0xFFB45309)),
                  const SizedBox(width: 5),
                  Text(
                    'Collect at Pickup: ₹${trip.cashDuePaise ~/ 100} (Cash / UPI)',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: isActive
                ? ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                    onPressed: () => _confirmEnd(context),
                    icon: const Icon(Icons.flag_rounded, size: 16, color: Colors.white),
                    label: const Text('End Trip / Car Returned', style: TextStyle(color: Colors.white)),
                  )
                : Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F52BA),
                            elevation: 0,
                          ),
                          onPressed: () => Navigator.pushNamed(
                            context,
                            ScanHandoverScreen.route,
                            arguments: trip,
                          ),
                          icon: const Icon(Icons.qr_code_scanner_rounded, size: 16, color: Colors.white),
                          label: const Text('Scan QR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _confirmCancel(context),
                          child: const Text('Cancel'),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _LocationPickerModal extends StatefulWidget {
  const _LocationPickerModal({
    required this.currentCity,
    required this.onSelectCity,
    required this.onDetectGps,
  });

  final String currentCity;
  final ValueChanged<String> onSelectCity;
  final VoidCallback onDetectGps;

  @override
  State<_LocationPickerModal> createState() => _LocationPickerModalState();
}

class _LocationPickerModalState extends State<_LocationPickerModal> {
  final _searchController = TextEditingController();
  final _customInputController = TextEditingController();
  String _query = '';
  bool _showCustomInput = false;

  static const List<String> _cities = [
    'Delhi NCR', 'Mumbai', 'Bengaluru', 'Hyderabad', 'Kolkata', 'Chennai',
    'Pune', 'Ahmedabad', 'Jaipur', 'Surat', 'Lucknow', 'Kanpur', 'Nagpur',
    'Indore', 'Thane', 'Bhopal', 'Visakhapatnam', 'Patna', 'Vadodara',
    'Ghaziabad', 'Ludhiana', 'Agra', 'Nashik', 'Ranchi', 'Faridabad',
    'Meerut', 'Rajkot', 'Varanasi', 'Srinagar', 'Aurangabad', 'Dhanbad',
    'Amritsar', 'Navi Mumbai', 'Prayagraj', 'Howrah', 'Gwalior',
    'Jabalpur', 'Coimbatore', 'Vijayawada', 'Jodhpur', 'Madurai', 'Raipur',
    'Kota', 'Guwahati', 'Chandigarh', 'Dehradun', 'Noida', 'Gurgaon',
    'Goa', 'Kochi', 'Thiruvananthapuram', 'Shimla', 'Jammu',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    _customInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _cities.where((c) {
      return c.toLowerCase().contains(_query.toLowerCase().trim());
    }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(Icons.location_on_rounded, color: Color(0xFFFE001A), size: 24),
                  const SizedBox(width: 8),
                  const Text(
                    'Select Host Location',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: Color(0xFF1E2022)),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 22),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Search Bar
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F5F7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _query = val),
                  decoration: InputDecoration(
                    hintText: 'Search city or state in India...',
                    hintStyle: const TextStyle(fontSize: 13.5, color: Color(0xFF9EA3AE)),
                    prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF9EA3AE), size: 20),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // GPS Button & Custom Input Toggle
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        widget.onDetectGps();
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFE001A).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFE001A).withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.my_location_rounded, color: Color(0xFFFE001A), size: 18),
                            SizedBox(width: 6),
                            Text(
                              'Use GPS Location',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFFFE001A)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() => _showCustomInput = !_showCustomInput);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F5F7),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFDCDFE4)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.edit_location_alt_rounded, color: Color(0xFF1E2022), size: 18),
                            SizedBox(width: 6),
                            Text(
                              'Type Location / Map',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF1E2022)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (_showCustomInput) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F5F7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: TextField(
                          controller: _customInputController,
                          decoration: const InputDecoration(
                            hintText: 'Enter custom address or city',
                            hintStyle: TextStyle(fontSize: 13, color: Color(0xFF9EA3AE)),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        final custom = _customInputController.text.trim();
                        if (custom.isNotEmpty) {
                          Navigator.pop(context);
                          widget.onSelectCity(custom);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFE001A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                      child: const Text('Set', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 14),
              const Text(
                'Available Cities in India',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF757575)),
              ),
              const SizedBox(height: 8),

              // Scrollable Cities List
              Expanded(
                child: ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (ctx, idx) {
                    final city = filtered[idx];
                    final isSelected = city.toLowerCase() == widget.currentCity.toLowerCase();
                    return Material(
                      color: Colors.transparent,
                      child: ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        leading: Icon(
                          Icons.location_city_rounded,
                          color: isSelected ? const Color(0xFFFE001A) : const Color(0xFF9EA3AE),
                          size: 20,
                        ),
                        title: Text(
                          city,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? const Color(0xFFFE001A) : const Color(0xFF1E2022),
                          ),
                        ),
                        trailing: isSelected
                            ? const Icon(Icons.check_circle_rounded, color: Color(0xFFFE001A), size: 20)
                            : const Icon(Icons.chevron_right_rounded, color: Color(0xFFDCDFE4), size: 18),
                        onTap: () {
                          Navigator.pop(context);
                          widget.onSelectCity(city);
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
