import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

class AdminJobDetailScreen extends StatefulWidget {
  const AdminJobDetailScreen({super.key});

  @override
  State<AdminJobDetailScreen> createState() => _AdminJobDetailScreenState();
}

class _AdminJobDetailScreenState extends State<AdminJobDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late String _jobId;
  bool _jobIdLoaded = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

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

  Future<void> _approveReceipt(Map<String, dynamic> data) async {
    try {
      final batch = FirebaseFirestore.instance.batch();
      batch.update(FirebaseFirestore.instance.collection('jobs').doc(_jobId),
          {'receiptApproved': true});
      batch.update(
          FirebaseFirestore.instance
              .collection('users')
              .doc(data['customerId'])
              .collection('requestedJobs')
              .doc(_jobId),
          {'receiptApproved': true});
      await batch.commit();
      _showSnack('Receipt approved!');
    } catch (e) {
      _showSnack('Error: ${e.toString()}');
    }
  }

  Future<void> _setFee(Map<String, dynamic> data, double fee) async {
    try {
      final batch = FirebaseFirestore.instance.batch();
      batch.update(FirebaseFirestore.instance.collection('jobs').doc(_jobId),
          {'bookingFee': fee});
      batch.update(
          FirebaseFirestore.instance
              .collection('users')
              .doc(data['customerId'])
              .collection('requestedJobs')
              .doc(_jobId),
          {'bookingFee': fee});
      await batch.commit();
      _showSnack('Fee set to ₹${fee.toStringAsFixed(0)}');
    } catch (e) {
      _showSnack('Error: ${e.toString()}');
    }
  }

  void _showFeeDialog(Map<String, dynamic> data) {
    final controller =
        TextEditingController(text: data['bookingFee']?.toString() ?? '');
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
            Text('Set Booking Fee',
                style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black)),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              style: GoogleFonts.poppins(fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Enter amount in ₹',
                prefixIcon: Icon(Icons.currency_rupee_rounded, size: 18),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  final fee = double.tryParse(controller.text);
                  if (fee != null && fee > 0) {
                    Navigator.pop(context);
                    _setFee(data, fee);
                  }
                },
                child: Text('Set Fee',
                    style: GoogleFonts.poppins(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ),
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
    _tabController.dispose();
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
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.teal,
          unselectedLabelColor: AppColors.grey500,
          indicatorColor: AppColors.teal,
          isScrollable: true,
          labelStyle:
              GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Media'),
            Tab(text: 'Financial'),
            Tab(text: 'Complaints'),
          ],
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
                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.teal, strokeWidth: 2),
                  );
                }
                final data =
                    snapshot.data!.data() as Map<String, dynamic>? ?? {};

                return TabBarView(
                  controller: _tabController,
                  children: [
                    _OverviewTab(
                      jobId: _jobId,
                      data: data,
                      onSetFee: () => _showFeeDialog(data),
                      onApproveReceipt: () => _approveReceipt(data),
                    ),
                    _MediaTab(data: data),
                    _FinancialTab(data: data),
                    _JobComplaintsTab(jobId: _jobId),
                  ],
                );
              },
            ),
    );
  }
}

// ── Overview Tab ──────────────────────────────────────────

class _OverviewTab extends StatefulWidget {
  final String jobId;
  final Map<String, dynamic> data;
  final VoidCallback onSetFee;
  final VoidCallback onApproveReceipt;

  const _OverviewTab({
    required this.jobId,
    required this.data,
    required this.onSetFee,
    required this.onApproveReceipt,
  });

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  bool _loading = false;

  String _formatDate(dynamic ts) {
    if (ts == null) return 'N/A';
    try {
      final dt = (ts as dynamic).toDate() as DateTime;
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'N/A';
    }
  }

  String _timeTaken(dynamic created, dynamic completed) {
    if (created == null || completed == null) return 'N/A';
    try {
      final start = (created as dynamic).toDate() as DateTime;
      final end = (completed as dynamic).toDate() as DateTime;
      final diff = end.difference(start);
      if (diff.inHours > 0) return '${diff.inHours}h ${diff.inMinutes % 60}m';
      return '${diff.inMinutes}m';
    } catch (e) {
      return 'N/A';
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.poppins(fontSize: 13)),
      backgroundColor: AppColors.black,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  Future<void> _forceCancelJob() async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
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
            Text('Force Cancel Job',
                style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black)),
            const SizedBox(height: 4),
            Text('This will cancel the job and notify both parties.',
                style: GoogleFonts.poppins(
                    fontSize: 12, color: AppColors.grey500)),
            const SizedBox(height: 16),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              style: GoogleFonts.poppins(fontSize: 14),
              decoration:
                  const InputDecoration(hintText: 'Reason for cancellation...'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text('Back',
                        style: GoogleFonts.poppins(
                            fontSize: 13, color: AppColors.grey700)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error),
                    child: Text('Cancel Job',
                        style: GoogleFonts.poppins(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    // Guard against missing customerId
    final customerId = widget.data['customerId'] as String?;
    if (customerId == null || customerId.isEmpty) {
      _showSnack('Error: missing customer ID on this job');
      return;
    }

    setState(() => _loading = true);

    try {
      final batch = FirebaseFirestore.instance.batch();
      final jobRef =
          FirebaseFirestore.instance.collection('jobs').doc(widget.jobId);
      final customerRef = FirebaseFirestore.instance
          .collection('users')
          .doc(customerId)
          .collection('requestedJobs')
          .doc(widget.jobId);

      final cancelData = {
        'status': AppConstants.statusCancelled,
        'cancelledBy': 'admin',
        'cancelReason': reasonCtrl.text.trim(),
        'cancelledAt': FieldValue.serverTimestamp(),
      };

      batch.update(jobRef, cancelData);
      batch.update(customerRef, cancelData);
      batch.set(
        FirebaseFirestore.instance.collection('adminActions').doc(),
        {
          'type': 'force_cancel',
          'jobId': widget.jobId,
          'reason': reasonCtrl.text.trim(),
          'timestamp': FieldValue.serverTimestamp(),
        },
      );

      await batch.commit();
      if (!mounted) return;
      setState(() => _loading = false);
      _showSnack('Job cancelled');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showSnack('Error cancelling job: ${e.toString()}');
    }
  }

  Future<void> _forceCompleteJob() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Force Complete?',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
        content: Text(
            'Mark this job as completed? Use only if professional is unresponsive.',
            style: GoogleFonts.poppins(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: GoogleFonts.poppins(color: AppColors.grey500)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Force Complete',
                style: GoogleFonts.poppins(
                    color: AppColors.success, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final customerId = widget.data['customerId'] as String?;
    if (customerId == null || customerId.isEmpty) {
      _showSnack('Error: missing customer ID on this job');
      return;
    }

    setState(() => _loading = true);

    try {
      final batch = FirebaseFirestore.instance.batch();
      final jobRef =
          FirebaseFirestore.instance.collection('jobs').doc(widget.jobId);
      final customerRef = FirebaseFirestore.instance
          .collection('users')
          .doc(customerId)
          .collection('requestedJobs')
          .doc(widget.jobId);

      final completeData = {
        'status': AppConstants.statusCompleted,
        'completedBy': 'admin',
        'completedAt': FieldValue.serverTimestamp(),
      };

      batch.update(jobRef, completeData);
      batch.update(customerRef, completeData);
      batch.set(
        FirebaseFirestore.instance.collection('adminActions').doc(),
        {
          'type': 'force_complete',
          'jobId': widget.jobId,
          'timestamp': FieldValue.serverTimestamp(),
        },
      );

      await batch.commit();
      if (!mounted) return;
      setState(() => _loading = false);
      _showSnack('Job marked as complete');
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showSnack('Error completing job: ${e.toString()}');
    }
  }

  Future<void> _reassignJob() async {
    final category = widget.data['category'] ?? '';
    final currentPro = widget.data['assignedTo'];

    final prosSnap = await FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: AppConstants.roleProfessional)
        .where('isApproved', isEqualTo: true)
        .where('trade', isEqualTo: category)
        .get();

    final pros = prosSnap.docs.where((d) => d.id != currentPro).toList();

    if (!mounted) return;

    if (pros.isEmpty) {
      _showSnack('No other approved $category professionals available');
      return;
    }

    String? selectedProId;

    await showModalBottomSheet(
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
              Text('Reassign Job',
                  style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black)),
              Text('Select a new professional',
                  style: GoogleFonts.poppins(
                      fontSize: 12, color: AppColors.grey500)),
              const SizedBox(height: 16),
              ...pros.map((doc) {
                final proData = doc.data();
                final proName = proData['name'] ?? 'Unknown';
                final proPhone = proData['phone'] ?? '';
                final isSelected = selectedProId == doc.id;

                return GestureDetector(
                  onTap: () => setSheet(() => selectedProId = doc.id),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.tealLight
                          : AppColors.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? AppColors.teal : AppColors.grey100,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.teal.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              proName.isNotEmpty
                                  ? proName[0].toUpperCase()
                                  : '?',
                              style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.teal),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(proName,
                                  style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.black)),
                              Text(proPhone,
                                  style: GoogleFonts.poppins(
                                      fontSize: 11, color: AppColors.grey500)),
                            ],
                          ),
                        ),
                        if (isSelected)
                          const Icon(Icons.check_circle_rounded,
                              color: AppColors.teal, size: 20),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: selectedProId == null
                      ? null
                      : () async {
                          Navigator.pop(ctx);
                          setState(() => _loading = true);

                          try {
                            final customerId =
                                widget.data['customerId'] as String?;
                            if (customerId == null || customerId.isEmpty) {
                              setState(() => _loading = false);
                              _showSnack('Error: missing customer ID');
                              return;
                            }

                            final batch = FirebaseFirestore.instance.batch();
                            final jobRef = FirebaseFirestore.instance
                                .collection('jobs')
                                .doc(widget.jobId);
                            final customerRef = FirebaseFirestore.instance
                                .collection('users')
                                .doc(customerId)
                                .collection('requestedJobs')
                                .doc(widget.jobId);

                            final reassignData = {
                              'assignedTo': selectedProId,
                              'professionalId': selectedProId,
                              'status':
                                  AppConstants.statusAcceptedPendingPayment,
                              'reassignedBy': 'admin',
                              'reassignedAt': FieldValue.serverTimestamp(),
                            };

                            batch.update(jobRef, reassignData);
                            batch.update(customerRef, reassignData);
                            batch.set(
                              FirebaseFirestore.instance
                                  .collection('adminActions')
                                  .doc(),
                              {
                                'type': 'reassign',
                                'jobId': widget.jobId,
                                'newProId': selectedProId,
                                'timestamp': FieldValue.serverTimestamp(),
                              },
                            );

                            await batch.commit();
                            if (!mounted) return;
                            setState(() => _loading = false);
                            _showSnack('Job reassigned!');
                          } catch (e) {
                            if (!mounted) return;
                            setState(() => _loading = false);
                            _showSnack('Error: ${e.toString()}');
                          }
                        },
                  child: Text('Confirm Reassign',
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

  Future<void> _extendRadius() async {
    final ctrl = TextEditingController(
        text: (widget.data['currentRadius'] ?? 5).toString());

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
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
            Text('Extend Broadcast Radius',
                style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black)),
            const SizedBox(height: 4),
            Text('Current: ${widget.data['currentRadius'] ?? 5} km',
                style: GoogleFonts.poppins(
                    fontSize: 12, color: AppColors.grey500)),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              style: GoogleFonts.poppins(fontSize: 14),
              decoration: const InputDecoration(
                  hintText: 'New radius in km', suffixText: 'km'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () async {
                  final radius = double.tryParse(ctrl.text) ?? 5;
                  Navigator.pop(ctx);
                  setState(() => _loading = true);
                  try {
                    await FirebaseFirestore.instance
                        .collection('jobs')
                        .doc(widget.jobId)
                        .update({'currentRadius': radius});
                    if (!mounted) return;
                    setState(() => _loading = false);
                    _showSnack('Radius updated to ${radius}km');
                  } catch (e) {
                    if (!mounted) return;
                    setState(() => _loading = false);
                    _showSnack('Error: ${e.toString()}');
                  }
                },
                child: Text('Update Radius',
                    style: GoogleFonts.poppins(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleFreeze() async {
    final isFrozen = widget.data['frozen'] == true;
    setState(() => _loading = true);

    try {
      await FirebaseFirestore.instance
          .collection('jobs')
          .doc(widget.jobId)
          .update({
        'frozen': !isFrozen,
        'frozenAt': isFrozen ? null : FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      setState(() => _loading = false);
      _showSnack(isFrozen ? 'Job unfrozen' : 'Job frozen/paused');
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showSnack('Error: ${e.toString()}');
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case AppConstants.statusCompleted:
        return AppColors.success;
      case AppConstants.statusCancelled:
        return AppColors.error;
      case AppConstants.statusWorkInProgress:
        return AppColors.teal;
      case AppConstants.statusFeePaid:
        return AppColors.success;
      default:
        return AppColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.data['status'] ?? '';
    final title = widget.data['title'] ?? '';
    final category = widget.data['category'] ?? '';
    final description = widget.data['description'] ?? '';
    final address = widget.data['address'] ?? '';
    final customerId = widget.data['customerId'] ?? '';
    final assignedTo = widget.data['assignedTo'];
    final rating = widget.data['rating'];
    final tip = widget.data['tip'];
    final declinedBy = List.from(widget.data['declinedBy'] ?? []);
    final isFrozen = widget.data['frozen'] == true;
    final isActive = status != AppConstants.statusCompleted &&
        status != AppConstants.statusCancelled;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(title.isNotEmpty ? title : category,
                          style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black)),
                    ),
                    Row(
                      children: [
                        if (isFrozen) ...[
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.info.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text('Frozen ❄️',
                                style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    color: AppColors.info,
                                    fontWeight: FontWeight.w500)),
                          ),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _statusColor(status).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            status.replaceAll('_', ' '),
                            style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: _statusColor(status),
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _DetailRow(label: 'Category', value: category),
                _DetailRow(label: 'Address', value: address),
                _DetailRow(
                    label: 'Posted',
                    value: _formatDate(widget.data['createdAt'])),
                _DetailRow(
                    label: 'Time Taken',
                    value: _timeTaken(
                        widget.data['createdAt'], widget.data['completedAt'])),
                if (rating != null)
                  _DetailRow(label: 'Rating', value: '⭐ $rating / 5'),
                if (tip != null) _DetailRow(label: 'Tip', value: '₹$tip'),
                _DetailRow(
                    label: 'Declined by',
                    value: '${declinedBy.length} professional(s)'),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Customer
          _SectionTitle('Customer'),
          FutureBuilder<DocumentSnapshot>(
            future: FirebaseFirestore.instance
                .collection('users')
                .doc(customerId)
                .get(),
            builder: (context, snap) {
              final cd = snap.data?.data() as Map<String, dynamic>? ?? {};
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _DetailRow(label: 'Name', value: cd['name'] ?? 'Unknown'),
                    _DetailRow(label: 'Phone', value: cd['phone'] ?? ''),
                    if (cd['prozyId'] != null)
                      _DetailRow(label: 'Prozy ID', value: cd['prozyId']),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 12),

          // Professional
          if (assignedTo != null) ...[
            _SectionTitle('Professional'),
            FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('users')
                  .doc(assignedTo)
                  .get(),
              builder: (context, snap) {
                final pd = snap.data?.data() as Map<String, dynamic>? ?? {};
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      _DetailRow(label: 'Name', value: pd['name'] ?? 'Unknown'),
                      _DetailRow(label: 'Phone', value: pd['phone'] ?? ''),
                      _DetailRow(label: 'Trade', value: pd['trade'] ?? ''),
                      _DetailRow(
                          label: 'Goodwill',
                          value: '${pd['goodwillPoints'] ?? 100} pts'),
                      if (pd['prozyId'] != null)
                        _DetailRow(label: 'Prozy ID', value: pd['prozyId']),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],

          // Description
          _SectionTitle('Description'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(description,
                style: GoogleFonts.poppins(
                    fontSize: 13, color: AppColors.grey700, height: 1.5)),
          ),
          const SizedBox(height: 16),

          // ── Admin Actions ──────────────────────────────
          _SectionTitle('Admin Actions'),
          const SizedBox(height: 10),

          // Fee + Receipt
          Row(
            children: [
              Expanded(
                child: _AdminActionButton(
                  icon: Icons.edit_rounded,
                  label: 'Set/Update Fee',
                  color: AppColors.teal,
                  onTap: widget.onSetFee,
                ),
              ),
              if (widget.data['receiptUrl'] != null &&
                  widget.data['receiptApproved'] != true) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _AdminActionButton(
                    icon: Icons.verified_rounded,
                    label: 'Approve Receipt',
                    color: AppColors.success,
                    onTap: widget.onApproveReceipt,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),

          if (isActive) ...[
            // Broadcasting-only actions
            if (status == AppConstants.statusBroadcasting) ...[
              Row(
                children: [
                  Expanded(
                    child: _AdminActionButton(
                      icon: Icons.radar_rounded,
                      label: 'Extend Radius',
                      color: AppColors.info,
                      onTap: _loading ? () {} : _extendRadius,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AdminActionButton(
                      icon: isFrozen
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      label: isFrozen ? 'Unfreeze' : 'Freeze Job',
                      color: AppColors.warning,
                      onTap: _loading ? () {} : _toggleFreeze,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],

            // Reassign (only if pro assigned)
            if (assignedTo != null) ...[
              _AdminActionButton(
                icon: Icons.swap_horiz_rounded,
                label: 'Reassign to Different Professional',
                color: AppColors.info,
                onTap: _loading ? () {} : _reassignJob,
                fullWidth: true,
              ),
              const SizedBox(height: 10),
            ],

            // Freeze for non-broadcasting jobs
            if (status != AppConstants.statusBroadcasting) ...[
              _AdminActionButton(
                icon: isFrozen ? Icons.play_arrow_rounded : Icons.pause_rounded,
                label: isFrozen ? 'Unfreeze Job' : 'Freeze / Pause Job',
                color: AppColors.warning,
                onTap: _loading ? () {} : _toggleFreeze,
                fullWidth: true,
              ),
              const SizedBox(height: 10),
            ],

            // Force complete (work in progress only)
            if (status == AppConstants.statusWorkInProgress) ...[
              _AdminActionButton(
                icon: Icons.check_circle_rounded,
                label: 'Force Complete Job',
                color: AppColors.success,
                onTap: _loading ? () {} : _forceCompleteJob,
                fullWidth: true,
              ),
              const SizedBox(height: 10),
            ],

            // Force cancel — always for active jobs
            _AdminActionButton(
              icon: Icons.cancel_rounded,
              label: 'Force Cancel Job',
              color: AppColors.error,
              onTap: _loading ? () {} : _forceCancelJob,
              fullWidth: true,
            ),
          ],

          if (_loading) ...[
            const SizedBox(height: 16),
            const Center(
              child: CircularProgressIndicator(
                  color: AppColors.teal, strokeWidth: 2),
            ),
          ],

          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ── Admin Action Button ───────────────────────────────────

class _AdminActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool fullWidth;

  const _AdminActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: fullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: GoogleFonts.poppins(
                    fontSize: 12, fontWeight: FontWeight.w600, color: color),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Media Tab ─────────────────────────────────────────────

class _MediaTab extends StatelessWidget {
  final Map<String, dynamic> data;
  const _MediaTab({required this.data});

  @override
  Widget build(BuildContext context) {
    final mediaUrls = List<String>.from(data['mediaUrls'] ?? []);
    final checkInPhotoUrl = data['checkInPhotoUrl'];
    final proofUrl = data['proofUrl'];
    final invoiceUrls = List<String>.from(data['partsInvoiceUrls'] ?? []);
    final receiptUrl = data['receiptUrl'];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (mediaUrls.isNotEmpty) ...[
            _SectionTitle('Customer Photos & Videos (${mediaUrls.length})'),
            const SizedBox(height: 8),
            _MediaGrid(urls: mediaUrls),
            const SizedBox(height: 16),
          ],
          if (receiptUrl != null) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _SectionTitle('Payment Receipt'),
                if (data['receiptApproved'] == true)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.success.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('Verified ✓',
                        style: GoogleFonts.poppins(
                            fontSize: 11, color: AppColors.success)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _MediaGrid(urls: [receiptUrl]),
            const SizedBox(height: 16),
          ],
          if (checkInPhotoUrl != null) ...[
            _SectionTitle('Professional Check-in Selfie'),
            const SizedBox(height: 8),
            _MediaGrid(urls: [checkInPhotoUrl]),
            const SizedBox(height: 16),
          ],
          if (proofUrl != null) ...[
            _SectionTitle('Proof of Work'),
            const SizedBox(height: 8),
            _MediaGrid(urls: [proofUrl]),
            const SizedBox(height: 16),
          ],
          if (invoiceUrls.isNotEmpty) ...[
            _SectionTitle('Parts Invoices (${invoiceUrls.length})'),
            const SizedBox(height: 8),
            _MediaGrid(urls: invoiceUrls),
            const SizedBox(height: 16),
          ],
          if (mediaUrls.isEmpty &&
              checkInPhotoUrl == null &&
              proofUrl == null &&
              receiptUrl == null &&
              invoiceUrls.isEmpty)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 40),
                  const Icon(Icons.photo_library_outlined,
                      color: AppColors.grey300, size: 56),
                  const SizedBox(height: 12),
                  Text('No media uploaded yet',
                      style: GoogleFonts.poppins(color: AppColors.grey500)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MediaGrid extends StatelessWidget {
  final List<String> urls;
  const _MediaGrid({required this.urls});

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: urls.map((url) {
        return GestureDetector(
          onTap: () => _showFullImage(context, url),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                color: AppColors.grey100,
                child: const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.teal, strokeWidth: 2)),
              ),
              errorWidget: (context, url, error) => Container(
                color: AppColors.grey100,
                child: const Icon(Icons.broken_image_outlined,
                    color: AppColors.grey300),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  void _showFullImage(BuildContext context, String url) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain),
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
}

// ── Financial Tab ─────────────────────────────────────────

class _FinancialTab extends StatelessWidget {
  final Map<String, dynamic> data;
  const _FinancialTab({required this.data});

  @override
  Widget build(BuildContext context) {
    final bookingFee = data['bookingFee'];
    final receiptApproved = data['receiptApproved'] ?? false;
    final quote = data['quote'];
    final tip = data['tip'];
    final rating = data['rating'];

    double total = 0;
    if (bookingFee != null) total += (bookingFee as num).toDouble();
    if (quote != null && quote['total'] != null) {
      total += (quote['total'] as num).toDouble();
    }
    if (tip != null) total += (tip as num).toDouble();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4ECDC4), Color(0xFF3BAFA7)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text('Total Job Value',
                    style: GoogleFonts.poppins(
                        fontSize: 13, color: AppColors.white.withOpacity(0.8))),
                Text('₹${total.toStringAsFixed(0)}',
                    style: GoogleFonts.poppins(
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SectionTitle('Booking Fee'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _DetailRow(
                    label: 'Amount',
                    value: bookingFee != null ? '₹$bookingFee' : 'Not set'),
                _DetailRow(
                    label: 'Status',
                    value: receiptApproved
                        ? 'Verified ✓'
                        : data['receiptUrl'] != null
                            ? 'Receipt uploaded, pending'
                            : 'Not paid'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (quote != null) ...[
            _SectionTitle('Quote Breakdown'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _DetailRow(label: 'Labor', value: '₹${quote['labor']}'),
                  _DetailRow(label: 'Parts', value: '₹${quote['parts']}'),
                  const Divider(height: 16),
                  _DetailRow(
                      label: 'Total', value: '₹${quote['total']}', bold: true),
                  if (quote['notes'] != null &&
                      quote['notes'].toString().isNotEmpty)
                    _DetailRow(label: 'Notes', value: quote['notes']),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (tip != null || rating != null) ...[
            _SectionTitle('Customer Feedback'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  if (rating != null)
                    _DetailRow(label: 'Rating', value: '⭐ $rating / 5'),
                  if (tip != null)
                    _DetailRow(label: 'Tip given', value: '₹$tip'),
                ],
              ),
            ),
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ── Job Complaints Tab ────────────────────────────────────

class _JobComplaintsTab extends StatefulWidget {
  final String jobId;
  const _JobComplaintsTab({required this.jobId});

  @override
  State<_JobComplaintsTab> createState() => _JobComplaintsTabState();
}

class _JobComplaintsTabState extends State<_JobComplaintsTab> {
  final _replyController = TextEditingController();

  Future<void> _resolve(String complaintId) async {
    await FirebaseFirestore.instance
        .collection('complaints')
        .doc(complaintId)
        .update({'status': 'resolved'});
    _showSnack('Complaint marked as resolved');
  }

  Future<void> _reply(String complaintId) async {
    final reply = _replyController.text.trim();
    if (reply.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('complaints')
        .doc(complaintId)
        .update({
      'adminReply': reply,
      'repliedAt': FieldValue.serverTimestamp(),
    });
    _replyController.clear();
    _showSnack('Reply sent');
  }

  void _showReplyDialog(String complaintId) {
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
            Text('Reply to Customer',
                style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black)),
            const SizedBox(height: 16),
            TextField(
              controller: _replyController,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              style: GoogleFonts.poppins(fontSize: 14),
              decoration: const InputDecoration(hintText: 'Type your reply...'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _reply(complaintId);
                },
                child: Text('Send Reply',
                    style: GoogleFonts.poppins(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ),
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
    _replyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('complaints')
          .where('jobId', isEqualTo: widget.jobId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_outline_rounded,
                    color: AppColors.success, size: 56),
                const SizedBox(height: 12),
                Text('No complaints for this job',
                    style: GoogleFonts.poppins(color: AppColors.grey500)),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final doc = snapshot.data!.docs[index];
            final cd = doc.data() as Map<String, dynamic>;
            final isOpen = cd['status'] == 'open';
            final adminReply = cd['adminReply'];

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isOpen
                      ? AppColors.error.withOpacity(0.3)
                      : AppColors.success.withOpacity(0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isOpen
                            ? Icons.report_rounded
                            : Icons.check_circle_rounded,
                        color: isOpen ? AppColors.error : AppColors.success,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Complaint #${doc.id.substring(0, 6)}',
                          style: GoogleFonts.poppins(
                              fontSize: 12, color: AppColors.grey500),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isOpen
                              ? AppColors.error.withOpacity(0.1)
                              : AppColors.success.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isOpen ? 'Open' : 'Resolved',
                          style: GoogleFonts.poppins(
                              fontSize: 11,
                              color:
                                  isOpen ? AppColors.error : AppColors.success,
                              fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(cd['issue'] ?? '',
                      style: GoogleFonts.poppins(
                          fontSize: 13, color: AppColors.grey700, height: 1.4)),
                  if (adminReply != null) ...[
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
                          const Icon(Icons.reply_rounded,
                              color: AppColors.teal, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(adminReply,
                                style: GoogleFonts.poppins(
                                    fontSize: 12, color: AppColors.tealDark)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (isOpen) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _resolve(doc.id),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.success),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                              minimumSize: const Size(0, 38),
                            ),
                            child: Text('Mark Resolved',
                                style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: AppColors.success,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _showReplyDialog(doc.id),
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                            minimumSize: const Size(0, 38),
                          ),
                          child: Text(
                              adminReply != null ? 'Edit Reply' : 'Reply',
                              style: GoogleFonts.poppins(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ── Shared ────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: GoogleFonts.poppins(
            fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.black));
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  const _DetailRow(
      {required this.label, required this.value, this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label,
                style: GoogleFonts.poppins(
                    fontSize: 12, color: AppColors.grey500)),
          ),
          Expanded(
            child: Text(value,
                style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    color: bold ? AppColors.teal : AppColors.black)),
          ),
        ],
      ),
    );
  }
}
