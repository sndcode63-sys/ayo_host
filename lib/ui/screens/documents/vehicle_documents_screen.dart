import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../../core/services/razorpay_service.dart';
import '../../../core/services/toast_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/fee_debug.dart';
import '../../../data/models/models.dart';
import '../../../data/services/host_service.dart';
import '../../../state/controllers.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cards.dart';
import '../../widgets/chrome.dart';
import '../../widgets/app_image_view.dart';
import '../dashboard/main_shell.dart';

/// AYO Vehicle Documents — RC, DL, Insurance, Smog (Step 2 of 2 Verification).
class VehicleDocumentsScreen extends StatefulWidget {
  const VehicleDocumentsScreen({super.key, this.vehicleId});

  final String? vehicleId;

  static const route = '/onboarding/documents';

  @override
  State<VehicleDocumentsScreen> createState() => _VehicleDocumentsScreenState();
}

class _VehicleDocumentsScreenState extends State<VehicleDocumentsScreen> {
  bool _uploadingDoc = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OnboardingController>().loadDocuments(widget.vehicleId);
    });
  }

  IconData _iconFor(String type) => switch (type) {
        'RC' || 'rc' => Icons.badge_outlined,
        'DL' || 'dl' || 'host_dl' => Icons.credit_card_rounded,
        'INSURANCE' || 'insurance' => Icons.shield_outlined,
        'POLLUTION' || 'pollution' || 'smog' => Icons.cloud_outlined,
        _ => Icons.description_outlined,
      };

  Future<void> _pickAndUploadDoc(String docType, {ImageSource source = ImageSource.gallery}) async {
    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(
      source: source,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    final ob = context.read<OnboardingController>();
    final vId = widget.vehicleId ?? ob.createdVehicleId;

    setState(() => _uploadingDoc = true);
    try {
      final String url;
      if (vId.isNotEmpty) {
        url = await HostService.uploadVehicleDocumentGcs(
          vehicleId: vId,
          file: File(picked.path),
          docType: docType,
        );
      } else {
        url = await HostService.uploadImageToGcs(File(picked.path));
      }
      AppImageCache.register(url, picked.path);
      await ob.confirmDocument(
        vehicleId: vId,
        type: docType,
        url: url,
        fileName: picked.name,
      );
      ToastService.showSuccess('$docType document uploaded to Ayo storage!');
    } catch (e) {
      ToastService.showError('Document upload failed: $e');
    } finally {
      if (mounted) setState(() => _uploadingDoc = false);
    }
  }

  Future<void> _pickAndUploadPdfDoc(String docType) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
      );
      if (result == null || result.files.single.path == null || !mounted) return;

      final file = File(result.files.single.path!);
      final fileName = result.files.single.name;
      final ob = context.read<OnboardingController>();
      final vId = widget.vehicleId ?? ob.createdVehicleId;

      setState(() => _uploadingDoc = true);
      final String url;
      if (vId.isNotEmpty) {
        url = await HostService.uploadVehicleDocumentGcs(
          vehicleId: vId,
          file: file,
          docType: docType,
        );
      } else {
        url = await HostService.uploadImageToGcs(file);
      }
      await ob.confirmDocument(
        vehicleId: vId,
        type: docType,
        url: url,
        fileName: fileName,
      );
      ToastService.showSuccess('$docType file ($fileName) uploaded to Ayo storage!');
    } catch (e) {
      ToastService.showError('File selection failed: $e');
    } finally {
      if (mounted) setState(() => _uploadingDoc = false);
    }
  }

  void _confirmDeleteDoc(BuildContext context, String vehicleId, String docType) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $docType Document?'),
        content: Text(
          'Are you sure you want to remove this $docType document from Ayo cloud storage?',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await context
                  .read<OnboardingController>()
                  .deleteDocument(vehicleId: vehicleId, type: docType);
              if (ok) {
                ToastService.showSuccess('$docType document deleted from storage');
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showUploadOptions(BuildContext context, String docType) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Upload $docType Document', style: AppText.sectionTitle),
              const SizedBox(height: 16),
              Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(Icons.camera_alt_rounded, color: AppColors.primary),
                  ),
                  title: const Text('Take Photo with Camera'),
                  subtitle: Text('Capture $docType photo using phone camera'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndUploadDoc(docType, source: ImageSource.camera);
                  },
                ),
              ),
              const Divider(),
              Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(Icons.photo_library_rounded, color: AppColors.primary),
                  ),
                  title: const Text('Choose Photo from Gallery'),
                  subtitle: Text('Pick $docType image from phone gallery'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndUploadDoc(docType, source: ImageSource.gallery);
                  },
                ),
              ),
              const Divider(),
              Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(Icons.picture_as_pdf_rounded, color: AppColors.primary),
                  ),
                  title: const Text('Upload PDF File'),
                  subtitle: Text('Select $docType PDF or file from device'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndUploadPdfDoc(docType);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }



  @override
  void dispose() {
    RazorpayService.instance.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ob = context.read<OnboardingController>();
    final authCtrl = context.read<AuthController>();
    final dashCtrl = context.read<DashboardController>();
    final vId = widget.vehicleId ?? ob.createdVehicleId;

    if (vId.isEmpty) {
      ToastService.showError('Vehicle ID missing. Please create vehicle first.');
      return;
    }

    final checklist = ob.documentChecklist;
    if (checklist != null && checklist.hasMissingRequiredDocuments) {
      ToastService.showError(
        'Please upload all required documents: ${checklist.missingDocuments.join(", ")} before submitting.',
      );
      return;
    }

    final fee = checklist?.listingFee;
    FeeDebug.log('DOCS', 'submit pressed | vehicle=$vId | app vehicleType=${ob.vehicleType} | checklist fee=${fee == null ? "none" : FeeDebug.paise(fee.amountPaise)} bypass=${fee?.bypassEnabled}');
    if (fee != null && !fee.bypassEnabled && fee.amountPaise > 0) {
      try {
        final feeOrder = await HostService.payListingFee(vId);
        if (feeOrder.bypassed) {
          final ok = await ob.submitVehicleForReview(vId);
          if (ok && mounted) {
            ToastService.showSuccess('Listing fee waived! Vehicle submitted for review.');
            await dashCtrl.load(force: true);
            if (mounted) {
              Navigator.pushNamedAndRemoveUntil(context, MainShell.route, (r) => false);
            }
          }
          return;
        }

        // Resolve key ID dynamically from backend
        final resolvedKeyId = feeOrder.keyId.isNotEmpty
            ? feeOrder.keyId
            : (dashCtrl.paymentsConfig?.keyId.isNotEmpty == true
                ? dashCtrl.paymentsConfig!.keyId
                : '');

        if (resolvedKeyId.isEmpty) {
          ToastService.showError('Payment gateway key is not configured on the server.');
          return;
        }

        // Admin-controlled fee for THIS vehicle type (fresh fetch) - cross-checks the order amount.
        ListingFeeQuote quote;
        try {
          quote = await HostService.quoteListingFee(vId, fallbackType: ob.vehicleType);
        } catch (e) {
          FeeDebug.log('DOCS', 'could not load admin fee: $e');
          quote = ListingFeeQuote(paise: 0, type: ob.vehicleType.trim().toUpperCase(), source: 'unavailable');
        }
        final amountPaise = HostService.reconcileFeePaise(
          feeOrder.rawAmount,
          expectedPaise: quote.paise,
          source: 'pay-listing-fee order',
        );
        if (FeeDebug.blockOnMismatch && quote.paise > 0 && amountPaise != quote.paise) {
          FeeDebug.highlight('BLOCKED',
              'Razorpay NOT opened: backend order ${FeeDebug.paise(amountPaise)} but ${quote.label} listing fee is ${FeeDebug.paise(quote.paise)}. Backend must price by vehicle_type.');
          ToastService.showError(
              'Backend ne ${quote.label} ka galat fee (${FeeDebug.inr(amountPaise)}) order kiya, sahi fee ${FeeDebug.inr(quote.paise)} hai. Payment roka gaya - backend fix chahiye.');
          return;
        }

        // Open Razorpay Checkout Sheet
        RazorpayService.instance.initialize(
          onSuccess: (PaymentSuccessResponse res) async {
            ToastService.showInfo('Verifying Razorpay payment...');
            final ok = await ob.verifyListingFee(
              vehicleId: vId,
              orderId: res.orderId ?? feeOrder.orderId,
              paymentId: res.paymentId ?? '',
              signature: res.signature ?? '',
            );
            if (ok && mounted) {
              ToastService.showSuccess('Listing fee verified! Vehicle submitted for admin review.');
              await dashCtrl.load(force: true);
              if (mounted) {
                Navigator.pushNamedAndRemoveUntil(context, MainShell.route, (r) => false);
              }
            }
          },
          onFailure: (PaymentFailureResponse res) {
            ToastService.showError('Razorpay payment cancelled: ${res.message}');
          },
        );

        RazorpayService.instance.openCheckout(
          keyId: resolvedKeyId,
          amountPaise: amountPaise,
          orderId: feeOrder.orderId,
          name: 'AYO Host Platform',
          description: '${quote.label} Listing Fee (${FeeDebug.inr(amountPaise)})',
          contact: authCtrl.userPhone,
          email: authCtrl.userEmail,
        );
        return;
      } catch (e) {
        ToastService.showError('Payment initiation failed: $e');
        return;
      }
    }

    final ok = await ob.submitVehicleForReview(vId);
    if (!mounted || !ok) return;

    Navigator.pushNamedAndRemoveUntil(
      context,
      MainShell.route,
      (r) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ob = context.watch<OnboardingController>();
    final checklist = ob.documentChecklist;
    final docs = checklist?.documents ?? [];
    final vId = widget.vehicleId ?? ob.createdVehicleId;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            const StepHeader(
              step: 2,
              totalSteps: 2,
              title: 'Vehicle Documents',
              subtitle: 'Step 2 of 2 · Document Verification',
            ),
            const SizedBox(height: 20),
            Text('Vehicle Document Status', style: AppText.screenTitle),
            const SizedBox(height: 4),
            Text(
              'Upload valid documents for your vehicle to submit for admin review and activation.',
              style: AppText.body,
            ),
            const SizedBox(height: 16),
            if (ob.documentsLoading || _uploadingDoc)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: AppColors.primary),
                      SizedBox(height: 10),
                      Text('Uploading document to server...', style: TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
              )
            else if (docs.isEmpty) ...[
              for (final type in ['RC', 'INSURANCE', 'POLLUTION'])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(_iconFor(type), color: AppColors.primary, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '$type Certificate',
                                style: AppText.sectionTitle.copyWith(fontSize: 13),
                              ),
                            ),
                            const StatusPill(label: 'REQUIRED', kind: StatusKind.danger),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: () => _showUploadOptions(context, type),
                          icon: const Icon(Icons.upload_file_rounded, size: 14),
                          label: Text('Upload $type Document'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ] else
              for (final doc in docs) ...[
                _DocumentCard(
                  doc: doc,
                  icon: _iconFor(doc.type),
                  onUpload: () => _showUploadOptions(context, doc.type),
                  onDelete: () => _confirmDeleteDoc(context, vId, doc.type),
                ),
                const SizedBox(height: 12),
              ],
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline_rounded,
                    size: 13, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'End-to-end encrypted. Used exclusively for compliance verification.',
                    style: AppText.body
                        .copyWith(fontSize: 10, color: AppColors.textMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (checklist != null && checklist.missingDocuments.isNotEmpty) ...[
              AppCard(
                color: AppColors.warningSoft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppColors.warning, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Missing Required Documents: ${checklist.missingDocuments.join(", ")}. Please upload them to submit for review.',
                        style: AppText.body.copyWith(fontSize: 11, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (checklist?.listingFee != null) ...[
              AppCard(
                color: AppColors.primarySoft.withValues(alpha: 0.3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('LISTING FEE & ACTIVATION', style: AppText.captionCaps.copyWith(color: AppColors.primary)),
                        const SizedBox(height: 2),
                        Text(
                          checklist!.listingFee!.displayAmount,
                          style: AppText.screenTitle.copyWith(fontSize: 18, color: AppColors.primary),
                        ),
                      ],
                    ),
                    StatusPill(
                      label: checklist.listingFee!.bypassEnabled ? 'WAIVED' : 'REQUIRED',
                      kind: checklist.listingFee!.bypassEnabled ? StatusKind.success : StatusKind.neutral,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            PrimaryButton(
              label: checklist?.listingFee != null && !checklist!.listingFee!.bypassEnabled
                  ? 'Pay Listing Fee & Submit'
                  : 'Submit Documents for Review',
              icon: Icons.arrow_forward_rounded,
              loading: ob.saving,
              onPressed: _submit,
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pushNamedAndRemoveUntil(
                  context,
                  MainShell.route,
                  (r) => false,
                ),
                child: Text(
                  'Go to Host Dashboard',
                  style: AppText.body.copyWith(
                    fontSize: 11,
                    decoration: TextDecoration.underline,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.doc,
    required this.icon,
    required this.onUpload,
    this.onDelete,
  });

  final VehicleDocument doc;
  final IconData icon;
  final VoidCallback onUpload;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final done = doc.isDone;

    return AppCard(
      color: done ? AppColors.successSoft.withValues(alpha: 0.5) : AppColors.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Icon(icon, size: 17, color: AppColors.textSecondary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(doc.title,
                        style: AppText.sectionTitle.copyWith(fontSize: 12.5)),
                    Text(doc.subtitle,
                        style: AppText.body.copyWith(
                            fontSize: 9.5, color: AppColors.textMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              StatusPill.auto(doc.status),
            ],
          ),
          if (done) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    size: 14, color: AppColors.success),
                const SizedBox(width: 5),
                Expanded(
                  child: Text('Uploaded / Verified on Ayo Backend',
                      style: AppText.body.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success)),
                ),
                if (onDelete != null)
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded,
                        size: 18, color: Color(0xFFDC2626)),
                    tooltip: 'Delete document',
                    onPressed: onDelete,
                  ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: onUpload,
              icon: const Icon(Icons.upload_file_rounded, size: 14),
              label: Text('Upload ${doc.type} Document',
                  style: const TextStyle(fontSize: 11)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
