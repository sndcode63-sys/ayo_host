import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/services/google_maps_service.dart';
import '../../core/services/toast_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../state/controllers.dart';
import 'app_image_view.dart';
import 'cards.dart';
import 'inputs.dart';

/// 4-Option Location Selection Component:
/// 1. Enter Address Manually
/// 2. Auto-fetch by 6-digit Indian PIN Code
/// 3. Device Current GPS Location
/// 4. Google Maps Search & Place Picker
class PickupLocationPickerCard extends StatelessWidget {
  const PickupLocationPickerCard({
    super.key,
    required this.onLocationChanged,
  });

  final VoidCallback onLocationChanged;

  @override
  Widget build(BuildContext context) {
    final ob = context.watch<OnboardingController>();
    final hasAddress = ob.pickupAddress.trim().isNotEmpty;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.location_on_rounded, color: AppColors.primary, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('PICKUP LOCATION', style: AppText.fieldLabel),
                      const SizedBox(height: 2),
                      Text(
                        'Where guests will pick up your vehicle',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
              if (hasAddress)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_rounded, color: AppColors.success, size: 12),
                      SizedBox(width: 4),
                      Text(
                        'VERIFIED',
                        style: TextStyle(color: AppColors.success, fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'REQUIRED',
                    style: TextStyle(color: AppColors.primary, fontSize: 9.5, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),

          if (hasAddress) ...[
            // Confirmed Address Display
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1924),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.pin_drop_rounded, color: AppColors.primary, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ob.pickupAddress,
                          style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.35, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (ob.pincode.isNotEmpty)
                        _ChipPill(icon: Icons.tag_rounded, label: 'PIN: ${ob.pincode}'),
                      if (ob.pickupLat != null && ob.pickupLng != null)
                        _ChipPill(
                          icon: Icons.my_location_rounded,
                          label: '${ob.pickupLat!.toStringAsFixed(4)}°, ${ob.pickupLng!.toStringAsFixed(4)}°',
                        ),
                    ],
                  ),
                  if (ob.pickupLat != null && ob.pickupLng != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: AppImageView(
                        url: GoogleMapsService.staticMapUrl(ob.pickupLat!, ob.pickupLng!),
                        height: 120,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: BorderSide(color: AppColors.cardBorder),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.edit_rounded, size: 15),
                    label: const Text('Edit Address', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    onPressed: () => _showManualAddressDialog(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.edit_location_alt_rounded, size: 15),
                    label: const Text('Change Method', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    onPressed: () => _showLocationOptionsSheet(context),
                  ),
                ),
              ],
            ),
          ] else ...[
            // 4 Clear Options to set address
            const Text(
              'Select one of the 4 methods below to set vehicle pickup location:',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            ),
            const SizedBox(height: 12),
            _OptionTile(
              icon: Icons.search_rounded,
              color: const Color(0xFF2563EB),
              title: 'Search on Google Maps',
              subtitle: 'Search any landmark, society, road, or city',
              onTap: () => _showGoogleMapsSearchSheet(context),
            ),
            const SizedBox(height: 8),
            _OptionTile(
              icon: Icons.my_location_rounded,
              color: const Color(0xFF10B981),
              title: 'Use Current Location (GPS)',
              subtitle: 'Instant 1-tap fetch from your phone’s GPS',
              isLoading: ob.locationLoading,
              onTap: () => _useCurrentGpsLocation(context),
            ),
            const SizedBox(height: 8),
            _OptionTile(
              icon: Icons.markunread_mailbox_outlined,
              color: const Color(0xFFF59E0B),
              title: 'Enter by PIN Code',
              subtitle: '6-digit pincode auto-fills City, State & Area',
              isLoading: ob.pincodeLoading,
              onTap: () => _showPincodeDialog(context),
            ),
            const SizedBox(height: 8),
            _OptionTile(
              icon: Icons.edit_note_rounded,
              color: const Color(0xFF8B5CF6),
              title: 'Enter Address Manually',
              subtitle: 'Type building, street, area, city & state',
              onTap: () => _showManualAddressDialog(context),
            ),
          ],
        ],
      ),
    );
  }

  void _showLocationOptionsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      backgroundColor: const Color(0xFF181523),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 16),
              const Text('Select Location Method', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _OptionTile(
                icon: Icons.search_rounded,
                color: const Color(0xFF2563EB),
                title: 'Search on Google Maps',
                subtitle: 'Search any landmark or area',
                onTap: () {
                  Navigator.pop(ctx);
                  _showGoogleMapsSearchSheet(context);
                },
              ),
              const SizedBox(height: 8),
              _OptionTile(
                icon: Icons.my_location_rounded,
                color: const Color(0xFF10B981),
                title: 'Use Current Location (GPS)',
                subtitle: 'Instant 1-tap phone GPS fetch',
                onTap: () {
                  Navigator.pop(ctx);
                  _useCurrentGpsLocation(context);
                },
              ),
              const SizedBox(height: 8),
              _OptionTile(
                icon: Icons.markunread_mailbox_outlined,
                color: const Color(0xFFF59E0B),
                title: 'Enter by PIN Code',
                subtitle: 'Auto-fill from 6-digit pin',
                onTap: () {
                  Navigator.pop(ctx);
                  _showPincodeDialog(context);
                },
              ),
              const SizedBox(height: 8),
              _OptionTile(
                icon: Icons.edit_note_rounded,
                color: const Color(0xFF8B5CF6),
                title: 'Enter Address Manually',
                subtitle: 'Type address fields manually',
                onTap: () {
                  Navigator.pop(ctx);
                  _showManualAddressDialog(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _useCurrentGpsLocation(BuildContext context) async {
    final c = context.read<OnboardingController>();
    final ok = await c.autoFetchCurrentLocation();
    if (ok) {
      onLocationChanged();
    }
  }

  void _showGoogleMapsSearchSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF15141D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _GoogleMapsSearchModal(
        onSelected: (GooglePlaceResult res) {
          final c = context.read<OnboardingController>();
          c.setPickupLocation(
            address: res.formattedAddress,
            pin: res.pincode,
            lat: res.lat,
            lng: res.lng,
          );
          onLocationChanged();
          ToastService.showSuccess('Location selected from Google Maps');
        },
      ),
    );
  }

  void _showPincodeDialog(BuildContext context) {
    final pinController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1C28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.pin_drop_rounded, color: AppColors.primary, size: 20),
            SizedBox(width: 8),
            Text('Enter PIN Code', style: TextStyle(color: Colors.white, fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your 6-digit Indian PIN Code to fetch city, district, and state:',
              style: TextStyle(color: Color(0xFFC7CAD1), fontSize: 12),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: pinController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              autofocus: true,
              style: const TextStyle(color: Colors.white, fontSize: 18, letterSpacing: 3, fontWeight: FontWeight.bold),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF282535),
                hintText: '560038',
                hintStyle: const TextStyle(color: Colors.white24, letterSpacing: 3),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                prefixIcon: const Icon(Icons.local_post_office_outlined, color: AppColors.primary),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              final pin = pinController.text.trim();
              if (pin.length != 6) {
                ToastService.showWarning('Please enter a valid 6-digit pincode');
                return;
              }
              Navigator.pop(ctx);
              final c = context.read<OnboardingController>();
              final ok = await c.fetchAddressFromPincode(pin);
              if (ok) {
                onLocationChanged();
              }
            },
            child: const Text('Fetch Address', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showManualAddressDialog(BuildContext context) {
    final c = context.read<OnboardingController>();
    final addressCtrl = TextEditingController(text: c.pickupAddress);
    final pinCtrl = TextEditingController(text: c.pincode);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1C28),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Enter Address Manually', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                IconButton(icon: const Icon(Icons.close, color: Colors.white60), onPressed: () => Navigator.pop(ctx)),
              ],
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Pincode (6 Digits)',
              hint: 'e.g. 843302',
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Full Pickup Address',
              hint: 'House/Flat No, Building, Street, Locality, City, State',
              controller: addressCtrl,
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size(double.infinity, 46),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                final addr = addressCtrl.text.trim();
                final pin = pinCtrl.text.trim();
                if (addr.isEmpty) {
                  ToastService.showWarning('Please enter pickup address');
                  return;
                }
                c.setPickupLocation(address: addr, pin: pin);
                Navigator.pop(ctx);
                onLocationChanged();
                ToastService.showSuccess('Address saved');
              },
              child: const Text('Save Address', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isLoading = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1C28),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: Color(0xFFC7CAD1), fontSize: 11)),
                ],
              ),
            ),
            if (isLoading)
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
            else
              const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.white38),
          ],
        ),
      ),
    );
  }
}

class _ChipPill extends StatelessWidget {
  const _ChipPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF282535),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Modal for searching places on Google Maps via Google Geocoding / Places API.
class _GoogleMapsSearchModal extends StatefulWidget {
  const _GoogleMapsSearchModal({required this.onSelected});
  final ValueChanged<GooglePlaceResult> onSelected;

  @override
  State<_GoogleMapsSearchModal> createState() => _GoogleMapsSearchModalState();
}

class _GoogleMapsSearchModalState extends State<_GoogleMapsSearchModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<GooglePlaceResult> _results = [];
  bool _loading = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    if (query.trim().length < 2) {
      setState(() {
        _results = [];
        _loading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      setState(() => _loading = true);
      final list = await GoogleMapsService.instance.searchPlaces(query);
      if (mounted) {
        setState(() {
          _results = list;
          _loading = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: const Color(0xFF2563EB).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.map_rounded, color: Color(0xFF2563EB), size: 18),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Search Google Maps', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              IconButton(icon: const Icon(Icons.close, color: Colors.white60), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchCtrl,
            autofocus: true,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            onChanged: _onQueryChanged,
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF22202E),
              hintText: 'Search landmark, society, road, or city...',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF2563EB)),
              suffixIcon: _loading
                  ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)))
                  : (_searchCtrl.text.isNotEmpty
                      ? IconButton(icon: const Icon(Icons.clear, color: Colors.white38, size: 18), onPressed: () { _searchCtrl.clear(); _onQueryChanged(''); })
                      : null),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _results.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.location_city_rounded, size: 40, color: Colors.white.withValues(alpha: 0.2)),
                        const SizedBox(height: 8),
                        Text(
                          _searchCtrl.text.trim().length >= 2 && !_loading
                              ? 'No locations found. Try searching with city name.'
                              : 'Type a locality or landmark in India\ne.g. "Amghatta Sitamarhi", "Koramangala Bangalore"',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: _results.length,
                    separatorBuilder: (context, index) => Divider(color: Colors.white.withValues(alpha: 0.06), height: 1),
                    itemBuilder: (ctx, i) {
                      final item = _results[i];
                      return Material(
                        color: Colors.transparent,
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFF22202E),
                            child: Icon(Icons.pin_drop_rounded, color: AppColors.primary, size: 18),
                          ),
                          title: Text(
                            item.area.isNotEmpty ? '${item.area}, ${item.city}' : (item.city.isNotEmpty ? item.city : item.formattedAddress),
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            item.formattedAddress,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white30),
                          onTap: () {
                            Navigator.pop(context);
                            widget.onSelected(item);
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
