import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

class AdminProfessionalDetailScreen extends StatefulWidget {
  const AdminProfessionalDetailScreen({super.key});

  @override
  State<AdminProfessionalDetailScreen> createState() =>
      _AdminProfessionalDetailScreenState();
}

class _AdminProfessionalDetailScreenState
    extends State<AdminProfessionalDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late String _uid;
  bool _uidLoaded = false;
  bool _loading = false;
  String? _selectedTrade;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_uidLoaded) {
      _uid = ModalRoute.of(context)?.settings.arguments as String;
      _uidLoaded = true;
    }
  }

  Future<void> _approve(String trade) async {
    setState(() => _loading = true);
    await FirebaseFirestore.instance.collection('users').doc(_uid).update({
      'isApproved': true,
      'trade': trade,
    });
    setState(() => _loading = false);
    _showSnack('Professional approved as $trade');
  }

  Future<void> _revoke() async {
    setState(() => _loading = true);
    await FirebaseFirestore.instance.collection('users').doc(_uid).update({
      'isApproved': false,
      'isActive': false,
    });
    setState(() => _loading = false);
    _showSnack('Access revoked');
  }

  Future<void> _changeTrade(String trade) async {
    setState(() => _loading = true);
    await FirebaseFirestore.instance.collection('users').doc(_uid).update({
      'trade': trade,
    });
    setState(() => _loading = false);
    _showSnack('Trade updated to $trade');
  }

  Future<void> _adjustGoodwill(int points, String reason) async {
    await FirebaseFirestore.instance.collection('users').doc(_uid).update({
      'goodwillPoints': FieldValue.increment(points),
      'goodwillHistory': FieldValue.arrayUnion([
        {
          'type': points > 0 ? 'addition' : 'deduction',
          'points': points.abs(),
          'reason': reason,
          'timestamp': DateTime.now().toIso8601String(),
          'by': 'admin',
        }
      ]),
    });
    _showSnack(
        '${points > 0 ? '+' : ''}$points points ${points > 0 ? 'added' : 'deducted'}');
  }

  void _showGoodwillDialog(bool isAdd) {
    final controller = TextEditingController();
    final reasonController = TextEditingController();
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
            Text(
              isAdd ? 'Add Goodwill Points' : 'Deduct Goodwill Points',
              style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              style: GoogleFonts.poppins(fontSize: 14),
              decoration: const InputDecoration(hintText: 'Points'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              style: GoogleFonts.poppins(fontSize: 14),
              decoration: const InputDecoration(hintText: 'Reason'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  final pts = int.tryParse(controller.text) ?? 0;
                  if (pts > 0) {
                    Navigator.pop(context);
                    _adjustGoodwill(isAdd ? pts : -pts, reasonController.text);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: isAdd ? AppColors.success : AppColors.error,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  isAdd ? 'Add Points' : 'Deduct Points',
                  style: GoogleFonts.poppins(
                      fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTradeDialog(Map<String, dynamic> data) {
    String? selected = data['trade'];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Assign Trade',
                style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black),
              ),
              const SizedBox(height: 16),
              ...AppConstants.categories.map((cat) => RadioListTile<String>(
                    value: cat['id']!,
                    groupValue: selected,
                    onChanged: (val) => setSheetState(() => selected = val),
                    title: Text(cat['label']!,
                        style: GoogleFonts.poppins(fontSize: 14)),
                    activeColor: AppColors.teal,
                  )),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    if (selected != null) {
                      Navigator.pop(context);
                      _changeTrade(selected!);
                    }
                  },
                  child: Text('Save',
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
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Professional Details'),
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
            Tab(text: 'Profile'),
            Tab(text: 'Jobs'),
            Tab(text: 'Goodwill'),
          ],
        ),
      ),
      body: !_uidLoaded
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.teal))
          : StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(_uid)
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
                    // ── Profile Tab ──
                    _ProfileTab(
                      uid: _uid,
                      data: data,
                      loading: _loading,
                      onApprove: _approve,
                      onRevoke: _revoke,
                      onChangeTrade: () => _showTradeDialog(data),
                      onAddPoints: () => _showGoodwillDialog(true),
                      onDeductPoints: () => _showGoodwillDialog(false),
                    ),

                    // ── Jobs Tab ──
                    _ProJobsTab(uid: _uid),

                    // ── Goodwill Tab ──
                    _GoodwillTab(data: data),
                  ],
                );
              },
            ),
    );
  }
}

// ── Profile Tab ───────────────────────────────────────────

class _ProfileTab extends StatelessWidget {
  final String uid;
  final Map<String, dynamic> data;
  final bool loading;
  final Function(String) onApprove;
  final VoidCallback onRevoke;
  final VoidCallback onChangeTrade;
  final VoidCallback onAddPoints;
  final VoidCallback onDeductPoints;

  const _ProfileTab({
    required this.uid,
    required this.data,
    required this.loading,
    required this.onApprove,
    required this.onRevoke,
    required this.onChangeTrade,
    required this.onAddPoints,
    required this.onDeductPoints,
  });

  @override
  Widget build(BuildContext context) {
    final name = data['name'] ?? 'Unknown';
    final phone = data['phone'] ?? '';
    final trade = data['trade'];
    final isApproved = data['isApproved'] ?? false;
    final isActive = data['isActive'] ?? false;
    final points = data['goodwillPoints'] ?? 100;
    final idUrl = data['idUrl'];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Profile header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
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
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: isApproved
                                ? AppColors.success
                                : AppColors.warning,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.black)),
                          Text(phone,
                              style: GoogleFonts.poppins(
                                  fontSize: 13, color: AppColors.grey500)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _Badge(
                                label: isApproved ? 'Approved' : 'Pending',
                                color: isApproved
                                    ? AppColors.success
                                    : AppColors.warning,
                              ),
                              const SizedBox(width: 6),
                              if (isApproved)
                                _Badge(
                                  label: isActive ? 'Online' : 'Offline',
                                  color: isActive
                                      ? AppColors.success
                                      : AppColors.grey300,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _InfoTile(
                        icon: Icons.build_outlined,
                        label: 'Trade',
                        value: trade != null
                            ? trade.toString()[0].toUpperCase() +
                                trade.toString().substring(1)
                            : 'Not assigned',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _InfoTile(
                        icon: Icons.favorite_outlined,
                        label: 'Goodwill',
                        value: '$points pts',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ID Document
          if (idUrl != null) ...[
            Text('ID Document',
                style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black)),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: idUrl,
                width: double.infinity,
                height: 180,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  height: 180,
                  color: AppColors.grey100,
                  child: const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.teal, strokeWidth: 2)),
                ),
                errorWidget: (context, url, error) => Container(
                  height: 180,
                  color: AppColors.grey100,
                  child: const Icon(Icons.broken_image_outlined,
                      color: AppColors.grey300, size: 40),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Actions
          Text('Admin Actions',
              style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black)),
          const SizedBox(height: 12),

          // Change trade
          _ActionButton(
            icon: Icons.swap_horiz_rounded,
            label: 'Change Assigned Trade',
            color: AppColors.info,
            onTap: onChangeTrade,
          ),
          const SizedBox(height: 10),

          // Goodwill
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.add_circle_outline_rounded,
                  label: 'Add Points',
                  color: AppColors.success,
                  onTap: onAddPoints,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  icon: Icons.remove_circle_outline_rounded,
                  label: 'Deduct Points',
                  color: AppColors.warning,
                  onTap: onDeductPoints,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Approve / Revoke
          if (!isApproved) ...[
            ...AppConstants.categories.map((cat) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ActionButton(
                    icon: Icons.check_circle_outline_rounded,
                    label: 'Approve as ${cat['label']}',
                    color: AppColors.success,
                    onTap: () => onApprove(cat['id']!),
                  ),
                )),
          ] else ...[
            _ActionButton(
              icon: Icons.block_rounded,
              label: 'Revoke Access',
              color: AppColors.error,
              onTap: onRevoke,
            ),
          ],

          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ── Pro Jobs Tab ──────────────────────────────────────────

class _ProJobsTab extends StatelessWidget {
  final String uid;
  const _ProJobsTab({required this.uid});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('jobs')
          .where('assignedTo', isEqualTo: uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.work_outline_rounded,
                    color: AppColors.grey300, size: 56),
                const SizedBox(height: 12),
                Text('No jobs yet',
                    style: GoogleFonts.poppins(color: AppColors.grey500)),
              ],
            ),
          );
        }

        final jobs = snapshot.data!.docs;
        final completed = jobs
            .where((d) => (d.data() as Map)['status'] == 'completed')
            .length;
        final total = jobs.length;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Summary
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(child: _MiniStat(label: 'Total', value: '$total')),
                    Expanded(
                        child:
                            _MiniStat(label: 'Completed', value: '$completed')),
                    Expanded(
                        child: _MiniStat(
                            label: 'Active', value: '${total - completed}')),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              ...jobs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final status = data['status'] ?? '';
                final title = data['title'] ?? '';
                final rating = data['rating'];
                final createdAt = data['createdAt'] != null
                    ? (data['createdAt'] as dynamic).toDate()
                    : null;

                return GestureDetector(
                  onTap: () => Navigator.pushNamed(
                    context,
                    '/admin_job_detail',
                    arguments: doc.id,
                  ),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.grey100),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title.isNotEmpty
                                    ? title
                                    : data['category'] ?? '',
                                style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.black),
                              ),
                              if (createdAt != null)
                                Text(
                                  _formatDate(createdAt),
                                  style: GoogleFonts.poppins(
                                      fontSize: 11, color: AppColors.grey500),
                                ),
                              if (rating != null)
                                Row(
                                  children: [
                                    const Icon(Icons.star_rounded,
                                        color: Color(0xFFF39C12), size: 14),
                                    Text(' $rating',
                                        style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            color: AppColors.grey700)),
                                  ],
                                ),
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
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'completed':
        return AppColors.success;
      case 'cancelled':
        return AppColors.error;
      case 'work_in_progress':
        return AppColors.teal;
      default:
        return AppColors.warning;
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

// ── Goodwill Tab ──────────────────────────────────────────

class _GoodwillTab extends StatelessWidget {
  final Map<String, dynamic> data;
  const _GoodwillTab({required this.data});

  @override
  Widget build(BuildContext context) {
    final points = data['goodwillPoints'] ?? 100;
    final history =
        List<Map<String, dynamic>>.from(data['goodwillHistory'] ?? [])
            .reversed
            .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Current points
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
                const Icon(Icons.favorite_rounded,
                    color: AppColors.white, size: 32),
                const SizedBox(height: 8),
                Text(
                  '$points',
                  style: GoogleFonts.poppins(
                      fontSize: 48,
                      fontWeight: FontWeight.w700,
                      color: AppColors.white),
                ),
                Text(
                  'Goodwill Points',
                  style: GoogleFonts.poppins(
                      fontSize: 14, color: AppColors.white.withOpacity(0.8)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text('History',
              style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black)),
          const SizedBox(height: 12),

          if (history.isEmpty)
            Center(
              child: Text('No history yet',
                  style: GoogleFonts.poppins(color: AppColors.grey500)),
            )
          else
            ...history.map((item) {
              final isAdd = item['type'] == 'addition';
              final pts = item['points'] ?? 0;
              final reason = item['reason'] ?? '';
              final by = item['by'] ?? 'system';
              final timestamp = item['timestamp'] ?? '';

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isAdd
                        ? AppColors.success.withOpacity(0.2)
                        : AppColors.error.withOpacity(0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isAdd
                            ? AppColors.success.withOpacity(0.1)
                            : AppColors.error.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isAdd ? Icons.add_rounded : Icons.remove_rounded,
                        color: isAdd ? AppColors.success : AppColors.error,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            reason.isNotEmpty ? reason : 'No reason',
                            style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppColors.black),
                          ),
                          Text(
                            'By: $by • $timestamp'.substring(
                                0,
                                ('By: $by • $timestamp').length > 40
                                    ? 40
                                    : ('By: $by • $timestamp').length),
                            style: GoogleFonts.poppins(
                                fontSize: 11, color: AppColors.grey500),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${isAdd ? '+' : '-'}$pts',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isAdd ? AppColors.success : AppColors.error,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ── Shared Widgets ────────────────────────────────────────

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: GoogleFonts.poppins(
              fontSize: 11, fontWeight: FontWeight.w500, color: color)),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoTile(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.teal, size: 18),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: GoogleFonts.poppins(
                      fontSize: 10, color: AppColors.grey500)),
              Text(value,
                  style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ActionButton(
      {required this.icon,
      required this.label,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.2)),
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

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  const _MiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.black)),
        Text(label,
            style: GoogleFonts.poppins(fontSize: 11, color: AppColors.grey500)),
      ],
    );
  }
}
