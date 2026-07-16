import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

class AdminConfigScreen extends StatefulWidget {
  const AdminConfigScreen({super.key});

  @override
  State<AdminConfigScreen> createState() => _AdminConfigScreenState();
}

class _AdminConfigScreenState extends State<AdminConfigScreen>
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
        title: const Text('Configuration'),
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
            Tab(text: 'Pricing'),
            Tab(text: 'Promotions'),
            Tab(text: 'App Settings'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _PricingTab(),
          _PromotionsTab(),
          _AppSettingsTab(),
        ],
      ),
    );
  }
}

// ── Pricing Tab ───────────────────────────────────────────

class _PricingTab extends StatefulWidget {
  const _PricingTab();

  @override
  State<_PricingTab> createState() => _PricingTabState();
}

class _PricingTabState extends State<_PricingTab> {
  bool _saving = false;

  // Controllers per category: min, max, recommended
  final Map<String, Map<String, TextEditingController>> _controllers = {};

  @override
  void initState() {
    super.initState();
    for (final cat in AppConstants.categories) {
      _controllers[cat['id']!] = {
        'min': TextEditingController(),
        'max': TextEditingController(),
        'recommended': TextEditingController(),
      };
    }
    _loadPricing();
  }

  Future<void> _loadPricing() async {
    final doc = await FirebaseFirestore.instance
        .collection('config')
        .doc('pricing')
        .get();
    if (!doc.exists) return;
    final data = doc.data() ?? {};
    for (final cat in AppConstants.categories) {
      final id = cat['id']!;
      final catData = data[id] as Map<String, dynamic>? ?? {};
      _controllers[id]!['min']!.text = catData['min']?.toString() ?? '';
      _controllers[id]!['max']!.text = catData['max']?.toString() ?? '';
      _controllers[id]!['recommended']!.text =
          catData['recommended']?.toString() ?? '';
    }
    setState(() {});
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final Map<String, dynamic> data = {};
    for (final cat in AppConstants.categories) {
      final id = cat['id']!;
      data[id] = {
        'min': double.tryParse(_controllers[id]!['min']!.text) ?? 0,
        'max': double.tryParse(_controllers[id]!['max']!.text) ?? 0,
        'recommended':
            double.tryParse(_controllers[id]!['recommended']!.text) ?? 0,
      };
    }
    await FirebaseFirestore.instance
        .collection('config')
        .doc('pricing')
        .set(data);
    setState(() => _saving = false);
    if (!mounted) return;
    _showSnack('Pricing saved!');
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.poppins(fontSize: 13)),
      backgroundColor: AppColors.success,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  @override
  void dispose() {
    for (final cat in _controllers.values) {
      for (final c in cat.values) {
        c.dispose();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.tealLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: AppColors.teal, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Set baseline pricing per trade. Professionals must quote within this range.',
                    style: GoogleFonts.poppins(
                        fontSize: 12, color: AppColors.teal),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ...AppConstants.categories.map((cat) {
            final id = cat['id']!;
            final label = cat['label']!;
            return Container(
              margin: const EdgeInsets.only(bottom: 16),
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.tealLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(label,
                            style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.teal)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _PriceField(
                          controller: _controllers[id]!['min']!,
                          label: 'Min (₹)',
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _PriceField(
                          controller: _controllers[id]!['recommended']!,
                          label: 'Suggested (₹)',
                          color: AppColors.teal,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _PriceField(
                          controller: _controllers[id]!['max']!,
                          label: 'Max (₹)',
                          color: AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: AppColors.white))
                  : Text('Save Pricing',
                      style: GoogleFonts.poppins(
                          fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class _PriceField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final Color color;

  const _PriceField({
    required this.controller,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.poppins(
                fontSize: 11, color: color, fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          style: GoogleFonts.poppins(fontSize: 13),
          decoration: InputDecoration(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: color.withOpacity(0.3)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: color.withOpacity(0.3)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: color),
            ),
            prefixText: '₹',
            prefixStyle:
                GoogleFonts.poppins(fontSize: 13, color: AppColors.grey500),
          ),
        ),
      ],
    );
  }
}

// ── Promotions Tab ────────────────────────────────────────

class _PromotionsTab extends StatefulWidget {
  const _PromotionsTab();

  @override
  State<_PromotionsTab> createState() => _PromotionsTabState();
}

class _PromotionsTabState extends State<_PromotionsTab> {
  void _showCreatePromoDialog() {
    final codeCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final valueCtrl = TextEditingController();
    final maxUsesCtrl = TextEditingController();
    String selectedType = 'percent';
    String selectedCategory = 'all';
    bool isFirstTimeOnly = false;
    bool isSeasonal = false;
    DateTime? expiryDate;
    bool saving = false;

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
            left: 20,
            right: 20,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Create Promotion',
                    style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black)),
                const SizedBox(height: 16),

                // Promo code
                _SheetField(
                    controller: codeCtrl,
                    label: 'Promo Code',
                    hint: 'e.g. EID2025',
                    isUpperCase: true),
                const SizedBox(height: 12),

                // Description
                _SheetField(
                    controller: descCtrl,
                    label: 'Description',
                    hint: 'e.g. Eid Special Discount'),
                const SizedBox(height: 12),

                // Type selector
                Text('Discount Type',
                    style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.grey700)),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _TypeChip(
                          label: '% Off',
                          value: 'percent',
                          selected: selectedType,
                          onTap: () =>
                              setSheet(() => selectedType = 'percent')),
                      const SizedBox(width: 8),
                      _TypeChip(
                          label: '₹ Flat Off',
                          value: 'flat',
                          selected: selectedType,
                          onTap: () => setSheet(() => selectedType = 'flat')),
                      const SizedBox(width: 8),
                      _TypeChip(
                          label: 'Free Booking',
                          value: 'free',
                          selected: selectedType,
                          onTap: () => setSheet(() => selectedType = 'free')),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Value
                if (selectedType != 'free')
                  _SheetField(
                    controller: valueCtrl,
                    label: selectedType == 'percent'
                        ? 'Discount %'
                        : 'Flat Amount (₹)',
                    hint: selectedType == 'percent' ? '10' : '50',
                    isNumber: true,
                  ),
                if (selectedType != 'free') const SizedBox(height: 12),

                // Category
                Text('Apply To',
                    style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.grey700)),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _TypeChip(
                          label: 'All Categories',
                          value: 'all',
                          selected: selectedCategory,
                          onTap: () =>
                              setSheet(() => selectedCategory = 'all')),
                      ...AppConstants.categories.map((cat) => Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: _TypeChip(
                                label: cat['label']!,
                                value: cat['id']!,
                                selected: selectedCategory,
                                onTap: () => setSheet(
                                    () => selectedCategory = cat['id']!)),
                          )),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Max uses
                _SheetField(
                    controller: maxUsesCtrl,
                    label: 'Max Uses (leave empty for unlimited)',
                    hint: '100',
                    isNumber: true),
                const SizedBox(height: 12),

                // Toggles
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('First-time users only',
                      style: GoogleFonts.poppins(
                          fontSize: 13, color: AppColors.black)),
                  value: isFirstTimeOnly,
                  thumbColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? AppColors.teal
                          : Colors.grey),
                  onChanged: (val) => setSheet(() => isFirstTimeOnly = val),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Set expiry date',
                      style: GoogleFonts.poppins(
                          fontSize: 13, color: AppColors.black)),
                  value: isSeasonal,
                  thumbColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? AppColors.teal
                          : Colors.grey),
                  onChanged: (val) => setSheet(() => isSeasonal = val),
                ),

                if (isSeasonal) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate:
                            DateTime.now().add(const Duration(days: 7)),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setSheet(() => expiryDate = picked);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.tealLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today_rounded,
                              color: AppColors.teal, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            expiryDate != null
                                ? 'Expires: ${expiryDate!.day}/${expiryDate!.month}/${expiryDate!.year}'
                                : 'Pick expiry date',
                            style: GoogleFonts.poppins(
                                fontSize: 13, color: AppColors.teal),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final code = codeCtrl.text.trim().toUpperCase();
                            if (code.isEmpty) return;
                            setSheet(() => saving = true);

                            await FirebaseFirestore.instance
                                .collection('config')
                                .doc('promotions')
                                .collection('codes')
                                .doc(code)
                                .set({
                              'code': code,
                              'description': descCtrl.text.trim(),
                              'type': selectedType,
                              'value': selectedType == 'free'
                                  ? 100
                                  : double.tryParse(valueCtrl.text) ?? 0,
                              'category': selectedCategory,
                              'maxUses': maxUsesCtrl.text.isEmpty
                                  ? null
                                  : int.tryParse(maxUsesCtrl.text),
                              'usedCount': 0,
                              'firstTimeOnly': isFirstTimeOnly,
                              'expiryDate': expiryDate != null
                                  ? Timestamp.fromDate(expiryDate!)
                                  : null,
                              'active': true,
                              'createdAt': FieldValue.serverTimestamp(),
                            });

                            setSheet(() => saving = false);
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Promo "$code" created!',
                                    style: GoogleFonts.poppins(fontSize: 13)),
                                backgroundColor: AppColors.success,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                            );
                          },
                    child: saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppColors.white))
                        : Text('Create Promotion',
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
    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreatePromoDialog,
        backgroundColor: AppColors.teal,
        icon: const Icon(Icons.add_rounded, color: AppColors.white),
        label: Text('New Promo',
            style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.white)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('config')
            .doc('promotions')
            .collection('codes')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.discount_outlined,
                      color: AppColors.grey300, size: 56),
                  const SizedBox(height: 12),
                  Text('No promotions yet',
                      style: GoogleFonts.poppins(color: AppColors.grey500)),
                  const SizedBox(height: 8),
                  Text('Tap + to create one',
                      style: GoogleFonts.poppins(
                          color: AppColors.grey300, fontSize: 12)),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: snapshot.data!.docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final doc = snapshot.data!.docs[index];
              final data = doc.data() as Map<String, dynamic>;
              return _PromoCard(promoId: doc.id, data: data);
            },
          );
        },
      ),
    );
  }
}

class _PromoCard extends StatelessWidget {
  final String promoId;
  final Map<String, dynamic> data;

  const _PromoCard({required this.promoId, required this.data});

  String get _discountLabel {
    final type = data['type'] ?? 'percent';
    final value = data['value'] ?? 0;
    if (type == 'free') return 'Free Booking';
    if (type == 'percent') return '$value% Off';
    return '₹$value Off';
  }

  Color get _typeColor {
    final type = data['type'] ?? 'percent';
    if (type == 'free') return AppColors.success;
    if (type == 'percent') return AppColors.teal;
    return AppColors.info;
  }

  @override
  Widget build(BuildContext context) {
    final isActive = data['active'] ?? true;
    final usedCount = data['usedCount'] ?? 0;
    final maxUses = data['maxUses'];
    final category = data['category'] ?? 'all';
    final firstTimeOnly = data['firstTimeOnly'] ?? false;
    final expiryDate = data['expiryDate'] as Timestamp?;
    final description = data['description'] ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? _typeColor.withOpacity(0.3) : AppColors.grey100,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _typeColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  data['code'] ?? '',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _typeColor,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _typeColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(_discountLabel,
                    style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _typeColor,
                        fontWeight: FontWeight.w600)),
              ),
              const Spacer(),
              Switch(
                value: isActive,
                thumbColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? AppColors.teal
                        : Colors.grey),
                onChanged: (val) {
                  FirebaseFirestore.instance
                      .collection('config')
                      .doc('promotions')
                      .collection('codes')
                      .doc(promoId)
                      .update({'active': val});
                },
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(description,
                style: GoogleFonts.poppins(
                    fontSize: 13, color: AppColors.grey700)),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _InfoChip(
                icon: Icons.category_rounded,
                label: category == 'all' ? 'All Categories' : category,
              ),
              _InfoChip(
                icon: Icons.confirmation_number_rounded,
                label: maxUses != null
                    ? '$usedCount / $maxUses used'
                    : '$usedCount used',
              ),
              if (firstTimeOnly)
                _InfoChip(
                    icon: Icons.person_add_rounded, label: 'First-time only'),
              if (expiryDate != null)
                _InfoChip(
                  icon: Icons.calendar_today_rounded,
                  label:
                      'Expires ${expiryDate.toDate().day}/${expiryDate.toDate().month}/${expiryDate.toDate().year}',
                  color: _isExpired(expiryDate.toDate())
                      ? AppColors.error
                      : AppColors.grey500,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text('Delete Promo',
                            style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700)),
                        content: Text(
                            'Delete "${data['code']}"? This cannot be undone.',
                            style: GoogleFonts.poppins(fontSize: 13)),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text('Cancel',
                                style: GoogleFonts.poppins(
                                    color: AppColors.grey500)),
                          ),
                          TextButton(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await FirebaseFirestore.instance
                                  .collection('config')
                                  .doc('promotions')
                                  .collection('codes')
                                  .doc(promoId)
                                  .delete();
                            },
                            child: Text('Delete',
                                style: GoogleFonts.poppins(
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                    minimumSize: const Size(0, 36),
                  ),
                  child: Text('Delete',
                      style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.error,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool _isExpired(DateTime date) => date.isBefore(DateTime.now());
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _InfoChip({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.grey100,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color ?? AppColors.grey500),
          const SizedBox(width: 4),
          Text(label,
              style: GoogleFonts.poppins(
                  fontSize: 11, color: color ?? AppColors.grey500)),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String label;
  final String value;
  final String selected;
  final VoidCallback onTap;

  const _TypeChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.teal : AppColors.grey100,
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

class _SheetField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final bool isNumber;
  final bool isUpperCase;

  const _SheetField({
    required this.controller,
    required this.label,
    required this.hint,
    this.isNumber = false,
    this.isUpperCase = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.grey700)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          textCapitalization: isUpperCase
              ? TextCapitalization.characters
              : TextCapitalization.sentences,
          style: GoogleFonts.poppins(fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
        ),
      ],
    );
  }
}

// ── App Settings Tab ──────────────────────────────────────

class _AppSettingsTab extends StatefulWidget {
  const _AppSettingsTab();

  @override
  State<_AppSettingsTab> createState() => _AppSettingsTabState();
}

class _AppSettingsTabState extends State<_AppSettingsTab> {
  bool _loading = true;
  bool _saving = false;

  // Controllers
  final _minFeeFloorCtrl = TextEditingController();
  final _autoCancelCtrl = TextEditingController();
  final _goodwillStartCtrl = TextEditingController();
  final _commissionCtrl = TextEditingController();
  final Map<String, TextEditingController> _radiusCtrl = {};

  @override
  void initState() {
    super.initState();
    for (final cat in AppConstants.categories) {
      _radiusCtrl[cat['id']!] = TextEditingController();
    }
    _load();
  }

  Future<void> _load() async {
    final doc = await FirebaseFirestore.instance
        .collection('config')
        .doc('settings')
        .get();
    if (doc.exists) {
      final data = doc.data() ?? {};
      _minFeeFloorCtrl.text = data['minFeeFloor']?.toString() ?? '50';
      _autoCancelCtrl.text = data['autoCancelMinutes']?.toString() ?? '15';
      _goodwillStartCtrl.text =
          data['goodwillStartPoints']?.toString() ?? '100';
      _commissionCtrl.text = data['commissionPercent']?.toString() ?? '10';
      final radius = data['broadcastRadius'] as Map<String, dynamic>? ?? {};
      for (final cat in AppConstants.categories) {
        _radiusCtrl[cat['id']!]!.text = radius[cat['id']]?.toString() ?? '5';
      }
    }
    setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final Map<String, dynamic> radius = {};
    for (final cat in AppConstants.categories) {
      radius[cat['id']!] =
          double.tryParse(_radiusCtrl[cat['id']!]!.text) ?? 5.0;
    }

    await FirebaseFirestore.instance.collection('config').doc('settings').set({
      'minFeeFloor': double.tryParse(_minFeeFloorCtrl.text) ?? 50,
      'autoCancelMinutes': int.tryParse(_autoCancelCtrl.text) ?? 15,
      'goodwillStartPoints': int.tryParse(_goodwillStartCtrl.text) ?? 100,
      'commissionPercent': double.tryParse(_commissionCtrl.text) ?? 10,
      'broadcastRadius': radius,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    setState(() => _saving = false);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content:
          Text('Settings saved!', style: GoogleFonts.poppins(fontSize: 13)),
      backgroundColor: AppColors.success,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  @override
  void dispose() {
    _minFeeFloorCtrl.dispose();
    _autoCancelCtrl.dispose();
    _goodwillStartCtrl.dispose();
    _commissionCtrl.dispose();
    for (final c in _radiusCtrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: AppColors.teal));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // General settings
          _SettingsSection(
            title: 'General',
            icon: Icons.tune_rounded,
            children: [
              _SettingRow(
                label: 'Min Booking Fee Floor (₹)',
                subtitle: 'Lowest fee admin can set for any job',
                controller: _minFeeFloorCtrl,
                suffix: '₹',
              ),
              const SizedBox(height: 14),
              _SettingRow(
                label: 'Auto-Cancel Timer (minutes)',
                subtitle: 'Job auto-cancels if no professional accepts',
                controller: _autoCancelCtrl,
                suffix: 'min',
              ),
              const SizedBox(height: 14),
              _SettingRow(
                label: 'Goodwill Starting Points',
                subtitle: 'Points given to new professionals on approval',
                controller: _goodwillStartCtrl,
                suffix: 'pts',
              ),
              const SizedBox(height: 14),
              _SettingRow(
                label: 'Platform Commission (%)',
                subtitle: 'Prozy\'s cut from each completed job quote',
                controller: _commissionCtrl,
                suffix: '%',
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Broadcast radius per category
          _SettingsSection(
            title: 'Broadcast Radius',
            icon: Icons.radar_rounded,
            children: [
              Text(
                'Max radius (km) professionals can see jobs from',
                style:
                    GoogleFonts.poppins(fontSize: 12, color: AppColors.grey500),
              ),
              const SizedBox(height: 14),
              ...AppConstants.categories.map((cat) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _SettingRow(
                      label: cat['label']!,
                      subtitle: '',
                      controller: _radiusCtrl[cat['id']!]!,
                      suffix: 'km',
                    ),
                  )),
            ],
          ),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: AppColors.white))
                  : Text('Save Settings',
                      style: GoogleFonts.poppins(
                          fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SettingsSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
              Icon(icon, color: AppColors.teal, size: 18),
              const SizedBox(width: 8),
              Text(title,
                  style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black)),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  final String label;
  final String subtitle;
  final TextEditingController controller;
  final String suffix;

  const _SettingRow({
    required this.label,
    required this.subtitle,
    required this.controller,
    required this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.black)),
              if (subtitle.isNotEmpty)
                Text(subtitle,
                    style: GoogleFonts.poppins(
                        fontSize: 11, color: AppColors.grey500)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style:
                GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              suffixText: suffix,
              suffixStyle:
                  GoogleFonts.poppins(fontSize: 12, color: AppColors.grey500),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.grey100)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.grey100)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.teal)),
            ),
          ),
        ),
      ],
    );
  }
}
