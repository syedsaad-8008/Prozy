import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

class AdminSearchScreen extends StatefulWidget {
  const AdminSearchScreen({super.key});

  @override
  State<AdminSearchScreen> createState() => _AdminSearchScreenState();
}

class _AdminSearchScreenState extends State<AdminSearchScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _results = [];
  bool _loading = false;
  bool _searched = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _searchCtrl.text.trim().toUpperCase();
    if (query.isEmpty) return;

    setState(() {
      _loading = true;
      _searched = false;
      _results = [];
    });

    try {
      final List<Map<String, dynamic>> found = [];

      // Search by prozyId
      final byId = await FirebaseFirestore.instance
          .collection('users')
          .where('prozyId', isEqualTo: query)
          .get();

      for (final doc in byId.docs) {
        found.add({...doc.data(), 'uid': doc.id});
      }

      // Search by phone (raw input, not uppercased)
      final phoneQuery = _searchCtrl.text.trim();
      if (found.isEmpty && phoneQuery.isNotEmpty) {
        final byPhone = await FirebaseFirestore.instance
            .collection('users')
            .where('phone', isEqualTo: phoneQuery)
            .get();
        for (final doc in byPhone.docs) {
          found.add({...doc.data(), 'uid': doc.id});
        }

        // Also try with +91 prefix
        if (found.isEmpty && !phoneQuery.startsWith('+')) {
          final byPhonePrefix = await FirebaseFirestore.instance
              .collection('users')
              .where('phone', isEqualTo: '+91$phoneQuery')
              .get();
          for (final doc in byPhonePrefix.docs) {
            found.add({...doc.data(), 'uid': doc.id});
          }
        }
      }

      setState(() {
        _results = found;
        _loading = false;
        _searched = true;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _searched = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Search Users'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            color: AppColors.white,
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Search by Prozy ID or phone number',
                  style: GoogleFonts.poppins(
                      fontSize: 12, color: AppColors.grey500),
                ),
                const SizedBox(height: 8),
                // ── Fixed: use LayoutBuilder to constrain width ──
                LayoutBuilder(
                  builder: (context, constraints) {
                    return Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            style: GoogleFonts.poppins(fontSize: 14),
                            textCapitalization: TextCapitalization.characters,
                            onSubmitted: (_) => _search(),
                            decoration: InputDecoration(
                              hintText: 'e.g. PRO-4821 or +919876543210',
                              hintStyle: GoogleFonts.poppins(
                                  fontSize: 13, color: AppColors.grey300),
                              prefixIcon: const Icon(Icons.search_rounded,
                                  color: AppColors.grey500, size: 20),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: AppColors.grey100),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: AppColors.grey100),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                    color: AppColors.teal, width: 2),
                              ),
                              filled: true,
                              fillColor: AppColors.background,
                              suffixIcon: _searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear_rounded,
                                          size: 18, color: AppColors.grey500),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() {
                                          _results = [];
                                          _searched = false;
                                        });
                                      },
                                    )
                                  : null,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 80,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: _loading ? null : _search,
                            style: ElevatedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              padding: EdgeInsets.zero,
                            ),
                            child: _loading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: AppColors.white))
                                : Text('Search',
                                    style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          // Quick filter chips
          Container(
            color: AppColors.white,
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All',
                    onTap: () {
                      _searchCtrl.clear();
                      setState(() {
                        _results = [];
                        _searched = false;
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Customers (CUS-)',
                    onTap: () {
                      _searchCtrl.text = 'CUS-';
                      setState(() {});
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Professionals (PRO-)',
                    onTap: () {
                      _searchCtrl.text = 'PRO-';
                      setState(() {});
                    },
                  ),
                ],
              ),
            ),
          ),

          const Divider(height: 1),

          // Results
          Expanded(
            child: !_searched
                ? const _SearchEmptyState()
                : _results.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.search_off_rounded,
                                color: AppColors.grey300, size: 56),
                            const SizedBox(height: 12),
                            Text('No users found',
                                style: GoogleFonts.poppins(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.grey700)),
                            const SizedBox(height: 4),
                            Text('Try a different ID or phone number',
                                style: GoogleFonts.poppins(
                                    fontSize: 12, color: AppColors.grey500)),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _results.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final data = _results[index];
                          return _UserResultCard(data: data);
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

// ── Search Empty State ────────────────────────────────────

class _SearchEmptyState extends StatelessWidget {
  const _SearchEmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: AppColors.tealLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.manage_search_rounded,
                  color: AppColors.teal, size: 40),
            ),
            const SizedBox(height: 16),
            Text('Find any user',
                style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black)),
            const SizedBox(height: 8),
            Text(
              'Search by Prozy ID\nor phone number',
              textAlign: TextAlign.center,
              style:
                  GoogleFonts.poppins(fontSize: 13, color: AppColors.grey500),
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.grey100),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _HintRow(
                      icon: Icons.badge_rounded,
                      text: 'PRO-4821  →  Professional'),
                  const SizedBox(height: 8),
                  _HintRow(
                      icon: Icons.person_rounded,
                      text: 'CUS-7X2K  →  Customer'),
                  const SizedBox(height: 8),
                  _HintRow(
                      icon: Icons.phone_rounded,
                      text: '+919876543210  →  Any user'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HintRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _HintRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.teal),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style:
                  GoogleFonts.poppins(fontSize: 12, color: AppColors.grey700)),
        ),
      ],
    );
  }
}

// ── User Result Card ──────────────────────────────────────

class _UserResultCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _UserResultCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final name = data['name'] ?? 'Unknown';
    final phone = data['phone'] ?? '';
    final role = data['role'] ?? '';
    final prozyId = data['prozyId'] ?? '—';
    final isApproved = data['isApproved'] ?? false;
    final trade = data['trade'];
    final points = data['goodwillPoints'] ?? 100;
    final uid = data['uid'] ?? '';

    final isCustomer = role == AppConstants.roleCustomer;
    final isPro = role == AppConstants.roleProfessional;

    final roleColor = isCustomer ? AppColors.info : AppColors.teal;
    final roleLabel = isCustomer ? 'Customer' : 'Professional';

    return GestureDetector(
      onTap: () {
        if (isPro) {
          Navigator.pushNamed(context, '/admin_pro_detail', arguments: uid);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: roleColor.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: roleColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      name.isNotEmpty
                          ? name[0].toUpperCase()
                          : role.isNotEmpty
                              ? role[0].toUpperCase()
                              : '?',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: roleColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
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
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: roleColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(roleLabel,
                      style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: roleColor)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // ID + details row
            Row(
              children: [
                Expanded(
                  child: _DetailChip(
                    icon: Icons.badge_rounded,
                    label: 'ID',
                    value: prozyId,
                    color: roleColor,
                  ),
                ),
                if (isPro) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DetailChip(
                      icon: Icons.build_rounded,
                      label: 'Trade',
                      value: trade != null
                          ? trade.toString()[0].toUpperCase() +
                              trade.toString().substring(1)
                          : 'None',
                      color: AppColors.teal,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DetailChip(
                      icon: Icons.favorite_rounded,
                      label: 'Points',
                      value: '$points',
                      color: AppColors.warning,
                    ),
                  ),
                ],
              ],
            ),

            if (isPro) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  _StatusBadge(
                    label: isApproved ? 'Approved' : 'Pending',
                    color: isApproved ? AppColors.success : AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  _StatusBadge(
                    label: data['isActive'] == true ? 'Online' : 'Offline',
                    color: data['isActive'] == true
                        ? AppColors.success
                        : AppColors.grey300,
                  ),
                  const Spacer(),
                  Text(
                    'Tap to view details →',
                    style: GoogleFonts.poppins(
                        fontSize: 11, color: AppColors.teal),
                  ),
                ],
              ),
            ],

            if (isCustomer) ...[
              const SizedBox(height: 10),
              FutureBuilder<QuerySnapshot>(
                future: FirebaseFirestore.instance
                    .collection('jobs')
                    .where('customerId', isEqualTo: uid)
                    .get(),
                builder: (context, snap) {
                  final count = snap.data?.docs.length ?? 0;
                  final completed = snap.data?.docs
                          .where((d) =>
                              (d.data() as Map)['status'] ==
                              AppConstants.statusCompleted)
                          .length ??
                      0;
                  return Row(
                    children: [
                      _StatusBadge(
                        label: '$count total jobs',
                        color: AppColors.info,
                      ),
                      const SizedBox(width: 8),
                      _StatusBadge(
                        label: '$completed completed',
                        color: AppColors.success,
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Detail Chip ───────────────────────────────────────────

class _DetailChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _DetailChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Text(label,
                  style: GoogleFonts.poppins(fontSize: 10, color: color)),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.black,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ── Status Badge ──────────────────────────────────────────

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusBadge({required this.label, required this.color});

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

// ── Filter Chip ───────────────────────────────────────────

class _FilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _FilterChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.grey100,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.grey700,
                fontWeight: FontWeight.w500)),
      ),
    );
  }
}
