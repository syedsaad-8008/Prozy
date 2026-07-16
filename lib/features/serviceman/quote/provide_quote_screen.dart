import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../models/job_model.dart';
import '../../../services/firestore_service.dart';
import '../../../services/storage_service.dart';

class ProvideQuoteScreen extends StatefulWidget {
  const ProvideQuoteScreen({super.key});

  @override
  State<ProvideQuoteScreen> createState() => _ProvideQuoteScreenState();
}

class _ProvideQuoteScreenState extends State<ProvideQuoteScreen> {
  final _laborController = TextEditingController();
  final _partsController = TextEditingController();
  final _notesController = TextEditingController();
  final _firestoreService = FirestoreService();
  final _storageService = StorageService();
  final _picker = ImagePicker();
  final _uid = FirebaseAuth.instance.currentUser?.uid;

  late String _jobId;
  bool _jobIdLoaded = false;
  bool _loading = false;
  String? _error;

  // Check-in photos
  File? _checkInPhoto;
  bool _checkedIn = false;

  // Proof of work
  final List<File> _proofPhotos = [];
  final List<File> _invoiceFiles = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_jobIdLoaded) {
      _jobId = ModalRoute.of(context)?.settings.arguments as String;
      _jobIdLoaded = true;
    }
  }

  double get _total {
    final labor = double.tryParse(_laborController.text) ?? 0;
    final parts = double.tryParse(_partsController.text) ?? 0;
    return labor + parts;
  }

  Future<void> _pickCheckInPhoto() async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
    );
    if (picked != null) {
      setState(() => _checkInPhoto = File(picked.path));
    }
  }

  Future<void> _submitCheckIn(JobModel job) async {
    if (_checkInPhoto == null) {
      _showSnack('Please take a check-in selfie with the appliance');
      return;
    }

    setState(() => _loading = true);

    try {
      final checkInUrl = await _storageService.uploadCheckInPhoto(
        jobId: job.jobId,
        file: _checkInPhoto!,
      );

      await _firestoreService.updateJobStatus(
        jobId: job.jobId,
        customerId: job.customerId,
        status: AppConstants.statusFeePaid,
        extraData: {
          'checkInPhotoUrl': checkInUrl,
          'checkedIn': true,
        },
      );

      if (!mounted) return;
      setState(() {
        _checkedIn = true;
        _loading = false;
      });
      _showSnack('Checked in successfully!');
    } catch (e) {
      setState(() => _loading = false);
      _showSnack('Check-in failed. Try again.');
    }
  }

  Future<void> _submitQuote(JobModel job) async {
    final labor = double.tryParse(_laborController.text);
    final parts = double.tryParse(_partsController.text);

    if (labor == null || labor <= 0) {
      setState(() => _error = 'Enter a valid labor charge');
      return;
    }
    if (parts == null || parts < 0) {
      setState(() => _error = 'Enter valid parts cost (0 if no parts)');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await _firestoreService.updateJobStatus(
        jobId: job.jobId,
        customerId: job.customerId,
        status: AppConstants.statusQuoteProvided,
        extraData: {
          'quote': {
            'labor': labor,
            'parts': parts,
            'total': labor + parts,
            'notes': _notesController.text.trim(),
          },
        },
      );

      if (!mounted) return;
      _showSnack('Quote submitted! Waiting for customer approval.');
      Navigator.pop(context);
    } catch (e) {
      setState(() {
        _error = 'Failed to submit quote. Try again.';
        _loading = false;
      });
    }
  }

  Future<void> _submitProofOfWork(JobModel job) async {
    if (_proofPhotos.isEmpty) {
      _showSnack('Please upload at least one proof of work photo');
      return;
    }

    setState(() => _loading = true);

    try {
      // Upload proof photos
      final proofUrls = await _storageService.uploadJobMedia(
        jobId: '${job.jobId}_proof',
        files: _proofPhotos,
      );

      // Upload invoices if any
      List<String> invoiceUrls = [];
      if (_invoiceFiles.isNotEmpty) {
        invoiceUrls = await _storageService.uploadPartsInvoices(
          jobId: job.jobId,
          files: _invoiceFiles,
        );
      }

      await _firestoreService.updateJobStatus(
        jobId: job.jobId,
        customerId: job.customerId,
        status: AppConstants.statusCompleted,
        extraData: {
          'proofUrl': proofUrls.first,
          'partsInvoiceUrls': invoiceUrls,
        },
      );

      if (!mounted) return;
      _showSnack('Job marked as complete!');
      Navigator.pop(context);
    } catch (e) {
      setState(() => _loading = false);
      _showSnack('Failed to submit. Try again.');
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.poppins(fontSize: 13)),
        backgroundColor: AppColors.black,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  void dispose() {
    _laborController.dispose();
    _partsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Job Actions'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: !_jobIdLoaded
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.teal))
          : StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('jobs')
                  .doc(_jobId)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData || !snapshot.data!.exists) {
                  return const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.teal, strokeWidth: 2),
                  );
                }

                final job = JobModel.fromFirestore(snapshot.data!);

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Job info
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.tealLight,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.work_rounded,
                                  color: AppColors.teal, size: 22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    job.title,
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.black,
                                    ),
                                  ),
                                  Text(
                                    job.address,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: AppColors.grey500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Phase 1: Check-in
                      if (job.status == AppConstants.statusFeePaid &&
                          !job.checkedIn) ...[
                        _SectionHeader(
                          icon: Icons.login_rounded,
                          title: 'Step 1: Check In',
                          subtitle:
                              'Take a selfie with the appliance/area you\'re servicing',
                          color: AppColors.teal,
                        ),
                        const SizedBox(height: 16),
                        GestureDetector(
                          onTap: _pickCheckInPhoto,
                          child: Container(
                            width: double.infinity,
                            height: 160,
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _checkInPhoto != null
                                    ? AppColors.teal
                                    : AppColors.grey100,
                                width: 1.5,
                              ),
                            ),
                            child: _checkInPhoto != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(13),
                                    child: Image.file(
                                      _checkInPhoto!,
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.camera_alt_rounded,
                                          color: AppColors.grey300, size: 40),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Tap to take check-in photo',
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          color: AppColors.grey500,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed:
                                _loading ? null : () => _submitCheckIn(job),
                            child: _loading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: AppColors.white,
                                    ),
                                  )
                                : Text(
                                    'Check In',
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ],

                      // Phase 2: Provide Quote
                      if (job.status == AppConstants.statusFeePaid &&
                          job.checkedIn) ...[
                        _SectionHeader(
                          icon: Icons.request_quote_rounded,
                          title: 'Step 2: Provide Quote',
                          subtitle:
                              'Enter labor and parts cost after inspection',
                          color: AppColors.warning,
                        ),
                        const SizedBox(height: 16),

                        _FieldLabel('Labor Charges (₹)'),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _laborController,
                          keyboardType: TextInputType.number,
                          style: GoogleFonts.poppins(fontSize: 14),
                          decoration: const InputDecoration(
                            hintText: '0',
                            prefixIcon:
                                Icon(Icons.currency_rupee_rounded, size: 18),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 16),

                        _FieldLabel('Parts & Materials (₹)'),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _partsController,
                          keyboardType: TextInputType.number,
                          style: GoogleFonts.poppins(fontSize: 14),
                          decoration: const InputDecoration(
                            hintText: '0',
                            prefixIcon:
                                Icon(Icons.currency_rupee_rounded, size: 18),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 16),

                        _FieldLabel('Notes (optional)'),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _notesController,
                          maxLines: 3,
                          textCapitalization: TextCapitalization.sentences,
                          style: GoogleFonts.poppins(fontSize: 14),
                          decoration: const InputDecoration(
                            hintText:
                                'Any additional details for the customer...',
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Total preview
                        if (_total > 0)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.tealLight,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total Quote',
                                  style: GoogleFonts.poppins(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.black,
                                  ),
                                ),
                                Text(
                                  '₹${_total.toStringAsFixed(0)}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.teal,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.error.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline_rounded,
                                    color: AppColors.error, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: AppColors.error,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed:
                                _loading ? null : () => _submitQuote(job),
                            child: _loading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: AppColors.white,
                                    ),
                                  )
                                : Text(
                                    'Submit Quote to Customer',
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ],

                      // Phase 3: Complete Job
                      if (job.status == AppConstants.statusWorkInProgress) ...[
                        _SectionHeader(
                          icon: Icons.task_alt_rounded,
                          title: 'Complete the Job',
                          subtitle: 'Upload proof of work and parts invoices',
                          color: AppColors.success,
                        ),
                        const SizedBox(height: 16),
                        _FieldLabel(
                            'Proof of Work Photos (${_proofPhotos.length})'),
                        const SizedBox(height: 8),
                        if (_proofPhotos.isEmpty)
                          GestureDetector(
                            onTap: () async {
                              final picked = await _picker.pickImage(
                                source: ImageSource.camera,
                                imageQuality: 80,
                              );
                              if (picked != null) {
                                setState(
                                    () => _proofPhotos.add(File(picked.path)));
                              }
                            },
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.grey100),
                              ),
                              child: Column(
                                children: [
                                  const Icon(Icons.add_photo_alternate_rounded,
                                      color: AppColors.grey300, size: 36),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Take proof of work photo',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      color: AppColors.grey500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          SizedBox(
                            height: 90,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _proofPhotos.length + 1,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                if (index == _proofPhotos.length) {
                                  return GestureDetector(
                                    onTap: () async {
                                      final picked = await _picker.pickImage(
                                        source: ImageSource.camera,
                                        imageQuality: 80,
                                      );
                                      if (picked != null) {
                                        setState(() => _proofPhotos
                                            .add(File(picked.path)));
                                      }
                                    },
                                    child: Container(
                                      width: 90,
                                      decoration: BoxDecoration(
                                        color: AppColors.background,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                            color: AppColors.grey100),
                                      ),
                                      child: const Icon(Icons.add_rounded,
                                          color: AppColors.grey300),
                                    ),
                                  );
                                }
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.file(
                                    _proofPhotos[index],
                                    width: 90,
                                    height: 90,
                                    fit: BoxFit.cover,
                                  ),
                                );
                              },
                            ),
                          ),
                        const SizedBox(height: 16),
                        _FieldLabel('Parts Invoices (optional)'),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () async {
                            final picked = await _picker.pickImage(
                              source: ImageSource.gallery,
                              imageQuality: 80,
                            );
                            if (picked != null) {
                              setState(
                                  () => _invoiceFiles.add(File(picked.path)));
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _invoiceFiles.isNotEmpty
                                  ? AppColors.tealLight
                                  : AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _invoiceFiles.isNotEmpty
                                    ? AppColors.teal
                                    : AppColors.grey100,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _invoiceFiles.isNotEmpty
                                      ? Icons.check_circle_rounded
                                      : Icons.receipt_long_rounded,
                                  color: _invoiceFiles.isNotEmpty
                                      ? AppColors.teal
                                      : AppColors.grey300,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  _invoiceFiles.isNotEmpty
                                      ? '${_invoiceFiles.length} invoice(s) added'
                                      : 'Upload parts invoices',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    color: _invoiceFiles.isNotEmpty
                                        ? AppColors.teal
                                        : AppColors.grey500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed:
                                _loading ? null : () => _submitProofOfWork(job),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                            ),
                            child: _loading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: AppColors.white,
                                    ),
                                  )
                                : Text(
                                    'Submit & Complete Job',
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ],

                      // Already quoted
                      if (job.status == AppConstants.statusQuoteProvided) ...[
                        _WaitingBox(
                          icon: Icons.hourglass_top_rounded,
                          color: AppColors.warning,
                          message:
                              'Quote sent! Waiting for customer to accept.',
                        ),
                      ],

                      const SizedBox(height: 32),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

// ── Shared ────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.grey500,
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

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.grey700,
      ),
    );
  }
}

class _WaitingBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String message;

  const _WaitingBox({
    required this.icon,
    required this.color,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 48),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: AppColors.grey700,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
