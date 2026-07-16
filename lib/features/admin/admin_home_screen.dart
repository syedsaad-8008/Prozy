import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _currentIndex,
        children: const [
          _OverviewTab(),
          _ProfessionalsTab(),
          _JobsTab(),
          _ComplaintsTab(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavItem(
                  icon: Icons.dashboard_rounded,
                  label: 'Overview',
                  active: _currentIndex == 0,
                  onTap: () => setState(() => _currentIndex = 0),
                ),
                _NavItem(
                  icon: Icons.people_rounded,
                  label: 'Pros',
                  active: _currentIndex == 1,
                  onTap: () => setState(() => _currentIndex = 1),
                ),
                _NavItem(
                  icon: Icons.work_rounded,
                  label: 'Jobs',
                  active: _currentIndex == 2,
                  onTap: () => setState(() => _currentIndex = 2),
                ),
                _NavItem(
                  icon: Icons.report_rounded,
                  label: 'Complaints',
                  active: _currentIndex == 3,
                  onTap: () => setState(() => _currentIndex = 3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Overview Tab ──────────────────────────────────────────

class _OverviewTab extends StatelessWidget {
  const _OverviewTab();

  Color _statusColor(String status) {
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
      case AppConstants.statusCancelled:
        return AppColors.error;
      default:
        return AppColors.grey500;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Admin Panel',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    Text(
                      'Prozy Dashboard',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: AppColors.grey500,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () =>
                          Navigator.pushNamed(context, '/admin_config'),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.grey100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.settings_rounded,
                          color: AppColors.grey700,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () async {
                        await FirebaseAuth.instance.signOut();
                        if (!context.mounted) return;
                        Navigator.pushReplacementNamed(
                            context, '/role_selection');
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.error.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.logout_rounded,
                          color: AppColors.error,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Stats grid
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('jobs').snapshots(),
              builder: (context, jobSnap) {
                final jobs = jobSnap.data?.docs ?? [];
                final active = jobs
                    .where((d) =>
                        (d.data() as Map)['status'] !=
                            AppConstants.statusCompleted &&
                        (d.data() as Map)['status'] !=
                            AppConstants.statusCancelled)
                    .length;
                final completed = jobs
                    .where((d) =>
                        (d.data() as Map)['status'] ==
                        AppConstants.statusCompleted)
                    .length;

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .where('role', isEqualTo: AppConstants.roleProfessional)
                      .snapshots(),
                  builder: (context, proSnap) {
                    final pros = proSnap.data?.docs ?? [];
                    final pending = pros
                        .where((d) => (d.data() as Map)['isApproved'] == false)
                        .length;
                    final approved = pros
                        .where((d) => (d.data() as Map)['isApproved'] == true)
                        .length;

                    return GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.4,
                      children: [
                        _StatCard(
                          label: 'Active Jobs',
                          value: '$active',
                          icon: Icons.work_rounded,
                          color: AppColors.teal,
                        ),
                        _StatCard(
                          label: 'Completed',
                          value: '$completed',
                          icon: Icons.check_circle_rounded,
                          color: AppColors.success,
                        ),
                        _StatCard(
                          label: 'Pending Approval',
                          value: '$pending',
                          icon: Icons.hourglass_top_rounded,
                          color: AppColors.warning,
                        ),
                        _StatCard(
                          label: 'Active Pros',
                          value: '$approved',
                          icon: Icons.people_rounded,
                          color: AppColors.info,
                        ),
                      ],
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 24),

            // Quick actions
            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.search_rounded,
                    label: 'Search User',
                    color: AppColors.info,
                    onTap: () => Navigator.pushNamed(context, '/admin_search'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.account_balance_wallet_rounded,
                    label: 'Finance',
                    color: AppColors.success,
                    onTap: () => Navigator.pushNamed(context, '/admin_finance'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.discount_rounded,
                    label: 'Promos',
                    color: AppColors.warning,
                    onTap: () => Navigator.pushNamed(context, '/admin_config'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // ── Alerts ──
            Text(
              'Alerts',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 12),
            const _AlertsSection(),
            const SizedBox(height: 24),

            // ── Pending Receipt Approvals ──
            Text(
              'Pending Receipt Approvals',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 12),

            // ✅ Fixed: query only by status, filter receiptApproved client-side
            // because receiptApproved is null (not false) on new jobs
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('jobs')
                  .where('status', isEqualTo: AppConstants.statusFeePaid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox.shrink();

                // Filter client-side: receipt uploaded but not yet approved
                final pendingDocs = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  return data['receiptUrl'] != null &&
                      data['receiptApproved'] != true;
                }).toList();

                if (pendingDocs.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.grey100),
                    ),
                    child: Center(
                      child: Text(
                        'No pending receipts',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: AppColors.grey500,
                        ),
                      ),
                    ),
                  );
                }

                return Column(
                  children: pendingDocs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return _ReceiptApprovalCard(jobId: doc.id, data: data);
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 24),

            // Recent Jobs
            Text(
              'Recent Jobs',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('jobs')
                  .orderBy('createdAt', descending: true)
                  .limit(5)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.grey100),
                    ),
                    child: Center(
                      child: Text('No jobs yet',
                          style: GoogleFonts.poppins(
                              fontSize: 13, color: AppColors.grey500)),
                    ),
                  );
                }

                return Column(
                  children: snapshot.data!.docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final status = data['status'] ?? '';
                    final title = data['title'] ?? '';
                    final category = data['category'] ?? '';

                    return GestureDetector(
                      onTap: () => Navigator.pushNamed(
                        context,
                        '/admin_job_detail',
                        arguments: doc.id,
                      ),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.grey100),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _statusColor(status).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.work_outline_rounded,
                                color: _statusColor(status),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title.isNotEmpty ? title : category,
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.black,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(category,
                                      style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          color: AppColors.grey500)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _statusColor(status).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                status.replaceAll('_', ' '),
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  color: _statusColor(status),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ── Alerts Section ────────────────────────────────────────

class _AlertsSection extends StatelessWidget {
  const _AlertsSection();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('jobs')
          .where('status', whereNotIn: [
        AppConstants.statusCompleted,
        AppConstants.statusCancelled,
      ]).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        final now = DateTime.now();
        final List<Map<String, dynamic>> alerts = [];

        for (final doc in snapshot.data!.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final status = data['status'] ?? '';
          final createdAt = data['createdAt'];

          DateTime? created;
          try {
            created = (createdAt as dynamic).toDate();
          } catch (_) {}

          if (created == null) continue;
          final age = now.difference(created);

          if (status == AppConstants.statusBroadcasting && age.inHours >= 1) {
            alerts.add({
              'jobId': doc.id,
              'title': data['title'] ?? data['category'] ?? '',
              'message': 'Broadcasting ${age.inHours}h — no professional found',
              'icon': Icons.radar_rounded,
              'color': AppColors.warning,
            });
          }

          if (status == AppConstants.statusFeePaid &&
              data['receiptApproved'] != true &&
              data['receiptUrl'] != null &&
              age.inHours >= 2) {
            alerts.add({
              'jobId': doc.id,
              'title': data['title'] ?? data['category'] ?? '',
              'message': 'Receipt waiting approval for ${age.inHours}h',
              'icon': Icons.receipt_long_rounded,
              'color': AppColors.warning,
            });
          }

          if (age.inHours >= 24) {
            alerts.add({
              'jobId': doc.id,
              'title': data['title'] ?? data['category'] ?? '',
              'message':
                  'Stuck in "${status.replaceAll('_', ' ')}" for ${age.inHours}h',
              'icon': Icons.warning_rounded,
              'color': AppColors.error,
            });
          }

          if (status == AppConstants.statusAcceptedPendingPayment &&
              data['assignedTo'] != null &&
              age.inHours >= 1) {
            alerts.add({
              'jobId': doc.id,
              'title': data['title'] ?? data['category'] ?? '',
              'message': 'Accepted ${age.inHours}h ago — payment not received',
              'icon': Icons.person_off_rounded,
              'color': AppColors.info,
            });
          }
        }

        if (alerts.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.success.withOpacity(0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    color: AppColors.success, size: 18),
                const SizedBox(width: 10),
                Text('All clear — no issues detected',
                    style: GoogleFonts.poppins(
                        fontSize: 13, color: AppColors.success)),
              ],
            ),
          );
        }

        return Column(
          children: alerts.map((alert) {
            return GestureDetector(
              onTap: () => Navigator.pushNamed(
                context,
                '/admin_job_detail',
                arguments: alert['jobId'],
              ),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (alert['color'] as Color).withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: (alert['color'] as Color).withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(alert['icon'] as IconData,
                        color: alert['color'] as Color, size: 18),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            alert['title'] as String,
                            style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.black),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            alert['message'] as String,
                            style: GoogleFonts.poppins(
                                fontSize: 11, color: alert['color'] as Color),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios_rounded,
                        size: 12, color: alert['color'] as Color),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

// ── Quick Action ──────────────────────────────────────────

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(label,
                style: GoogleFonts.poppins(
                    fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }
}

// ── Professionals Tab ─────────────────────────────────────

class _ProfessionalsTab extends StatelessWidget {
  const _ProfessionalsTab();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Text('Professionals',
                style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black)),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .where('role', isEqualTo: AppConstants.roleProfessional)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Text('No professionals yet',
                        style: GoogleFonts.poppins(color: AppColors.grey500)),
                  );
                }
                return ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: snapshot.data!.docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final doc = snapshot.data!.docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    return _ProfessionalCard(uid: doc.id, data: data);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Jobs Tab ──────────────────────────────────────────────

class _JobsTab extends StatelessWidget {
  const _JobsTab();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Text('All Jobs',
                style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black)),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('jobs')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Text('No jobs yet',
                        style: GoogleFonts.poppins(color: AppColors.grey500)),
                  );
                }
                return ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: snapshot.data!.docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final doc = snapshot.data!.docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    return _AdminJobCard(jobId: doc.id, data: data);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Complaints Tab ────────────────────────────────────────

class _ComplaintsTab extends StatefulWidget {
  const _ComplaintsTab();

  @override
  State<_ComplaintsTab> createState() => _ComplaintsTabState();
}

class _ComplaintsTabState extends State<_ComplaintsTab> {
  final _replyController = TextEditingController();

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  void _showReplyDialog(BuildContext context, String complaintId) {
    _replyController.clear();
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
              decoration: InputDecoration(
                hintText: 'Type your reply...',
                hintStyle: GoogleFonts.poppins(color: AppColors.grey300),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () async {
                  final reply = _replyController.text.trim();
                  if (reply.isNotEmpty) {
                    Navigator.pop(ctx);
                    await FirebaseFirestore.instance
                        .collection('complaints')
                        .doc(complaintId)
                        .update({
                      'adminReply': reply,
                      'repliedAt': FieldValue.serverTimestamp(),
                    });
                    _replyController.clear();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Reply sent',
                            style: GoogleFonts.poppins(fontSize: 13)),
                        backgroundColor: AppColors.success,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    );
                  }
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

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Text('Complaints',
                style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black)),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('complaints')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.inbox_rounded,
                            color: AppColors.grey300, size: 56),
                        const SizedBox(height: 12),
                        Text('No complaints',
                            style:
                                GoogleFonts.poppins(color: AppColors.grey500)),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: snapshot.data!.docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final doc = snapshot.data!.docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final isOpen = data['status'] == 'open';
                    final adminReply = data['adminReply'];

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
                                color: isOpen
                                    ? AppColors.error
                                    : AppColors.success,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Job: ${(data['jobId'] ?? '').toString().length > 8 ? (data['jobId'] ?? '').toString().substring(0, 8) : data['jobId'] ?? ''}...',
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
                                      color: isOpen
                                          ? AppColors.error
                                          : AppColors.success,
                                      fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(data['issue'] ?? '',
                              style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  color: AppColors.grey700,
                                  height: 1.4)),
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
                                            fontSize: 12,
                                            color: AppColors.teal)),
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
                                    onPressed: () async {
                                      await FirebaseFirestore.instance
                                          .collection('complaints')
                                          .doc(doc.id)
                                          .update({'status': 'resolved'});
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                        content: Text('Complaint resolved',
                                            style: GoogleFonts.poppins(
                                                fontSize: 13)),
                                        backgroundColor: AppColors.success,
                                        behavior: SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                      ));
                                    },
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                          color: AppColors.success),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                      minimumSize: const Size(0, 38),
                                    ),
                                    child: Text('Resolve',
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
                                  onPressed: () =>
                                      _showReplyDialog(context, doc.id),
                                  style: ElevatedButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8)),
                                    minimumSize: const Size(0, 38),
                                  ),
                                  child: Text(
                                      adminReply != null
                                          ? 'Edit Reply'
                                          : 'Reply',
                                      style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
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
            ),
          ),
        ],
      ),
    );
  }
}

// ── Receipt Approval Card ─────────────────────────────────

class _ReceiptApprovalCard extends StatelessWidget {
  final String jobId;
  final Map<String, dynamic> data;

  const _ReceiptApprovalCard({required this.jobId, required this.data});

  Future<void> _approve(BuildContext context) async {
    try {
      final batch = FirebaseFirestore.instance.batch();
      final jobRef = FirebaseFirestore.instance.collection('jobs').doc(jobId);
      final customerRef = FirebaseFirestore.instance
          .collection('users')
          .doc(data['customerId'])
          .collection('requestedJobs')
          .doc(jobId);
      batch.update(jobRef, {'receiptApproved': true});
      batch.update(customerRef, {'receiptApproved': true});
      await batch.commit();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text('Receipt approved!', style: GoogleFonts.poppins(fontSize: 13)),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Failed. Try again.',
            style: GoogleFonts.poppins(fontSize: 13)),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () =>
          Navigator.pushNamed(context, '/admin_job_detail', arguments: jobId),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.warning.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.receipt_long_rounded,
                    color: AppColors.warning, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(data['title'] ?? 'Job',
                      style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.black)),
                ),
                if (data['bookingFee'] != null)
                  Text('₹${data['bookingFee']}',
                      style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.teal)),
              ],
            ),
            const SizedBox(height: 8),
            Text('Customer ID: ${data['customerId'] ?? ''}',
                style: GoogleFonts.poppins(
                    fontSize: 11, color: AppColors.grey500)),
            if (data['receiptUrl'] != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.image_outlined,
                      size: 14, color: AppColors.teal),
                  const SizedBox(width: 4),
                  Text('Receipt uploaded',
                      style: GoogleFonts.poppins(
                          fontSize: 12, color: AppColors.teal)),
                ],
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: ElevatedButton(
                onPressed: () => _approve(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: Text('Approve Receipt',
                    style: GoogleFonts.poppins(
                        fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Professional Card ─────────────────────────────────────

class _ProfessionalCard extends StatefulWidget {
  final String uid;
  final Map<String, dynamic> data;

  const _ProfessionalCard({required this.uid, required this.data});

  @override
  State<_ProfessionalCard> createState() => _ProfessionalCardState();
}

class _ProfessionalCardState extends State<_ProfessionalCard> {
  String? _selectedTrade;
  bool _loading = false;

  Future<void> _approve() async {
    if (_selectedTrade == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Select a trade first',
            style: GoogleFonts.poppins(fontSize: 13)),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    setState(() => _loading = true);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.uid)
          .update({
        'isApproved': true,
        'trade': _selectedTrade,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Professional approved!',
            style: GoogleFonts.poppins(fontSize: 13)),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    } catch (e) {
      if (!mounted) return;
    }
    setState(() => _loading = false);
  }

  Future<void> _revoke() async {
    setState(() => _loading = true);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.uid)
          .update({'isApproved': false, 'isActive': false});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text('Access revoked.', style: GoogleFonts.poppins(fontSize: 13)),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    } catch (e) {
      if (!mounted) return;
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.data['name'] ?? 'Unknown';
    final phone = widget.data['phone'] ?? '';
    final isApproved = widget.data['isApproved'] ?? false;
    final trade = widget.data['trade'];
    final points = widget.data['goodwillPoints'] ?? 100;

    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, '/admin_pro_detail',
          arguments: widget.uid),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isApproved
                ? AppColors.success.withOpacity(0.3)
                : AppColors.warning.withOpacity(0.3),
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
                    color: isApproved
                        ? AppColors.success.withOpacity(0.1)
                        : AppColors.warning.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: isApproved
                              ? AppColors.success
                              : AppColors.warning),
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
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.black)),
                      Text(phone,
                          style: GoogleFonts.poppins(
                              fontSize: 12, color: AppColors.grey500)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isApproved
                            ? AppColors.success.withOpacity(0.1)
                            : AppColors.warning.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(isApproved ? 'Approved' : 'Pending',
                          style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: isApproved
                                  ? AppColors.success
                                  : AppColors.warning)),
                    ),
                    const SizedBox(height: 4),
                    Text('$points pts',
                        style: GoogleFonts.poppins(
                            fontSize: 11, color: AppColors.grey500)),
                  ],
                ),
              ],
            ),
            if (trade != null) ...[
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.tealLight,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  trade.toString()[0].toUpperCase() +
                      trade.toString().substring(1),
                  style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.teal,
                      fontWeight: FontWeight.w500),
                ),
              ),
            ],
            if (widget.data['idUrl'] != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.badge_outlined,
                      size: 14, color: AppColors.grey500),
                  const SizedBox(width: 4),
                  Text('ID document uploaded',
                      style: GoogleFonts.poppins(
                          fontSize: 12, color: AppColors.grey500)),
                ],
              ),
            ],
            if (!isApproved) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedTrade,
                decoration: InputDecoration(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.grey100),
                  ),
                  hintText: 'Assign trade',
                  hintStyle: GoogleFonts.poppins(
                      fontSize: 13, color: AppColors.grey300),
                ),
                items: AppConstants.categories
                    .map((cat) => DropdownMenuItem(
                          value: cat['id'],
                          child: Text(cat['label']!,
                              style: GoogleFonts.poppins(fontSize: 13)),
                        ))
                    .toList(),
                onChanged: (val) => setState(() => _selectedTrade = val),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: ElevatedButton(
                  onPressed: _loading ? null : _approve,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.white))
                      : Text('Approve & Assign Trade',
                          style: GoogleFonts.poppins(
                              fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
            if (isApproved) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: OutlinedButton(
                  onPressed: _loading ? null : _revoke,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text('Revoke Access',
                      style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.error)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Admin Job Card ────────────────────────────────────────

class _AdminJobCard extends StatefulWidget {
  final String jobId;
  final Map<String, dynamic> data;

  const _AdminJobCard({required this.jobId, required this.data});

  @override
  State<_AdminJobCard> createState() => _AdminJobCardState();
}

class _AdminJobCardState extends State<_AdminJobCard> {
  final _feeController = TextEditingController();
  bool _showFeeField = false;
  bool _loading = false;

  Future<void> _setFee() async {
    final fee = double.tryParse(_feeController.text);
    if (fee == null || fee <= 0) return;
    setState(() => _loading = true);
    try {
      final batch = FirebaseFirestore.instance.batch();
      final jobRef =
          FirebaseFirestore.instance.collection('jobs').doc(widget.jobId);
      final customerRef = FirebaseFirestore.instance
          .collection('users')
          .doc(widget.data['customerId'])
          .collection('requestedJobs')
          .doc(widget.jobId);
      batch.update(jobRef, {'bookingFee': fee});
      batch.update(customerRef, {'bookingFee': fee});
      await batch.commit();
      if (!mounted) return;
      setState(() {
        _showFeeField = false;
        _loading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Fee set to ₹${fee.toStringAsFixed(0)}',
            style: GoogleFonts.poppins(fontSize: 13)),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Color _statusColor(String status) {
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
      case AppConstants.statusCancelled:
        return AppColors.error;
      default:
        return AppColors.grey500;
    }
  }

  @override
  void dispose() {
    _feeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.data['status'] ?? '';
    final title = widget.data['title'] ?? '';
    final category = widget.data['category'] ?? '';
    final bookingFee = widget.data['bookingFee'];
    final isActive = status != AppConstants.statusCompleted &&
        status != AppConstants.statusCancelled;

    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, '/admin_job_detail',
          arguments: widget.jobId),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.grey100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title.isNotEmpty ? title : category,
                    style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _statusColor(status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    status.replaceAll('_', ' '),
                    style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: _statusColor(status),
                        fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('Category: $category',
                style: GoogleFonts.poppins(
                    fontSize: 12, color: AppColors.grey500)),
            if (bookingFee != null) ...[
              const SizedBox(height: 4),
              Text('Booking fee: ₹$bookingFee',
                  style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.teal,
                      fontWeight: FontWeight.w500)),
            ],
            if (status == AppConstants.statusBroadcasting ||
                status == AppConstants.statusAcceptedPendingPayment) ...[
              const SizedBox(height: 10),
              if (_showFeeField) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _feeController,
                        keyboardType: TextInputType.number,
                        style: GoogleFonts.poppins(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Enter fee amount',
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide:
                                const BorderSide(color: AppColors.grey100),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _loading ? null : _setFee,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.teal,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: AppColors.white))
                          : Text('Set',
                              style: GoogleFonts.poppins(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ] else ...[
                GestureDetector(
                  onTap: () => setState(() => _showFeeField = true),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.tealLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.edit_rounded,
                            size: 14, color: AppColors.teal),
                        const SizedBox(width: 6),
                        Text(
                          bookingFee != null ? 'Update Fee' : 'Set Booking Fee',
                          style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.teal,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
            if (isActive) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _QuickJobAction(
                      label: 'View & Cancel',
                      icon: Icons.cancel_rounded,
                      color: AppColors.error,
                      onTap: () => Navigator.pushNamed(
                          context, '/admin_job_detail',
                          arguments: widget.jobId),
                    ),
                    if (widget.data['assignedTo'] != null) ...[
                      const SizedBox(width: 8),
                      _QuickJobAction(
                        label: 'Reassign',
                        icon: Icons.swap_horiz_rounded,
                        color: AppColors.info,
                        onTap: () => Navigator.pushNamed(
                            context, '/admin_job_detail',
                            arguments: widget.jobId),
                      ),
                    ],
                    if (status == AppConstants.statusBroadcasting) ...[
                      const SizedBox(width: 8),
                      _QuickJobAction(
                        label: 'Extend Radius',
                        icon: Icons.radar_rounded,
                        color: AppColors.teal,
                        onTap: () => Navigator.pushNamed(
                            context, '/admin_job_detail',
                            arguments: widget.jobId),
                      ),
                    ],
                    if (status == AppConstants.statusWorkInProgress) ...[
                      const SizedBox(width: 8),
                      _QuickJobAction(
                        label: 'Force Complete',
                        icon: Icons.check_circle_rounded,
                        color: AppColors.success,
                        onTap: () => Navigator.pushNamed(
                            context, '/admin_job_detail',
                            arguments: widget.jobId),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Quick Job Action Chip ─────────────────────────────────

class _QuickJobAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _QuickJobAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 13),
            const SizedBox(width: 4),
            Text(label,
                style: GoogleFonts.poppins(
                    fontSize: 11, color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

// ── Stat Card ─────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 24),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black)),
              Text(label,
                  style: GoogleFonts.poppins(
                      fontSize: 12, color: AppColors.grey500)),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Nav Item ──────────────────────────────────────────────

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: active ? AppColors.black : AppColors.grey300,
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: active ? AppColors.black : AppColors.grey300,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
