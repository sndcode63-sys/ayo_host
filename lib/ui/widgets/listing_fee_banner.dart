import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/fee_debug.dart';
import '../../data/models/models.dart';
import '../../data/services/host_service.dart';

/// Shows the current admin-set listing fee (`GET /vehicles/listing-fee`).
/// Hidden if the fee can't be loaded, so it never blocks onboarding.
class ListingFeeBanner extends StatefulWidget {
  const ListingFeeBanner({super.key, this.vehicleType});

  final String? vehicleType;

  @override
  State<ListingFeeBanner> createState() => _ListingFeeBannerState();
}

class _ListingFeeBannerState extends State<ListingFeeBanner> {
  // Fresh from admin config every time this banner is created (never cached).
  late final Future<ListingFeeConfig> _future = HostService.getListingFee();
  ListingFeeConfig? _cfg;

  @override
  void initState() {
    super.initState();
    _future.then((cfg) {
      _cfg = cfg;
      _logShown();
    }, onError: (_) {});
  }

  @override
  void didUpdateWidget(covariant ListingFeeBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vehicleType != widget.vehicleType) _logShown();
  }

  void _logShown() {
    final cfg = _cfg;
    if (cfg == null) return;
    FeeDebug.highlight('BANNER',
        'showing ${cfg.displayFor(widget.vehicleType)} for type=${widget.vehicleType} (source: ${cfg.sourceFor(widget.vehicleType)})');
  }

  @override
  Widget build(BuildContext context) {
    final isBike = widget.vehicleType?.toUpperCase() == 'BIKE';

    return FutureBuilder<ListingFeeConfig>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) return const SizedBox.shrink();
        final fee = snap.data;
        final displayPrice = fee == null ? '' : fee.displayFor(widget.vehicleType);

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.inkBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isBike ? Icons.two_wheeler_rounded : Icons.directions_car_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.vehicleType != null
                          ? '${isBike ? "Bike" : "Car"} Listing Fee'
                          : 'One-time listing fee',
                      style: AppText.body.copyWith(
                          fontWeight: FontWeight.w700, color: Colors.white, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fee == null
                          ? 'Checking current fee…'
                          : (fee.bypass
                              ? 'No fee right now. Your listing goes straight to review.'
                              : 'Paid when you submit this ${isBike ? "bike" : "vehicle"} for review.'),
                      style: AppText.body.copyWith(
                          fontSize: 12, color: Colors.white.withValues(alpha: 0.62)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (fee == null)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54),
                )
              else
                Text(
                  displayPrice,
                  style: AppText.screenTitle.copyWith(fontSize: 22, color: Colors.white),
                ),
            ],
          ),
        );
      },
    );
  }
}
