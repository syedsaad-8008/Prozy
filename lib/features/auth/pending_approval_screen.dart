import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_colors.dart';

class PendingApprovalScreen extends StatelessWidget {
  const PendingApprovalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const Spacer(),
              // Animated waiting icon
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: AppColors.warning.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.hourglass_top_rounded,
                  color: AppColors.warning,
                  size: 52,
                ),
              ),
              const SizedBox(height: 32),
              Text(
                'Under Review',
                style: GoogleFonts.poppins(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Your profile and ID are being verified by our team. This usually takes up to 24 hours.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: AppColors.grey500,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 32),

              // Status steps
              _StatusStep(
                icon: Icons.check_circle_rounded,
                color: AppColors.success,
                title: 'Account created',
                subtitle: 'Phone verified successfully',
                done: true,
              ),
              const SizedBox(height: 12),
              _StatusStep(
                icon: Icons.upload_file_rounded,
                color: AppColors.success,
                title: 'ID submitted',
                subtitle: 'Document uploaded for review',
                done: true,
              ),
              const SizedBox(height: 12),
              _StatusStep(
                icon: Icons.admin_panel_settings_rounded,
                color: AppColors.warning,
                title: 'Admin verification',
                subtitle: 'Our team is reviewing your profile',
                done: false,
              ),
              const SizedBox(height: 12),
              _StatusStep(
                icon: Icons.rocket_launch_rounded,
                color: AppColors.grey300,
                title: 'Start accepting jobs',
                subtitle: 'You\'ll be notified once approved',
                done: false,
              ),

              const Spacer(),

              // Listen for approval in real time
              if (uid != null)
                StreamBuilder<DocumentSnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .doc(uid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.hasData && snapshot.data!.exists) {
                      final data =
                          snapshot.data!.data() as Map<String, dynamic>;
                      if (data['isApproved'] == true) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          Navigator.pushReplacementNamed(
                              context, '/serviceman_radar');
                        });
                      }
                    }
                    return const SizedBox.shrink();
                  },
                ),

              // Logout button
              TextButton(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                  if (!context.mounted) return;
                  Navigator.pushReplacementNamed(context, '/role_selection');
                },
                child: Text(
                  'Sign out',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: AppColors.grey500,
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusStep extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool done;

  const _StatusStep({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.done,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: done ? AppColors.background : AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.grey100),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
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
