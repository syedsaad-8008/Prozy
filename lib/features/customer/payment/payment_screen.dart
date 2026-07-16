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
import 'payment_screen_with_tracking.dart'; // ✅ NEW - Add this import

class JobTrackingScreen extends StatefulWidget {
  const JobTrackingScreen({super.key});

  @override
  State<JobTrackingScreen> createState() => _JobTrackingScreenState();
}

class _JobTrackingScreenState extends State<JobTrackingScreen> {
  final _firestoreService = FirestoreService();
  final _storageService = StorageService();
  final _picker = ImagePicker();
  final _uid = FirebaseAuth.instance.currentUser?.uid;
  late String _jobId;
  bool _jobIdLoaded = false;
  bool _uploadingReceipt = false;
  bool _submittingRating = false;
  double _rating = 0;
  double _tipAmount = 0;
  File? _receiptFile;
  File? _tipReceiptFile;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_jobIdLoaded) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is String) {
        _jobId = args;
      } else if (args is Map<String, dynamic>) {
        _jobId = args['jobId'] as String;
      } else {
        _jobId = '';
      }
      _jobIdLoaded = true;
    }
  }

  Future<void> _pickReceipt() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked != null) setState(() => _receiptFile = File(picked.path));
  }

  Future<void> _submitReceipt(JobModel job) async {
    if (_receiptFile == null) {
      _showSnack('Please upload your payment receipt first');
      return;
    }
    setState(() => _uploadingReceipt = true);
    try {
      final receiptUrl = await _storageService.uploadReceipt(
        jobId: job.jobId,
        file: _receiptFile!,
      );
      await _firestoreService.updateJobStatus(
        jobId: job.jobId,
        customerId: job.customerId,
        status: AppConstants.statusFeePaid,
        extraData: {
          'receiptUrl': receiptUrl,
          'receiptApproved': false,
        },
      );
      if (!mounted) return;
      setState(() => _uploadingReceipt = false);
      _showSnack('Receipt submitted! Waiting for admin verification.');
    } catch (e) {
      setState(() => _uploadingReceipt = false);
      _showSnack('Upload failed. Check your connection.');
    }
  }

  Future<void> _acceptQuote(JobModel job) async {
    try {
      await _firestoreService.updateJobStatus(
        jobId: job.jobId,
        customerId: job.customerId,
        status: AppConstants.statusWorkInProgress,
      );
      _showSnack('Quote accepted! Work has begun.');
    } catch (e) {
      _showSnack('Failed. Try again.');
    }
  }

  Future<void> _rejectQuote(JobModel job) async {
    try {
      await _firestoreService.updateJobStatus(
        jobId: job.jobId,
        customerId: job.customerId,
        status: AppConstants.statusCancelled,
      );
      _showSnack('Quote rejected. Job cancelled.');
      Navigator.pop(context);
    } catch (e) {
      _showSnack('Failed. Try again.');
    }
  }

  Future<void> _submitTipAndRating(JobModel job) async {
    if (_rating == 0) {
      _showSnack('Please give a rating first');
      return;
    }
    setState(() => _submittingRating = true);
    try {
      String? tipReceiptUrl;
      if (_tipReceiptFile != null && _tipAmount > 0) {
        tipReceiptUrl = await _storageService.uploadReceipt(
          jobId: '${job.jobId}_tip',
          file: _tipReceiptFile!,
        );
      }

      // ✅ NEW: Update professional's rating dynamically
      if (job.assignedTo != null) {
        await _updateProfessionalRating(job.assignedTo!, _rating);
      }

      await _firestoreService.updateJobStatus(
        jobId: job.jobId,
        customerId: job.customerId,
        status: AppConstants.statusCompleted,
        extraData: {
          'rating': _rating,
          'tip': _tipAmount > 0 ? _tipAmount : null,
          'tipReceiptUrl': tipReceiptUrl,
          'completedAt': FieldValue.serverTimestamp(),
        },
      );
      if (!mounted) return;
      setState(() => _submittingRating = false);
      _showSnack('Thank you for your feedback! 🎉');
      Navigator.pop(context);
    } catch (e) {
      setState(() => _submittingRating = false);
      _showSnack('Failed to submit. Try again.');
    }
  }

  // ✅ NEW: Update professional's rating dynamically
  Future<void> _updateProfessionalRating(
      String professionalId, double newRating) async {
    try {
      final professionalRef =
          FirebaseFirestore.instance.collection('users').doc(professionalId);

      final doc = await professionalRef.get();
      if (!doc.exists) return;

      final data = doc.data()!;
      final currentRating = (data['rating'] as num?)?.toDouble() ?? 0.0;
      final currentReviewCount = data['reviewCount'] as int? ?? 0;

      // Calculate new average rating
      final totalRating = (currentRating * currentReviewCount) + newRating;
      final newReviewCount = currentReviewCount + 1;
      final updatedRating = totalRating / newReviewCount;

      // Update Firestore
      await professionalRef.update({
        'rating': updatedRating,
        'reviewCount': newReviewCount,
      });
    } catch (e) {
      print('Failed to update professional rating: $e');
    }
  }

  void _showComplaintDialog(JobModel job) {
    final issueCtrl = TextEditingController();
    bool submitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.report_rounded,
                      color: AppColors.error, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    'File a Complaint',
                    style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Describe your issue. Our admin will review and respond.',
                style:
                    GoogleFonts.poppins(fontSize: 12, color: AppColors.grey500),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: issueCtrl,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: GoogleFonts.poppins(fontSize: 14),
                decoration: const InputDecoration(
                  hintText: 'Describe your issue in detail...',
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: submitting
                      ? null
                      : () async {
                          final issue = issueCtrl.text.trim();
                          if (issue.isEmpty) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text('Please describe your issue',
                                    style: GoogleFonts.poppins(fontSize: 13)),
                                backgroundColor: AppColors.black,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                            return;
                          }
                          setSheet(() => submitting = true);
                          try {
                            final batch = FirebaseFirestore.instance.batch();

                            final complaintRef = FirebaseFirestore.instance
                                .collection('complaints')
                                .doc();
                            batch.set(complaintRef, {
                              'jobId': job.jobId,
                              'customerId': job.customerId,
                              'professionalId': job.assignedTo,
                              'issue': issue,
                              'status': 'open',
                              'adminReply': null,
                              'createdAt': FieldValue.serverTimestamp(),
                            });

                            final jobRef = FirebaseFirestore.instance
                                .collection('jobs')
                                .doc(job.jobId);
                            batch.update(jobRef, {
                              'hasComplaint': true,
                              'complaintId': complaintRef.id,
                            });

                            final customerRef = FirebaseFirestore.instance
                                .collection('users')
                                .doc(job.customerId)
                                .collection('requestedJobs')
                                .doc(job.jobId);
                            batch.update(customerRef, {
                              'hasComplaint': true,
                              'complaintId': complaintRef.id,
                            });

                            await batch.commit();

                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            if (!mounted) return;
                            _showSnack(
                                'Complaint filed. Admin will review shortly.');
                          } catch (e) {
                            setSheet(() => submitting = false);
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text('Failed: ${e.toString()}',
                                    style: GoogleFonts.poppins(fontSize: 13)),
                                backgroundColor: AppColors.error,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.white))
                      : Text('Submit Complaint',
                          style: GoogleFonts.poppins(
                              fontSize: 14, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Job'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: !_jobIdLoaded || _jobId.isEmpty
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.teal))
          : StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('jobs')
                  .doc(_jobId)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.teal, strokeWidth: 2),
                  );
                }
                if (!snapshot.hasData || !snapshot.data!.exists) {
                  return Center(
                    child: Text('Job not found',
                        style: GoogleFonts.poppins(color: AppColors.grey500)),
                  );
                }

                final job = JobModel.fromFirestore(snapshot.data!);

                final canComplain =
                    (job.status == AppConstants.statusWorkInProgress ||
                            job.status == AppConstants.statusQuoteProvided ||
                            job.status == AppConstants.statusCompleted) &&
                        job.hasComplaint != true;

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _JobSummaryCard(job: job),
                      const SizedBox(height: 20),
                      _StatusTimeline(status: job.status),
                      const SizedBox(height: 24),

                      // Payment pending
                      if (job.status ==
                          AppConstants.statusAcceptedPendingPayment)
                        _PaymentSection(
                          job: job,
                          receiptFile: _receiptFile,
                          uploading: _uploadingReceipt,
                          onPickReceipt: _pickReceipt,
                          onSubmitReceipt: () => _submitReceipt(job),
                        ),

                      // ✅ Fee paid - UPDATED WITH TRACKING BUTTON
                      if (job.status == AppConstants.statusFeePaid)
                        Column(
                          children: [
                            _WaitingSection(
                              message: job.receiptApproved == true
                                  ? 'Payment verified! Professional is on their way.'
                                  : 'Receipt submitted! Admin is verifying your payment.',
                              icon: job.receiptApproved == true
                                  ? Icons.check_circle_rounded
                                  : Icons.hourglass_top_rounded,
                              color: job.receiptApproved == true
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                            // ✅ NEW: Track Professional Location Button
                            if (job.receiptApproved == true) ...[
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            PaymentScreenWithTracking(
                                          jobId: job.jobId,
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.map_rounded, size: 20),
                                  label: Text(
                                    'Track Professional Location',
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),

                      // Quote provided
                      if (job.status == AppConstants.statusQuoteProvided)
                        _QuoteApprovalSection(
                          job: job,
                          onAccept: () => _acceptQuote(job),
                          onReject: () => _rejectQuote(job),
                        ),

                      // Work in progress
                      if (job.status == AppConstants.statusWorkInProgress)
                        _WaitingSection(
                          message:
                              'Professional is working on your job. Hang tight!',
                          icon: Icons.construction_rounded,
                          color: AppColors.teal,
                        ),

                      // Completed — needs rating
                      if (job.status == AppConstants.statusCompleted &&
                          job.rating == null)
                        _RatingSection(
                          job: job,
                          rating: _rating,
                          tipAmount: _tipAmount,
                          tipReceiptFile: _tipReceiptFile,
                          submitting: _submittingRating,
                          onRatingChanged: (r) => setState(() => _rating = r),
                          onTipChanged: (t) => setState(() => _tipAmount = t),
                          onPickTipReceipt: () async {
                            final picked = await _picker.pickImage(
                                source: ImageSource.gallery, imageQuality: 80);
                            if (picked != null) {
                              setState(
                                  () => _tipReceiptFile = File(picked.path));
                            }
                          },
                          onSubmit: () => _submitTipAndRating(job),
                        ),

                      // Completed — rated
                      if (job.status == AppConstants.statusCompleted &&
                          job.rating != null)
                        _CompletedSection(job: job),

                      // Cancelled
                      if (job.status == AppConstants.statusCancelled)
                        _WaitingSection(
                          message: 'This job has been cancelled.',
                          icon: Icons.cancel_rounded,
                          color: AppColors.error,
                        ),

                      // Complaint status
                      if (job.hasComplaint == true &&
                          job.complaintId != null) ...[
                        const SizedBox(height: 20),
                        _ComplaintStatusSection(complaintId: job.complaintId!),
                      ],

                      // File a complaint button
                      if (canComplain) ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () => _showComplaintDialog(job),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                  color: AppColors.error, width: 1.5),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.report_outlined,
                                color: AppColors.error, size: 18),
                            label: Text(
                              'File a Complaint',
                              style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.error),
                            ),
                          ),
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

// ══════════════════════════════════════════════════════════
// UI COMPONENTS (Unchanged from original)
// ══════════════════════════════════════════════════════════

class _JobSummaryCard extends StatelessWidget {
  final JobModel job;
  const _JobSummaryCard({required this.job});

  Color get _statusColor {
    switch (job.status) {
      case AppConstants.statusAcceptedPendingPayment:
        return AppColors.warning;
      case AppConstants.statusFeePaid:
        return job.receiptApproved == true
            ? AppColors.success
            : AppColors.warning;
      case AppConstants.statusQuoteProvided:
        return AppColors.info;
      case AppConstants.statusWorkInProgress:
        return AppColors.teal;
      case AppConstants.statusCompleted:
        return AppColors.success;
      case AppConstants.statusCancelled:
        return AppColors.error;
      default:
        return AppColors.grey500;
    }
  }

  String get _statusLabel {
    switch (job.status) {
      case AppConstants.statusAcceptedPendingPayment:
        return 'Payment Pending';
      case AppConstants.statusFeePaid:
        return job.receiptApproved == true
            ? 'Payment Verified ✓'
            : 'Verifying Payment';
      case AppConstants.statusQuoteProvided:
        return 'Quote Ready';
      case AppConstants.statusWorkInProgress:
        return 'Work in Progress';
      case AppConstants.statusCompleted:
        return 'Completed ✓';
      case AppConstants.statusCancelled:
        return 'Cancelled';
      default:
        return job.status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  job.title,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _statusLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: _statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.location_on_outlined,
                  size: 14, color: AppColors.grey300),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  job.address,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.grey500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusTimeline extends StatelessWidget {
  final String status;
  const _StatusTimeline({required this.status});

  int get _currentStep {
    switch (status) {
      case AppConstants.statusAcceptedPendingPayment:
        return 1;
      case AppConstants.statusFeePaid:
        return 2;
      case AppConstants.statusQuoteProvided:
        return 3;
      case AppConstants.statusWorkInProgress:
        return 4;
      case AppConstants.statusCompleted:
        return 5;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = ['Pro Found', 'Pay Fee', 'Quote', 'Working', 'Done'];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: steps.asMap().entries.map((entry) {
          final index = entry.key;
          final label = entry.value;
          final isDone = index < _currentStep;
          final isActive = index == _currentStep - 1;

          return Expanded(
            child: Row(
              children: [
                Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isDone || isActive
                            ? AppColors.teal
                            : AppColors.grey100,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: isDone
                            ? const Icon(Icons.check_rounded,
                                color: AppColors.white, size: 14)
                            : Text(
                                '${index + 1}',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isActive
                                      ? AppColors.white
                                      : AppColors.grey300,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      style: GoogleFonts.poppins(
                        fontSize: 9,
                        fontWeight:
                            isActive ? FontWeight.w600 : FontWeight.w400,
                        color: isActive ? AppColors.teal : AppColors.grey300,
                      ),
                    ),
                  ],
                ),
                if (index < steps.length - 1)
                  Expanded(
                    child: Container(
                      height: 2,
                      margin: const EdgeInsets.only(bottom: 18),
                      color: isDone ? AppColors.teal : AppColors.grey100,
                    ),
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _PaymentSection extends StatelessWidget {
  final JobModel job;
  final File? receiptFile;
  final bool uploading;
  final VoidCallback onPickReceipt;
  final VoidCallback onSubmitReceipt;

  const _PaymentSection({
    required this.job,
    required this.receiptFile,
    required this.uploading,
    required this.onPickReceipt,
    required this.onSubmitReceipt,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pay Booking Fee',
          style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.black),
        ),
        const SizedBox(height: 4),
        Text(
          'Scan the QR code below and pay the booking fee to confirm your service.',
          style: GoogleFonts.poppins(fontSize: 13, color: AppColors.grey500),
        ),
        const SizedBox(height: 16),
        if (job.bookingFee != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.tealLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Amount: ',
                    style: GoogleFonts.poppins(
                        fontSize: 16, color: AppColors.grey700)),
                Text(
                  '₹${job.bookingFee!.toStringAsFixed(0)}',
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.teal,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.grey100),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: const Color(0xFF5F259F),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Center(
                      child: Text('Pe',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'PhonePe',
                    style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF5F259F)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Scan & Pay Using PhonePe App',
                style:
                    GoogleFonts.poppins(fontSize: 11, color: AppColors.grey500),
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  'assets/images/upi_qr.jpeg',
                  width: 220,
                  height: 220,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.grey100),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.qr_code_2_rounded,
                            size: 64, color: AppColors.grey300),
                        const SizedBox(height: 8),
                        Text('QR not loaded',
                            style: GoogleFonts.poppins(
                                fontSize: 12, color: AppColors.grey500)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'fazal8393@ybl',
                style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black),
              ),
              const SizedBox(height: 2),
              Text(
                'Pay using any UPI app',
                style:
                    GoogleFonts.poppins(fontSize: 11, color: AppColors.grey500),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _UpiIcon('G Pay'),
                  const SizedBox(width: 8),
                  _UpiIcon('PhonePe'),
                  const SizedBox(width: 8),
                  _UpiIcon('Paytm'),
                  const SizedBox(width: 8),
                  _UpiIcon('BHIM'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('Upload Payment Receipt',
            style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.black)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: onPickReceipt,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: receiptFile != null
                  ? AppColors.tealLight
                  : AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: receiptFile != null ? AppColors.teal : AppColors.grey100,
                width: 1.5,
              ),
            ),
            child: receiptFile != null
                ? Row(
                    children: [
                      const Icon(Icons.check_circle_rounded,
                          color: AppColors.teal, size: 22),
                      const SizedBox(width: 10),
                      Text('Receipt uploaded',
                          style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.teal)),
                      const Spacer(),
                      Text('Change',
                          style: GoogleFonts.poppins(
                              fontSize: 12, color: AppColors.teal)),
                    ],
                  )
                : Column(
                    children: [
                      const Icon(Icons.upload_rounded,
                          color: AppColors.grey300, size: 32),
                      const SizedBox(height: 8),
                      Text('Tap to upload screenshot',
                          style: GoogleFonts.poppins(
                              fontSize: 13, color: AppColors.grey500)),
                      Text('JPG, PNG supported',
                          style: GoogleFonts.poppins(
                              fontSize: 11, color: AppColors.grey300)),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: uploading ? null : onSubmitReceipt,
            child: uploading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: AppColors.white))
                : Text('Submit Receipt for Verification',
                    style: GoogleFonts.poppins(
                        fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

class _UpiIcon extends StatelessWidget {
  final String label;
  const _UpiIcon(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.grey100,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: AppColors.grey700)),
    );
  }
}

class _QuoteApprovalSection extends StatelessWidget {
  final JobModel job;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const _QuoteApprovalSection({
    required this.job,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final quote = job.quote;
    if (quote == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Quote from Professional',
            style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.black)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.grey100),
          ),
          child: Column(
            children: [
              _QuoteRow('Labor charges', '₹${quote['labor']}'),
              const Divider(height: 20),
              _QuoteRow('Parts & materials', '₹${quote['parts']}'),
              const Divider(height: 20),
              _QuoteRow('Total', '₹${quote['total']}', bold: true),
              if (quote['notes'] != null &&
                  quote['notes'].toString().isNotEmpty) ...[
                const Divider(height: 20),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Notes: ${quote['notes']}',
                      style: GoogleFonts.poppins(
                          fontSize: 12, color: AppColors.grey500)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: onAccept,
            child: Text('Accept Quote & Start Work',
                style: GoogleFonts.poppins(
                    fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton(
            onPressed: onReject,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.error),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Text('Reject Quote',
                style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.error)),
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

class _QuoteRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  const _QuoteRow(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: GoogleFonts.poppins(
                fontSize: bold ? 15 : 14,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                color: bold ? AppColors.black : AppColors.grey700)),
        Text(value,
            style: GoogleFonts.poppins(
                fontSize: bold ? 15 : 14,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: bold ? AppColors.teal : AppColors.black)),
      ],
    );
  }
}

class _WaitingSection extends StatelessWidget {
  final String message;
  final IconData icon;
  final Color color;

  const _WaitingSection({
    required this.message,
    required this.icon,
    required this.color,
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
          Text(message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  fontSize: 14, color: AppColors.grey700, height: 1.5)),
        ],
      ),
    );
  }
}

class _RatingSection extends StatelessWidget {
  final JobModel job;
  final double rating;
  final double tipAmount;
  final File? tipReceiptFile;
  final bool submitting;
  final Function(double) onRatingChanged;
  final Function(double) onTipChanged;
  final VoidCallback onPickTipReceipt;
  final VoidCallback onSubmit;

  const _RatingSection({
    required this.job,
    required this.rating,
    required this.tipAmount,
    required this.tipReceiptFile,
    required this.submitting,
    required this.onRatingChanged,
    required this.onTipChanged,
    required this.onPickTipReceipt,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Job Completed! 🎉',
            style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.black)),
        const SizedBox(height: 4),
        Text('How was the service?',
            style: GoogleFonts.poppins(fontSize: 13, color: AppColors.grey500)),
        const SizedBox(height: 20),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(5, (index) {
              return GestureDetector(
                onTap: () => onRatingChanged(index + 1.0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    index < rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: index < rating
                        ? const Color(0xFFF39C12)
                        : AppColors.grey300,
                    size: 40,
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 24),
        Text('Leave a Tip (Optional)',
            style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.black)),
        const SizedBox(height: 8),
        Row(
          children: [50, 100, 200, 500].map((amount) {
            final isSelected = tipAmount == amount.toDouble();
            return Expanded(
              child: GestureDetector(
                onTap: () => onTipChanged(isSelected ? 0 : amount.toDouble()),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.teal : AppColors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: isSelected ? AppColors.teal : AppColors.grey100),
                  ),
                  child: Center(
                    child: Text('₹$amount',
                        style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? AppColors.white
                                : AppColors.grey700)),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (tipAmount > 0) ...[
          const SizedBox(height: 12),
          GestureDetector(
            onTap: onPickTipReceipt,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: tipReceiptFile != null
                    ? AppColors.tealLight
                    : AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: tipReceiptFile != null
                        ? AppColors.teal
                        : AppColors.grey100),
              ),
              child: Row(
                children: [
                  Icon(
                    tipReceiptFile != null
                        ? Icons.check_circle_rounded
                        : Icons.upload_rounded,
                    color: tipReceiptFile != null
                        ? AppColors.teal
                        : AppColors.grey300,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    tipReceiptFile != null
                        ? 'Tip receipt uploaded'
                        : 'Upload tip payment receipt',
                    style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: tipReceiptFile != null
                            ? AppColors.teal
                            : AppColors.grey500),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: submitting ? null : onSubmit,
            child: submitting
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: AppColors.white))
                : Text('Submit Rating',
                    style: GoogleFonts.poppins(
                        fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

class _CompletedSection extends StatelessWidget {
  final JobModel job;
  const _CompletedSection({required this.job});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.success.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.success.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          const Icon(Icons.check_circle_rounded,
              color: AppColors.success, size: 56),
          const SizedBox(height: 12),
          Text('Job Completed',
              style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              return Icon(
                index < (job.rating ?? 0)
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
                color: const Color(0xFFF39C12),
                size: 24,
              );
            }),
          ),
          if (job.tip != null && job.tip! > 0) ...[
            const SizedBox(height: 8),
            Text('Tip given: ₹${job.tip!.toStringAsFixed(0)}',
                style: GoogleFonts.poppins(
                    fontSize: 13, color: AppColors.grey500)),
          ],
        ],
      ),
    );
  }
}

class _ComplaintStatusSection extends StatelessWidget {
  final String complaintId;
  const _ComplaintStatusSection({required this.complaintId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('complaints')
          .doc(complaintId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox.shrink();
        }
        final data = snapshot.data!.data() as Map<String, dynamic>;
        final isResolved = data['status'] == 'resolved';
        final adminReply = data['adminReply'];
        final issue = data['issue'] ?? '';

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isResolved
                ? AppColors.success.withOpacity(0.05)
                : AppColors.warning.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isResolved
                  ? AppColors.success.withOpacity(0.3)
                  : AppColors.warning.withOpacity(0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isResolved
                        ? Icons.check_circle_rounded
                        : Icons.report_rounded,
                    color: isResolved ? AppColors.success : AppColors.warning,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isResolved
                        ? 'Complaint Resolved ✓'
                        : 'Complaint Under Review',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isResolved ? AppColors.success : AppColors.warning,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Your issue: $issue',
                style:
                    GoogleFonts.poppins(fontSize: 12, color: AppColors.grey700),
              ),
              if (adminReply != null && adminReply.toString().isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.tealLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.support_agent_rounded,
                          color: AppColors.teal, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Admin reply:',
                                style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.teal)),
                            const SizedBox(height: 2),
                            Text(adminReply.toString(),
                                style: GoogleFonts.poppins(
                                    fontSize: 12, color: AppColors.tealDark)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                const SizedBox(height: 6),
                Text(
                  'Admin will respond shortly.',
                  style: GoogleFonts.poppins(
                      fontSize: 12, color: AppColors.grey500),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
