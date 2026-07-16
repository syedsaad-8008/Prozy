import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

class AdminFinanceScreen extends StatefulWidget {
  const AdminFinanceScreen({super.key});

  @override
  State<AdminFinanceScreen> createState() => _AdminFinanceScreenState();
}

class _AdminFinanceScreenState extends State<AdminFinanceScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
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
        title: const Text('Finance'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.teal,
          unselectedLabelColor: AppColors.grey500,
          indicatorColor: AppColors.teal,
          labelStyle:
              GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Payouts'),
            Tab(text: 'Refunds'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _FinanceOverviewTab(),
          _PayoutsTab(),
          _RefundsTab(),
        ],
      ),
    );
  }
}

// ── Finance Overview Tab ──────────────────────────────────

class _FinanceOverviewTab extends StatelessWidget {
  const _FinanceOverviewTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('jobs')
          .where('status', isEqualTo: AppConstants.statusCompleted)
          .snapshots(),
      builder: (context, snapshot) {
        final jobs = snapshot.data?.docs ?? [];

        // Calculate totals
        double totalBookingFees = 0;
        double totalQuoteRevenue = 0;
        double totalTips = 0;
        double totalCommission = 0;
        double totalRefunded = 0;
        int totalJobs = jobs.length;

        for (final doc in jobs) {
          final data = doc.data() as Map<String, dynamic>;
          final bookingFee = (data['bookingFee'] as num?)?.toDouble() ?? 0;
          final quote = data['quote'] as Map<String, dynamic>?;
          final quoteTotal = (quote?['total'] as num?)?.toDouble() ?? 0;
          final tip = (data['tip'] as num?)?.toDouble() ?? 0;
          final commission =
              (data['commissionAmount'] as num?)?.toDouble() ?? 0;
          final refunded = data['refunded'] == true
              ? (data['refundAmount'] as num?)?.toDouble() ?? 0
              : 0.0;

          totalBookingFees += bookingFee;
          totalQuoteRevenue += quoteTotal;
          totalTips += tip;
          totalCommission += commission;
          totalRefunded += refunded;
        }

        final totalRevenue = totalBookingFees + totalCommission;
        final grossJobValue = totalBookingFees + totalQuoteRevenue + totalTips;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Total revenue hero card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4ECDC4), Color(0xFF2E9E96)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Platform Revenue',
                      style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: AppColors.white.withOpacity(0.8)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₹${totalRevenue.toStringAsFixed(0)}',
                      style: GoogleFonts.poppins(
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _HeroStat(label: 'Jobs', value: '$totalJobs'),
                        const SizedBox(width: 24),
                        _HeroStat(
                            label: 'Gross Value',
                            value: '₹${grossJobValue.toStringAsFixed(0)}'),
                        const SizedBox(width: 24),
                        _HeroStat(
                            label: 'Refunded',
                            value: '₹${totalRefunded.toStringAsFixed(0)}'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Breakdown cards
              Row(
                children: [
                  Expanded(
                    child: _BreakdownCard(
                      label: 'Booking Fees',
                      value: '₹${totalBookingFees.toStringAsFixed(0)}',
                      icon: Icons.receipt_rounded,
                      color: AppColors.teal,
                      subtitle: 'From ${jobs.length} jobs',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _BreakdownCard(
                      label: 'Commission',
                      value: '₹${totalCommission.toStringAsFixed(0)}',
                      icon: Icons.percent_rounded,
                      color: AppColors.info,
                      subtitle: 'Platform cut',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _BreakdownCard(
                      label: 'Quote Revenue',
                      value: '₹${totalQuoteRevenue.toStringAsFixed(0)}',
                      icon: Icons.request_quote_rounded,
                      color: AppColors.success,
                      subtitle: 'Pro earnings',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _BreakdownCard(
                      label: 'Tips',
                      value: '₹${totalTips.toStringAsFixed(0)}',
                      icon: Icons.favorite_rounded,
                      color: AppColors.warning,
                      subtitle: 'Customer tips',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Revenue by category
              Text(
                'Revenue by Category',
                style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black),
              ),
              const SizedBox(height: 12),
              ...AppConstants.categories.map((cat) {
                final catJobs = jobs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  return data['category'] == cat['id'];
                }).toList();

                double catRevenue = 0;
                for (final doc in catJobs) {
                  final data = doc.data() as Map<String, dynamic>;
                  catRevenue += (data['bookingFee'] as num?)?.toDouble() ?? 0;
                  final quote = data['quote'] as Map<String, dynamic>?;
                  catRevenue += (quote?['total'] as num?)?.toDouble() ?? 0;
                }

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.grey100),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.teal.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.build_rounded,
                            color: AppColors.teal, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(cat['label']!,
                                style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.black)),
                            Text(
                                '${catJobs.length} completed job${catJobs.length != 1 ? 's' : ''}',
                                style: GoogleFonts.poppins(
                                    fontSize: 11, color: AppColors.grey500)),
                          ],
                        ),
                      ),
                      Text(
                        '₹${catRevenue.toStringAsFixed(0)}',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.teal,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 32),
            ],
          ),
        );
      },
    );
  }
}

// ── Payouts Tab ───────────────────────────────────────────

class _PayoutsTab extends StatelessWidget {
  const _PayoutsTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('jobs')
          .where('status', isEqualTo: AppConstants.statusCompleted)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    color: AppColors.grey300, size: 56),
                const SizedBox(height: 12),
                Text('No completed jobs yet',
                    style: GoogleFonts.poppins(color: AppColors.grey500)),
              ],
            ),
          );
        }

        // Group by professional
        final Map<String, List<QueryDocumentSnapshot>> byPro = {};
        for (final doc in snapshot.data!.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final proId = data['assignedTo'] as String?;
          if (proId == null) continue;
          byPro.putIfAbsent(proId, () => []).add(doc);
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: byPro.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final proId = byPro.keys.elementAt(index);
            final proJobs = byPro[proId]!;

            double totalEarned = 0;
            double totalPaid = 0;
            for (final doc in proJobs) {
              final data = doc.data() as Map<String, dynamic>;
              final quote = data['quote'] as Map<String, dynamic>?;
              final earned = (quote?['total'] as num?)?.toDouble() ?? 0;
              totalEarned += earned;
              if (data['payoutDone'] == true) {
                totalPaid += earned;
              }
            }
            final pending = totalEarned - totalPaid;

            return FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('users')
                  .doc(proId)
                  .get(),
              builder: (context, proSnap) {
                final proData =
                    proSnap.data?.data() as Map<String, dynamic>? ?? {};
                final name = proData['name'] ?? 'Unknown';
                final phone = proData['phone'] ?? '';
                final trade = proData['trade'] ?? '';

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: pending > 0
                          ? AppColors.warning.withOpacity(0.3)
                          : AppColors.success.withOpacity(0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.teal.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                name.isNotEmpty ? name[0].toUpperCase() : '?',
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.teal,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name,
                                    style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.black)),
                                Text(
                                    '$phone • ${trade.isNotEmpty ? trade[0].toUpperCase() + trade.substring(1) : ''}',
                                    style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        color: AppColors.grey500)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${proJobs.length} job${proJobs.length != 1 ? 's' : ''}',
                                style: GoogleFonts.poppins(
                                    fontSize: 11, color: AppColors.grey500),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _PayoutStat(
                                label: 'Total Earned',
                                value: '₹${totalEarned.toStringAsFixed(0)}',
                                color: AppColors.black,
                              ),
                            ),
                            Expanded(
                              child: _PayoutStat(
                                label: 'Paid Out',
                                value: '₹${totalPaid.toStringAsFixed(0)}',
                                color: AppColors.success,
                              ),
                            ),
                            Expanded(
                              child: _PayoutStat(
                                label: 'Pending',
                                value: '₹${pending.toStringAsFixed(0)}',
                                color: pending > 0
                                    ? AppColors.warning
                                    : AppColors.success,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (pending > 0) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 42,
                          child: ElevatedButton(
                            onPressed: () => _showPayoutDialog(
                                context, proId, name, pending, proJobs),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            child: Text(
                              'Mark ₹${pending.toStringAsFixed(0)} as Paid',
                              style: GoogleFonts.poppins(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle_rounded,
                                  color: AppColors.success, size: 16),
                              const SizedBox(width: 6),
                              Text('All payouts complete',
                                  style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: AppColors.success,
                                      fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _showPayoutDialog(
    BuildContext context,
    String proId,
    String proName,
    double amount,
    List<QueryDocumentSnapshot> jobs,
  ) {
    final notesCtrl = TextEditingController();
    showModalBottomSheet(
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
            Text('Confirm Payout',
                style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black)),
            const SizedBox(height: 8),
            Text(
              'Mark ₹${amount.toStringAsFixed(0)} as paid to $proName?',
              style:
                  GoogleFonts.poppins(fontSize: 13, color: AppColors.grey700),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: notesCtrl,
              style: GoogleFonts.poppins(fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Notes (e.g. UPI transfer ref #123)',
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  final batch = FirebaseFirestore.instance.batch();
                  for (final doc in jobs) {
                    final data = doc.data() as Map<String, dynamic>;
                    if (data['payoutDone'] != true) {
                      batch.update(doc.reference, {
                        'payoutDone': true,
                        'payoutNote': notesCtrl.text.trim(),
                        'payoutAt': FieldValue.serverTimestamp(),
                      });
                    }
                  }

                  // Log payout transaction
                  batch.set(
                    FirebaseFirestore.instance.collection('transactions').doc(),
                    {
                      'type': 'payout',
                      'proId': proId,
                      'proName': proName,
                      'amount': amount,
                      'notes': notesCtrl.text.trim(),
                      'createdAt': FieldValue.serverTimestamp(),
                    },
                  );

                  await batch.commit();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          'Payout of ₹${amount.toStringAsFixed(0)} marked!',
                          style: GoogleFonts.poppins(fontSize: 13)),
                      backgroundColor: AppColors.success,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('Confirm Payout',
                    style: GoogleFonts.poppins(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Refunds Tab ───────────────────────────────────────────

class _RefundsTab extends StatefulWidget {
  const _RefundsTab();

  @override
  State<_RefundsTab> createState() => _RefundsTabState();
}

class _RefundsTabState extends State<_RefundsTab> {
  void _showIssueRefundDialog(
      BuildContext context, String jobId, Map<String, dynamic> data) {
    final amountCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    String refundType = 'partial';

    final bookingFee = (data['bookingFee'] as num?)?.toDouble() ?? 0;
    final quote = data['quote'] as Map<String, dynamic>?;
    final quoteTotal = (quote?['total'] as num?)?.toDouble() ?? 0;
    final totalPaid = bookingFee + quoteTotal;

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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Issue Refund',
                    style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black)),
                const SizedBox(height: 4),
                Text(
                  'Job: ${data['title'] ?? data['category'] ?? ''}  •  Total paid: ₹${totalPaid.toStringAsFixed(0)}',
                  style: GoogleFonts.poppins(
                      fontSize: 12, color: AppColors.grey500),
                ),
                const SizedBox(height: 16),

                // Refund type
                Text('Refund Type',
                    style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.grey700)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _RefundTypeChip(
                      label: 'Partial',
                      value: 'partial',
                      selected: refundType,
                      onTap: () => setSheet(() => refundType = 'partial'),
                    ),
                    const SizedBox(width: 8),
                    _RefundTypeChip(
                      label: 'Full Refund',
                      value: 'full',
                      selected: refundType,
                      onTap: () {
                        setSheet(() {
                          refundType = 'full';
                          amountCtrl.text = totalPaid.toStringAsFixed(0);
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _RefundTypeChip(
                      label: 'Fee Only',
                      value: 'fee_only',
                      selected: refundType,
                      onTap: () {
                        setSheet(() {
                          refundType = 'fee_only';
                          amountCtrl.text = bookingFee.toStringAsFixed(0);
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Amount
                Text('Refund Amount (₹)',
                    style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.grey700)),
                const SizedBox(height: 6),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  style: GoogleFonts.poppins(fontSize: 14),
                  enabled: refundType == 'partial',
                  decoration: InputDecoration(
                    hintText: 'Enter amount',
                    prefixText: '₹',
                    prefixStyle: GoogleFonts.poppins(
                        fontSize: 14, color: AppColors.grey500),
                  ),
                ),
                const SizedBox(height: 14),

                // Reason
                Text('Reason',
                    style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.grey700)),
                const SizedBox(height: 6),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  style: GoogleFonts.poppins(fontSize: 14),
                  decoration: const InputDecoration(
                    hintText: 'Reason for refund (shown to customer)...',
                  ),
                ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () async {
                      final amount = double.tryParse(amountCtrl.text) ?? 0;
                      if (amount <= 0 || reasonCtrl.text.trim().isEmpty) {
                        return;
                      }

                      Navigator.pop(ctx);

                      final batch = FirebaseFirestore.instance.batch();
                      final jobRef = FirebaseFirestore.instance
                          .collection('jobs')
                          .doc(jobId);
                      final customerRef = FirebaseFirestore.instance
                          .collection('users')
                          .doc(data['customerId'])
                          .collection('requestedJobs')
                          .doc(jobId);

                      final refundData = {
                        'refunded': true,
                        'refundAmount': amount,
                        'refundType': refundType,
                        'refundReason': reasonCtrl.text.trim(),
                        'refundedAt': FieldValue.serverTimestamp(),
                      };

                      batch.update(jobRef, refundData);
                      batch.update(customerRef, refundData);

                      // Log transaction
                      batch.set(
                        FirebaseFirestore.instance
                            .collection('transactions')
                            .doc(),
                        {
                          'type': 'refund',
                          'jobId': jobId,
                          'customerId': data['customerId'],
                          'amount': amount,
                          'refundType': refundType,
                          'reason': reasonCtrl.text.trim(),
                          'createdAt': FieldValue.serverTimestamp(),
                        },
                      );

                      await batch.commit();

                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(
                            'Refund of ₹${amount.toStringAsFixed(0)} issued!',
                            style: GoogleFonts.poppins(fontSize: 13)),
                        backgroundColor: AppColors.success,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ));
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.error,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text('Issue Refund',
                        style: GoogleFonts.poppins(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('jobs')
          .where('status', isEqualTo: AppConstants.statusCompleted)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.money_off_rounded,
                    color: AppColors.grey300, size: 56),
                const SizedBox(height: 12),
                Text('No completed jobs',
                    style: GoogleFonts.poppins(color: AppColors.grey500)),
              ],
            ),
          );
        }

        final docs = snapshot.data!.docs;

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            final isRefunded = data['refunded'] == true;
            final refundAmount =
                (data['refundAmount'] as num?)?.toDouble() ?? 0;
            final bookingFee = (data['bookingFee'] as num?)?.toDouble() ?? 0;
            final quote = data['quote'] as Map<String, dynamic>?;
            final quoteTotal = (quote?['total'] as num?)?.toDouble() ?? 0;
            final totalPaid = bookingFee + quoteTotal;

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isRefunded
                      ? AppColors.error.withOpacity(0.3)
                      : AppColors.grey100,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          data['title'] ?? data['category'] ?? '',
                          style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.black),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isRefunded)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.error.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Refunded ₹${refundAmount.toStringAsFixed(0)}',
                            style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: AppColors.error,
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Customer paid: ₹${totalPaid.toStringAsFixed(0)}  •  Booking: ₹${bookingFee.toStringAsFixed(0)}  •  Quote: ₹${quoteTotal.toStringAsFixed(0)}',
                    style: GoogleFonts.poppins(
                        fontSize: 11, color: AppColors.grey500),
                  ),
                  if (isRefunded && data['refundReason'] != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.error.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Reason: ${data['refundReason']}',
                        style: GoogleFonts.poppins(
                            fontSize: 11, color: AppColors.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (!isRefunded)
                    SizedBox(
                      width: double.infinity,
                      height: 38,
                      child: OutlinedButton(
                        onPressed: () =>
                            _showIssueRefundDialog(context, doc.id, data),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.error),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        child: Text('Issue Refund',
                            style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: AppColors.error,
                                fontWeight: FontWeight.w600)),
                      ),
                    )
                  else
                    Row(
                      children: [
                        const Icon(Icons.check_circle_rounded,
                            color: AppColors.error, size: 14),
                        const SizedBox(width: 6),
                        Text(
                          'Refund issued • ${data['refundType'] ?? 'partial'}',
                          style: GoogleFonts.poppins(
                              fontSize: 11, color: AppColors.error),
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

// ── Shared Widgets ────────────────────────────────────────

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;
  const _HeroStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.white)),
        Text(label,
            style: GoogleFonts.poppins(
                fontSize: 11, color: AppColors.white.withOpacity(0.7))),
      ],
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String subtitle;

  const _BreakdownCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(value,
              style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black)),
          Text(label,
              style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.black)),
          Text(subtitle,
              style:
                  GoogleFonts.poppins(fontSize: 11, color: AppColors.grey500)),
        ],
      ),
    );
  }
}

class _PayoutStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _PayoutStat(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: GoogleFonts.poppins(
                fontSize: 15, fontWeight: FontWeight.w700, color: color)),
        Text(label,
            style: GoogleFonts.poppins(fontSize: 10, color: AppColors.grey500)),
      ],
    );
  }
}

class _RefundTypeChip extends StatelessWidget {
  final String label;
  final String value;
  final String selected;
  final VoidCallback onTap;

  const _RefundTypeChip({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = selected == value;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.error : AppColors.grey100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label,
            style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isSelected ? AppColors.white : AppColors.grey700)),
      ),
    );
  }
}
