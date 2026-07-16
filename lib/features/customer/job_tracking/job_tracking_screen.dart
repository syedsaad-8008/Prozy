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
import 'package:prozy/features/customer/payment/payment_screen_with_tracking.dart';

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

      // Update professional's rating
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

  /// Update professional's rating dynamically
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

                      // Fee paid — Show tracking button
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
                            // Track Professional Button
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
// UI COMPONENTS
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
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Payment Required',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Booking Fee: ₹${job.bookingFee?.toStringAsFixed(0) ?? '0'}',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(height: 16),
          if (receiptFile != null) ...[
            Container(
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                image: DecorationImage(
                  image: FileImage(receiptFile!),
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: onPickReceipt,
            icon: const Icon(Icons.image_outlined, size: 18),
            label: Text(
              receiptFile == null ? 'Upload Receipt' : 'Change Receipt',
              style: GoogleFonts.poppins(fontSize: 14),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: uploading ? null : onSubmitReceipt,
              child: uploading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.white,
                      ),
                    )
                  : Text(
                      'Submit Payment',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: AppColors.grey700,
              ),
            ),
          ),
        ],
      ),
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
    if (quote == null) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quote Received',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Labor',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.grey500,
                      ),
                    ),
                    Text(
                      '₹${quote['laborCharge'] ?? 0}',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Parts',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.grey500,
                      ),
                    ),
                    Text(
                      '₹${quote['partsEstimate'] ?? 0}',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.grey500,
                      ),
                    ),
                    Text(
                      '₹${quote['totalEstimate'] ?? 0}',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.teal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onReject,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                  ),
                  child: Text(
                    'Reject',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.error,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: onAccept,
                  child: Text(
                    'Accept',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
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
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rate Your Experience',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              return IconButton(
                icon: Icon(
                  index < rating
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: const Color(0xFFF39C12),
                  size: 40,
                ),
                onPressed: () => onRatingChanged((index + 1).toDouble()),
              );
            }),
          ),
          const SizedBox(height: 20),
          Text(
            'Add Tip (Optional)',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.grey700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [50, 100, 150, 200].map((amount) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: OutlinedButton(
                    onPressed: () => onTipChanged(amount.toDouble()),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: tipAmount == amount
                          ? AppColors.teal.withOpacity(0.1)
                          : null,
                      side: BorderSide(
                        color: tipAmount == amount
                            ? AppColors.teal
                            : AppColors.grey100,
                      ),
                    ),
                    child: Text(
                      '₹$amount',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: tipAmount == amount
                            ? AppColors.teal
                            : AppColors.grey500,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          if (tipAmount > 0) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onPickTipReceipt,
              icon: const Icon(Icons.image_outlined, size: 18),
              label: Text(
                tipReceiptFile == null
                    ? 'Upload Tip Receipt'
                    : 'Receipt Uploaded ✓',
                style: GoogleFonts.poppins(fontSize: 13),
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: submitting ? null : onSubmit,
              child: submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.white,
                      ),
                    )
                  : Text(
                      'Submit Review',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompletedSection extends StatelessWidget {
  final JobModel job;

  const _CompletedSection({required this.job});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(Icons.check_circle_rounded,
              color: AppColors.success, size: 64),
          const SizedBox(height: 16),
          Text(
            'Job Completed!',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Thank you for using Prozy!',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.grey500,
            ),
          ),
          if (job.rating != null) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Your Rating: ',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppColors.grey500,
                  ),
                ),
                ...List.generate(5, (index) {
                  return Icon(
                    index < job.rating!.round()
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: const Color(0xFFF39C12),
                    size: 18,
                  );
                }),
              ],
            ),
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
        if (!snapshot.hasData) {
          return const SizedBox.shrink();
        }

        final data = snapshot.data!.data() as Map<String, dynamic>?;
        if (data == null) return const SizedBox.shrink();

        final status = data['status'] as String? ?? 'open';
        final adminReply = data['adminReply'] as String?;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.warning, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      color: AppColors.warning, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Complaint Status',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: status == 'resolved'
                          ? AppColors.success.withOpacity(0.1)
                          : AppColors.warning.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      status == 'resolved' ? 'Resolved' : 'Under Review',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: status == 'resolved'
                            ? AppColors.success
                            : AppColors.warning,
                      ),
                    ),
                  ),
                ],
              ),
              if (adminReply != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.grey100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Admin Response:',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.grey500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        adminReply,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.grey700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
