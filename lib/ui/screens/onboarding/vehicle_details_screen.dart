import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/toast_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../state/controllers.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cards.dart';
import '../../widgets/chrome.dart';
import '../../widgets/inputs.dart';
import '../../widgets/listing_fee_banner.dart';
import '../../widgets/pickup_location_picker_card.dart';
import '../dashboard/main_shell.dart';
import 'vehicle_photos_screen.dart';

/// AYO Add Vehicle — List Your Vehicle (Step 1 of 2: Details, Custom Class, Pincode & Pricing).
class VehicleDetailsScreen extends StatefulWidget {
  const VehicleDetailsScreen({super.key});

  static const route = '/onboarding/vehicle';

  @override
  State<VehicleDetailsScreen> createState() => _VehicleDetailsScreenState();
}

class _VehicleDetailsScreenState extends State<VehicleDetailsScreen> {
  late final TextEditingController _makeController;
  late final TextEditingController _modelController;
  late final TextEditingController _yearController;
  late final TextEditingController _rateController;
  late final TextEditingController _plateController;
  late final TextEditingController _addressController;
  late final TextEditingController _pincodeController;
  late final TextEditingController _weekendController;
  late final TextEditingController _mileageController;

  @override
  void initState() {
    super.initState();
    final ob = context.read<OnboardingController>();
    if (ob.submitResult != null) {
      ob.resetVehicleDraft();
    }
    _makeController = TextEditingController(text: ob.make);
    _modelController = TextEditingController(text: ob.model);
    _yearController = TextEditingController(text: ob.year);
    _rateController = TextEditingController(text: ob.dailyRate > 0 ? ob.dailyRate.toInt().toString() : '');
    _plateController = TextEditingController(text: ob.plate);
    _addressController = TextEditingController(text: ob.pickupAddress);
    _pincodeController = TextEditingController(text: ob.pincode);
    _weekendController = TextEditingController(text: ob.weekendRate > 0 ? ob.weekendRate.toInt().toString() : '');
    _mileageController = TextEditingController(text: ob.mileage);
  }

  void _syncLocationFields() {
    final c = context.read<OnboardingController>();
    _addressController.text = c.pickupAddress;
    _pincodeController.text = c.pincode;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _makeController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _rateController.dispose();
    _plateController.dispose();
    _addressController.dispose();
    _pincodeController.dispose();
    _weekendController.dispose();
    _mileageController.dispose();
    super.dispose();
  }

  void _showAddCustomClassDialog(BuildContext context) {
    final customClassController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Custom Vehicle Class'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter custom vehicle body type or class (e.g. Vintage, Van, Camper):',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            AppTextField(
              hint: 'e.g. Convertible / Vintage',
              controller: customClassController,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () {
              final name = customClassController.text.trim();
              if (name.isNotEmpty) {
                context.read<OnboardingController>().addCustomBodyType(name);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Add & Select', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showStateSearchModal(BuildContext context, OnboardingController ob) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _StateSearchModalContent(
        currentState: ob.plateState,
        onSelectState: (s) {
          setState(() {
            ob.plateState = s;
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ob = context.watch<OnboardingController>();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            StepHeader(
              step: 3,
              totalSteps: 3,
              title: 'AYO Host Onboarding',
              subtitle: 'Step 3 of 3 · Vehicle Specs & Rates',
              rightTag: 'Step 3 of 3',
              onClose: () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                } else {
                  Navigator.pushReplacementNamed(context, MainShell.route);
                }
              },
            ),
            const SizedBox(height: 20),
            Text('Vehicle Details', style: AppText.screenTitle),
            const SizedBox(height: 4),
            Text(
              'Specify your vehicle details, registration plate, location, and daily rate to list on Ayo.',
              style: AppText.body,
            ),
            const SizedBox(height: 16),

            // ─── Car vs Bike Selection Toggle ───
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F3F6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E4E8)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => context.read<OnboardingController>().setVehicleType('CAR'),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: ob.vehicleType == 'CAR' ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: ob.vehicleType == 'CAR'
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.directions_car_rounded,
                              size: 19,
                              color: ob.vehicleType == 'CAR' ? AppColors.primary : AppColors.textMuted,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Car / 4-Wheeler',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: ob.vehicleType == 'CAR' ? FontWeight.bold : FontWeight.w600,
                                color: ob.vehicleType == 'CAR' ? const Color(0xFF1E2022) : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => context.read<OnboardingController>().setVehicleType('BIKE'),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: ob.vehicleType == 'BIKE' ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: ob.vehicleType == 'BIKE'
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.two_wheeler_rounded,
                              size: 19,
                              color: ob.vehicleType == 'BIKE' ? AppColors.primary : AppColors.textMuted,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Bike / Scooter',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: ob.vehicleType == 'BIKE' ? FontWeight.bold : FontWeight.w600,
                                color: ob.vehicleType == 'BIKE' ? const Color(0xFF1E2022) : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            ListingFeeBanner(vehicleType: ob.vehicleType),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(ob.vehicleType == 'BIKE' ? 'BIKE TYPE / CATEGORY' : 'VEHICLE CLASS / BODY TYPE', style: AppText.fieldLabel),
                GestureDetector(
                  onTap: () => _showAddCustomClassDialog(context),
                  child: Text(
                    '+ Custom Class',
                    style: AppText.captionCaps.copyWith(
                      color: AppColors.primary,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in ob.bodyTypes)
                  SelectChip(
                    label: t,
                    icon: t.contains('Electric') ? Icons.bolt_rounded : (ob.vehicleType == 'BIKE' ? Icons.two_wheeler_rounded : null),
                    selected: ob.bodyType == t,
                    onTap: () =>
                        context.read<OnboardingController>().setBodyType(t),
                  ),
                SelectChip(
                  label: '+ Custom Class',
                  selected: false,
                  icon: Icons.add_rounded,
                  onTap: () => _showAddCustomClassDialog(context),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: ob.vehicleType == 'BIKE' ? 'Bike Brand / Make' : 'Make / Brand',
                    hint: ob.vehicleType == 'BIKE' ? 'e.g. Royal Enfield, Yamaha, Honda...' : 'e.g. Hyundai, Tata, Porsche...',
                    controller: _makeController,
                    onChanged: (v) => ob.make = v,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTextField(
                    label: ob.vehicleType == 'BIKE' ? 'Bike Model Name' : 'Model Name',
                    hint: ob.vehicleType == 'BIKE' ? 'e.g. Classic 350, MT-15, Activa...' : 'e.g. City, Baleno, Creta, Harrier...',
                    controller: _modelController,
                    onChanged: (v) => ob.model = v,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Manufacturing Year',
                    hint: 'e.g. 2024',
                    controller: _yearController,
                    keyboardType: TextInputType.number,
                    onChanged: (v) => ob.year = v,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppDropdownField(
                    label: 'Transmission',
                    value: ob.transmission.isEmpty ? (ob.vehicleType == 'BIKE' ? 'Manual' : 'Automatic') : ob.transmission,
                    hint: ob.vehicleType == 'BIKE' ? 'Manual' : 'Automatic',
                    items: ob.vehicleType == 'BIKE' ? const ['Manual', 'Automatic (CVT)'] : const ['Automatic', 'Manual'],
                    onChanged: (v) => ob.transmission = v ?? (ob.vehicleType == 'BIKE' ? 'Manual' : 'Automatic'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AppDropdownField(
                    label: 'Seats',
                    value: ob.seatingCapacity.toString(),
                    hint: ob.vehicleType == 'BIKE' ? '2' : '5',
                    items: ob.vehicleType == 'BIKE' ? const ['1', '2'] : const ['2', '4', '5', '6', '7', '8'],
                    onChanged: (v) => ob.seatingCapacity = int.tryParse(v ?? '') ?? (ob.vehicleType == 'BIKE' ? 2 : 5),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppDropdownField(
                    label: 'Fuel Type',
                    value: ob.fuelType,
                    hint: 'Petrol',
                    items: ob.vehicleType == 'BIKE'
                        ? const ['Petrol', 'Electric']
                        : const ['Petrol', 'Diesel', 'CNG', 'Electric', 'Hybrid'],
                    onChanged: (v) => ob.fuelType = v ?? 'Petrol',
                  ),
                ),
              ],
            ),
            if (ob.vehicleType == 'BIKE') ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1C28),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.two_wheeler_rounded, size: 16, color: AppColors.primary),
                        SizedBox(width: 8),
                        Text('Bike Inclusions & Safety', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: AppDropdownField(
                            label: 'Helmets Included',
                            value: '${ob.helmetCount} Helmet${ob.helmetCount == 1 ? '' : 's'}',
                            hint: '1 Helmet',
                            items: const ['0 Helmets', '1 Helmet', '2 Helmets'],
                            onChanged: (v) {
                              final count = v?.startsWith('2') == true ? 2 : (v?.startsWith('1') == true ? 1 : 0);
                              ob.helmetCount = count;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: Colors.transparent,
                            child: CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Mobile Mount', style: TextStyle(color: Colors.white, fontSize: 11.5)),
                              value: ob.hasMobileHolder,
                              activeColor: AppColors.primary,
                              onChanged: (v) => setState(() => ob.hasMobileHolder = v ?? false),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Material(
                            color: Colors.transparent,
                            child: CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('USB Charger', style: TextStyle(color: Colors.white, fontSize: 11.5)),
                              value: ob.hasUsbCharger,
                              activeColor: AppColors.primary,
                              onChanged: (v) => setState(() => ob.hasUsbCharger = v ?? false),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AppDropdownField(
                    label: 'Drivetrain',
                    value: ob.drivetrain,
                    hint: ob.vehicleType == 'BIKE' ? 'Chain Drive' : '2WD',
                    items: ob.vehicleType == 'BIKE'
                        ? const ['Chain Drive', 'Belt Drive', 'Shaft Drive', 'Hub Motor']
                        : const ['2WD', '4WD', 'AWD', 'FWD', 'RWD'],
                    onChanged: (v) => ob.drivetrain = v ?? (ob.vehicleType == 'BIKE' ? 'Chain Drive' : '2WD'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTextField(
                    label: 'Mileage',
                    hint: ob.vehicleType == 'BIKE' ? 'e.g. 40 kmpl' : 'e.g. 16 kmpl',
                    controller: _mileageController,
                    onChanged: (v) => ob.mileage = v,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: AppTextField(
                    label: 'License Registration Plate',
                    hint: 'e.g. KA 01 AB 1234',
                    controller: _plateController,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: (v) => ob.plate = v,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: InkWell(
                    onTap: () => _showStateSearchModal(context, ob),
                    child: IgnorePointer(
                      child: AppTextField(
                        label: 'Registration State',
                        hint: 'Select State (e.g. DL, MH, KA)',
                        controller: TextEditingController(
                          text: ob.plateState.isEmpty ? '' : ob.plateState,
                        ),
                        suffix: const Icon(Icons.arrow_drop_down_rounded, color: AppColors.textMuted, size: 24),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            // 4-Option Location Picker (Google Maps, GPS, PIN, Manual)
            PickupLocationPickerCard(onLocationChanged: _syncLocationFields),
            const SizedBox(height: 18),
            SectionHeader(
              title: 'Pricing & Earnings',
              trailing: 'Set your daily rental rate in ₹',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Daily Rate (Rupees)',
                    hint: 'e.g. 3500',
                    controller: _rateController,
                    keyboardType: TextInputType.number,
                    prefix: const Padding(
                      padding: EdgeInsets.only(left: 12, right: 4),
                      child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                    suffix: Text('/ day',
                        style: AppText.body
                            .copyWith(fontSize: 11, color: AppColors.textMuted)),
                    onChanged: (v) =>
                        ob.dailyRate = double.tryParse(v) ?? 0,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTextField(
                    label: 'Weekend Rate (optional)',
                    hint: 'Auto: +20%',
                    controller: _weekendController,
                    keyboardType: TextInputType.number,
                    prefix: const Padding(
                      padding: EdgeInsets.only(left: 12, right: 4),
                      child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                    onChanged: (v) => ob.weekendRate = double.tryParse(v) ?? 0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppCard(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Allow Hourly Rentals',
                            style: AppText.sectionTitle
                                .copyWith(fontSize: 13)),
                        const SizedBox(height: 2),
                        Text(
                          ob.hourlyRentals
                              ? (ob.effectiveHourlyRate > 0
                                  ? '₹${ob.effectiveHourlyRate.toInt()}/hr · 6 hr minimum'
                                  : (ob.dailyRate > 0
                                      ? '₹${(ob.dailyRate / 24).round()}/hr · 6 hr minimum'
                                      : 'Calculated from daily rate · 6 hr minimum'))
                              : 'Enable hourly bookings alongside daily rentals',
                          style: AppText.body.copyWith(
                            fontSize: 11,
                            color: ob.hourlyRentals ? AppColors.primary : AppColors.textMuted,
                            fontWeight: ob.hourlyRentals ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppToggle(
                    value: ob.hourlyRentals,
                    onChanged: (v) => context
                        .read<OnboardingController>()
                        .setHourlyRentals(v),
                  ),
                ],
              ),
            ),
            if (ob.hourlyRentals) ...[
              const SizedBox(height: 12),
              AppCard(
                color: AppColors.primarySoft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Hourly rental pricing',
                                style: AppText.captionCaps.copyWith(color: AppColors.primary)),
                            const SizedBox(height: 3),
                            Text(
                              ob.effectiveHourlyRate > 0
                                  ? '₹${ob.effectiveHourlyRate.toInt()} / hr'
                                  : (ob.dailyRate > 0
                                      ? '₹${(ob.dailyRate / 24).round()} / hr'
                                      : 'Set daily rate above'),
                              style: AppText.screenTitle.copyWith(
                                fontSize: ob.effectiveHourlyRate > 0 || ob.dailyRate > 0 ? 20 : 15,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.primaryBorder),
                          ),
                          child: Text(
                            '6 hr minimum trip',
                            style: AppText.captionCaps.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 9,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (ob.effectiveHourlyRate > 0 || ob.dailyRate > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Minimum trip earnings: ₹${((ob.effectiveHourlyRate > 0 ? ob.effectiveHourlyRate : (ob.dailyRate / 24).roundToDouble()) * 6).toInt()} (calculated in Indian Rupees ₹)',
                        style: AppText.body.copyWith(fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
            ] else if (ob.dailyRate > 0) ...[
              const SizedBox(height: 12),
              AppCard(
                color: AppColors.primarySoft,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('EST. MONTHLY HOST EARNINGS',
                            style: AppText.captionCaps
                                .copyWith(color: AppColors.primary)),
                        const SizedBox(height: 3),
                        Text(
                          '~₹${ob.estimatedMonthly.toInt()} /mo',
                          style: AppText.screenTitle.copyWith(fontSize: 18),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('75% occupancy',
                          style: AppText.captionCaps.copyWith(
                              color: AppColors.textSecondary, fontSize: 8.5)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Next: Vehicle Photos & Documents',
              icon: Icons.arrow_forward_rounded,
              loading: ob.saving,
              onPressed: () {
                ob.make = _makeController.text.trim();
                ob.model = _modelController.text.trim();
                ob.year = _yearController.text.trim();
                ob.plate = _plateController.text.trim().toUpperCase();
                ob.pickupAddress = _addressController.text.trim();
                ob.pincode = _pincodeController.text.trim();
                ob.dailyRate = double.tryParse(_rateController.text.trim()) ?? 0;
                ob.weekendRate = double.tryParse(_weekendController.text.trim()) ?? 0;
                ob.mileage = _mileageController.text.trim();

                if (ob.make.isEmpty || ob.model.isEmpty) {
                  ToastService.showWarning('Please enter Make and Model of your vehicle');
                  return;
                }
                final currentYear = DateTime.now().year;
                final parsedYear = int.tryParse(ob.year);
                if (parsedYear == null || parsedYear < 1990 || parsedYear > currentYear + 1) {
                  ToastService.showWarning('Please enter a valid 4-digit manufacturing year (1990 - ${currentYear + 1})');
                  return;
                }
                if (ob.plate.isEmpty) {
                  ToastService.showWarning('Please enter vehicle Registration Plate number (e.g. 05 KL 8821)');
                  return;
                }
                if (ob.plateState.isEmpty) {
                  ToastService.showWarning('Please select your vehicle Registration State');
                  return;
                }
                if (ob.pincode.length != 6) {
                  ToastService.showWarning('Please enter a valid 6-digit pincode');
                  return;
                }
                if (ob.pickupAddress.isEmpty) {
                  ToastService.showWarning('Please enter vehicle pickup address or fetch via Pincode');
                  return;
                }
                if (ob.dailyRate <= 0) {
                  ToastService.showWarning('Please enter a valid daily rental rate in ₹');
                  return;
                }
                Navigator.pushNamed(context, VehiclePhotosScreen.route);
              },
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                'By proceeding, you agree to AYO\'s Host Terms and Vehicle Safety Standards',
                style: AppText.body
                    .copyWith(fontSize: 9.5, color: AppColors.textMuted),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StateSearchModalContent extends StatefulWidget {
  const _StateSearchModalContent({
    required this.currentState,
    required this.onSelectState,
  });

  final String currentState;
  final ValueChanged<String> onSelectState;

  @override
  State<_StateSearchModalContent> createState() => _StateSearchModalContentState();
}

class _StateSearchModalContentState extends State<_StateSearchModalContent> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = OnboardingController.allIndianStates.where((s) {
      return s.toLowerCase().contains(_query.toLowerCase().trim());
    }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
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
                  const Icon(Icons.map_rounded, color: AppColors.primary, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'Select Registration State',
                    style: AppText.sectionTitle.copyWith(fontSize: 18),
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
                  color: AppColors.fieldMuted,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.fieldBorder),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _query = val),
                  decoration: InputDecoration(
                    hintText: 'Search State or Code (e.g. MH, DL, KA)...',
                    hintStyle: AppText.body.copyWith(fontSize: 13, color: AppColors.textMuted),
                    prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textMuted, size: 20),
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
              const SizedBox(height: 14),

              // States List
              Expanded(
                child: ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (ctx, idx) {
                    final state = filtered[idx];
                    final isSelected = state.toLowerCase() == widget.currentState.toLowerCase();
                    return Material(
                      color: Colors.transparent,
                      child: ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        leading: Icon(
                          Icons.verified_rounded,
                          color: isSelected ? AppColors.primary : AppColors.textMuted,
                          size: 20,
                        ),
                        title: Text(
                          state,
                          style: AppText.body.copyWith(
                            fontSize: 13.5,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                            color: isSelected ? AppColors.primary : AppColors.textPrimary,
                          ),
                        ),
                        trailing: isSelected
                            ? const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20)
                            : const Icon(Icons.chevron_right_rounded, color: AppColors.cardBorder, size: 18),
                        onTap: () {
                          Navigator.pop(context);
                          widget.onSelectState(state);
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
