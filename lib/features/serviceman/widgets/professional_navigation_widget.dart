import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../models/job_model.dart';
import '../../../services/firestore_service.dart';
import '../../../services/location_tracking_service.dart'; // ✅ NEW IMPORT
import 'package:url_launcher/url_launcher.dart';

class JobDetailScreen extends StatefulWidget {
  const JobDetailScreen({super.key});

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  final _firestoreService = FirestoreService();
  final _uid = FirebaseAuth.instance.currentUser?.uid;
  final _reasonController = TextEditingController();
  bool _loading = false;
  late String _jobId;
  bool _jobIdLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_jobIdLoaded) {
      _jobId = ModalRoute.of(context)?.settings.arguments as String;
      _jobIdLoaded = true;
    }
  }

  // ✅ NEW: Check if professional can see full address
  bool _canSeeFullAddress(JobModel job) {
    // Only assigned professional can see address
    if (job.assignedTo != _uid) return false;

    // Address visible AFTER payment (fee_paid onwards)
    return job.status != AppConstants.statusBroadcasting &&
        job.status != AppConstants.statusAcceptedPendingPayment;
  }

  // ✅ NEW: Get safe address based on payment status
  String _getSafeAddress(JobModel job) {
    if (_canSeeFullAddress(job)) {
      return job.address; // Full address
    }

    // Extract only city/area from full address
    final parts = job.address.split(',').map((e) => e.trim()).toList();

    if (parts.length >= 2) {
      return parts.length >= 4 ? '${parts[parts.length - 2]} area' : parts.last;
    }

    return 'General area (address visible after payment)';
  }

  Future<void> _acceptJob(JobModel job) async {
    setState(() => _loading = true);
    try {
      await _firestoreService.updateJobStatus(
        jobId: job.jobId,
        customerId: job.customerId,
        status: AppConstants.statusAcceptedPendingPayment,
        extraData: {'assignedTo': _uid},
      );

      // ✅ NEW: Start location tracking service
      await LocationTrackingService().checkAndStartTracking();

      if (!mounted) return;
      _showSnack('Job accepted! Waiting for customer payment.');
      Navigator.pop(context);
    } catch (e) {
      setState(() => _loading = false);
      _showSnack('Failed to accept job. Try again.');
    }
  }

  Future<void> _declineJob(JobModel job) async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      _showSnack('Please provide a reason for declining');
      return;
    }

    setState(() => _loading = true);
    try {
      await _firestoreService.declineJob(
        jobId: job.jobId,
        professionalId: _uid!,
        reason: reason,
      );

      await _firestoreService.deductGoodwillPoints(
        uid: _uid,
        points: 2,
        reason: 'Declined job: ${job.title}',
      );

      if (!mounted) return;
      _showSnack('Job declined.');
      Navigator.pop(context);
    } catch (e) {
      setState(() => _loading = false);
      _showSnack('Failed to decline job. Try again.');
    }
  }

  void _showDeclineDialog(JobModel job) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.grey100,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Decline Job',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Declining will reduce your goodwill points by 2.',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.grey500,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _reasonController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              style: GoogleFonts.poppins(fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Reason for declining...',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.grey100),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      minimumSize: const Size(0, 48),
                    ),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: AppColors.grey700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _loading
                        ? null
                        : () {
                            Navigator.pop(context);
                            _declineJob(job);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.error,
                      foregroundColor: AppColors.white,
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Decline',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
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
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Job Details'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('jobs')
            .doc(_jobIdLoaded ? _jobId : '')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppColors.teal,
                strokeWidth: 2,
              ),
            );
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(
              child: Text(
                'Job not found',
                style: GoogleFonts.poppins(color: AppColors.grey500),
              ),
            );
          }

          final job = JobModel.fromFirestore(snapshot.data!);
          final isBroadcasting = job.status == AppConstants.statusBroadcasting;
          final isAssignedToMe = job.assignedTo == _uid;
          final canSeeAddress = _canSeeFullAddress(job);

          // ✅ NEW: Auto-start tracking when payment is verified
          if (isAssignedToMe &&
              job.receiptApproved == true &&
              (job.status == AppConstants.statusFeePaid ||
                  job.status == AppConstants.statusWorkInProgress)) {
            // Start tracking in the background (non-blocking)
            Future.microtask(() {
              LocationTrackingService().checkAndStartTracking();
            });
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category + status
                Row(
                  children: [
                    _CategoryBadge(job.category),
                    const Spacer(),
                    _StatusBadge(job.status),
                  ],
                ),
                const SizedBox(height: 16),

                // Title
                Text(
                  job.title,
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 8),

                // Time + location row
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded,
                        size: 14, color: AppColors.grey300),
                    const SizedBox(width: 4),
                    Text(
                      _timeAgo(job.createdAt),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.grey500,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Icon(Icons.location_on_outlined,
                        size: 14, color: AppColors.grey300),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        _getSafeAddress(job), // ✅ CHANGED: Conditional address
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: canSeeAddress
                              ? AppColors.grey500
                              : AppColors
                                  .warning, // Different color for masked address
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Description
                _SectionTitle('Description'),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.grey100),
                  ),
                  child: Text(
                    job.description,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: AppColors.grey700,
                      height: 1.6,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Media
                if (job.mediaUrls.isNotEmpty) ...[
                  _SectionTitle('Photos & Videos (${job.mediaUrls.length})'),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 110,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: job.mediaUrls.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final url = job.mediaUrls[index];
                        return GestureDetector(
                          onTap: () => _showFullMedia(url),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CachedNetworkImage(
                              imageUrl: url,
                              width: 110,
                              height: 110,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                width: 110,
                                height: 110,
                                color: AppColors.grey100,
                                child: const Icon(
                                  Icons.image_outlined,
                                  color: AppColors.grey300,
                                ),
                              ),
                              errorWidget: (context, url, error) => Container(
                                width: 110,
                                height: 110,
                                color: AppColors.grey100,
                                child: const Icon(
                                  Icons.broken_image_outlined,
                                  color: AppColors.grey300,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Booking fee
                if (job.bookingFee != null) ...[
                  _SectionTitle('Booking Fee'),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.tealLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.currency_rupee_rounded,
                            color: AppColors.teal, size: 22),
                        const SizedBox(width: 8),
                        Text(
                          '₹${job.bookingFee!.toStringAsFixed(0)}',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.teal,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          job.receiptApproved == true
                              ? 'Payment verified ✓'
                              : 'Awaiting payment',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: job.receiptApproved == true
                                ? AppColors.success
                                : AppColors.warning,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // ✅ CHANGED: Customer details now only visible AFTER fee_paid
                if (canSeeAddress) ...[
                  _SectionTitle('Customer Details'),
                  const SizedBox(height: 8),
                  StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(job.customerId)
                        .snapshots(),
                    builder: (context, snap) {
                      final data = snap.data?.data() as Map<String, dynamic>?;
                      final name = data?['name'] ?? 'Customer';
                      final phone = data?['phone'] ?? '';
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.success.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.success.withOpacity(0.3),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.person_rounded,
                                    color: AppColors.success, size: 20),
                                const SizedBox(width: 10),
                                Text(
                                  name,
                                  style: GoogleFonts.poppins(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.black,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(Icons.phone_rounded,
                                    color: AppColors.success, size: 20),
                                const SizedBox(width: 10),
                                Text(
                                  phone,
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: AppColors.grey700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(Icons.location_on_rounded,
                                    color: AppColors.success, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    job.address, // ✅ Full address shown here
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      color: AppColors.grey700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                ],

                // ✅ NEW: Professional Navigation Widget (shows route to customer)
                if (canSeeAddress) ...[
                  ProfessionalNavigationWidget(
                    customerLat: job.lat,
                    customerLng: job.lng,
                    customerAddress: job.address,
                  ),
                  const SizedBox(height: 20),
                ],

                // ✅ NEW: Payment pending notice (if assigned but not paid yet)
                if (isAssignedToMe && !canSeeAddress) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.warning.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_outline_rounded,
                            color: AppColors.warning, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Full address and customer details will be visible after payment is verified.',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppColors.warning,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Quote section
                if (job.quote != null) ...[
                  _SectionTitle('Quote'),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.grey100),
                    ),
                    child: Column(
                      children: [
                        _QuoteRow('Labor', '₹${job.quote!['labor']}'),
                        const Divider(height: 16),
                        _QuoteRow('Parts', '₹${job.quote!['parts']}'),
                        const Divider(height: 16),
                        _QuoteRow(
                          'Total',
                          '₹${job.quote!['total']}',
                          bold: true,
                        ),
                        if (job.quote!['notes'] != null &&
                            job.quote!['notes'].toString().isNotEmpty) ...[
                          const Divider(height: 16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Notes: ${job.quote!['notes']}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: AppColors.grey500,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                const SizedBox(height: 8),

                // ── Action Buttons ────────────────────────
                // Accept + Decline (stacked, full width)
                if (isBroadcasting) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _loading ? null : () => _acceptJob(job),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.teal,
                        foregroundColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : Text(
                              'Accept Job',
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.white,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      onPressed:
                          _loading ? null : () => _showDeclineDialog(job),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Decline Job',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ),
                ],

                // Provide quote button
                if (isAssignedToMe &&
                    job.status == AppConstants.statusFeePaid) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        '/provide_quote',
                        arguments: job.jobId,
                      ),
                      child: Text(
                        'Provide Quote',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],

                // Complete job button
                if (isAssignedToMe &&
                    job.status == AppConstants.statusWorkInProgress) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        '/complete_job',
                        arguments: job.jobId,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                      ),
                      child: Text(
                        'Mark as Complete',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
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

  void _showFullMedia(String url) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.contain,
              ),
            ),
            Positioned(
              top: 40,
              right: 16,
              child: IconButton(
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mins ago';
    if (diff.inHours < 24) return '${diff.inHours} hours ago';
    return '${diff.inDays} days ago';
  }
}

// ── Shared widgets ────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.black,
      ),
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  final String category;
  const _CategoryBadge(this.category);

  Color get _color {
    switch (category) {
      case 'electrician':
        return const Color(0xFFF39C12);
      case 'plumber':
        return const Color(0xFF2980B9);
      case 'carpenter':
        return const Color(0xFF8B4513);
      default:
        return AppColors.teal;
    }
  }

  IconData get _icon {
    switch (category) {
      case 'electrician':
        return Icons.electric_bolt_rounded;
      case 'plumber':
        return Icons.plumbing_rounded;
      case 'carpenter':
        return Icons.handyman_rounded;
      default:
        return Icons.build_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, color: _color, size: 16),
          const SizedBox(width: 6),
          Text(
            category[0].toUpperCase() + category.substring(1),
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _color,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge(this.status);

  Color get _color {
    switch (status) {
      case AppConstants.statusBroadcasting:
        return AppColors.teal;
      case AppConstants.statusAcceptedPendingPayment:
        return AppColors.warning;
      case AppConstants.statusFeePaid:
        return AppColors.success;
      case AppConstants.statusWorkInProgress:
        return AppColors.info;
      case AppConstants.statusCompleted:
        return AppColors.success;
      default:
        return AppColors.grey500;
    }
  }

  String get _label {
    switch (status) {
      case AppConstants.statusBroadcasting:
        return 'Open';
      case AppConstants.statusAcceptedPendingPayment:
        return 'Awaiting Payment';
      case AppConstants.statusFeePaid:
        return 'Fee Paid';
      case AppConstants.statusQuoteProvided:
        return 'Quote Sent';
      case AppConstants.statusWorkInProgress:
        return 'In Progress';
      case AppConstants.statusCompleted:
        return 'Completed';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _color.withOpacity(0.3)),
      ),
      child: Text(
        _label,
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: _color,
        ),
      ),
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
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: bold ? 15 : 14,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            color: bold ? AppColors.black : AppColors.grey700,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: bold ? 15 : 14,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: bold ? AppColors.teal : AppColors.black,
          ),
        ),
      ],
    );
  }
}

// ── Professional Navigation Widget ───────────────────────────────────

class ProfessionalNavigationWidget extends StatelessWidget {
  final double? customerLat;
  final double? customerLng;
  final String customerAddress;

  const ProfessionalNavigationWidget({
    super.key,
    required this.customerLat,
    required this.customerLng,
    required this.customerAddress,
  });

  Future<void> _openNavigation() async {
    Uri uri;
    if (customerLat != null && customerLng != null) {
      // Prefer coordinates for accuracy
      uri = Uri.parse(
          'https://www.google.com/maps/dir/?api=1&destination=$customerLat,$customerLng&travelmode=driving');
    } else {
      // Fallback to address search
      final encoded = Uri.encodeComponent(customerAddress);
      uri = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=$encoded');
    }

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.tealLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.teal.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.teal.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.navigation_rounded,
              color: AppColors.teal,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Customer Location',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.teal,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  customerAddress,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.grey700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            onPressed: _openNavigation,
            icon: const Icon(Icons.directions_rounded, size: 16),
            label: Text(
              'Navigate',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.teal,
              foregroundColor: AppColors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
