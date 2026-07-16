import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../services/auth_service.dart';
import '../../services/notification_service.dart';
import '../../models/user_model.dart';

class OtpVerifyScreen extends StatefulWidget {
  const OtpVerifyScreen({super.key});

  @override
  State<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends State<OtpVerifyScreen> {
  final List<TextEditingController> _controllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  final _authService = AuthService();
  bool _loading = false;
  String? _error;
  late Map<String, dynamic> _args;
  bool _argsLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_argsLoaded) {
      _args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>;
      _argsLoaded = true;
    }
  }

  String get _otp => _controllers.map((c) => c.text).join();

  Future<void> _verifyOTP() async {
    if (_otp.length < 6) {
      setState(() => _error = 'Enter the complete 6-digit OTP');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      debugPrint('1. Starting OTP verify: ${DateTime.now()}');

      final credential = await _authService.verifyOTP(
        verificationId: _args['verificationId'],
        otp: _otp,
      );

      debugPrint('2. OTP verified: ${DateTime.now()}');

      if (credential == null || credential.user == null) {
        setState(() {
          _error = 'Verification failed. Try again.';
          _loading = false;
        });
        return;
      }

      final user = credential.user!;
      final role = _args['role'] as String;

      // Fire and forget — never blocks login
      NotificationService().saveToken();

      debugPrint('3. Starting Firestore fetch: ${DateTime.now()}');

      // ── Raw Firestore check ──
      final rawDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      debugPrint('4. Firestore fetch done: ${DateTime.now()}');

      if (!mounted) return;

      if (rawDoc.exists) {
        final data = rawDoc.data() ?? {};
        final existingRole = data['role'] ?? '';
        final isApproved = data['isApproved'] ?? false;
        final trade = data['trade'];

        // Backfill prozyId if missing
        if (data['prozyId'] == null) {
          final backfillId = AppConstants.generateProzyId(existingRole);
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .update({'prozyId': backfillId});
        }

        debugPrint('5. Navigating: ${DateTime.now()}');

        if (existingRole == AppConstants.roleCustomer) {
          Navigator.pushReplacementNamed(context, '/customer_home');
        } else if (existingRole == AppConstants.roleProfessional) {
          if (isApproved == true && trade != null) {
            Navigator.pushReplacementNamed(context, '/serviceman_radar');
          } else {
            Navigator.pushReplacementNamed(context, '/pending_approval');
          }
        } else {
          Navigator.pushReplacementNamed(context, '/role_selection');
        }
        return;
      }

      // ── New user ──
      final prozyId = AppConstants.generateProzyId(role);

      final newUser = UserModel(
        uid: user.uid,
        phone: _args['phone'],
        role: role,
        prozyId: prozyId,
        createdAt: DateTime.now(),
      );

      await _authService.createUser(newUser);

      debugPrint('6. New user created, navigating: ${DateTime.now()}');

      if (!mounted) return;

      if (role == AppConstants.roleCustomer) {
        Navigator.pushReplacementNamed(context, '/customer_onboarding');
      } else {
        Navigator.pushReplacementNamed(context, '/professional_onboarding');
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _error = e.message ?? 'Invalid OTP';
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _onOtpDigitChanged(String value, int index) {
    if (value.isNotEmpty && index < 5) {
      _focusNodes[index + 1].requestFocus();
    }
    if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    if (index == 5 && value.isNotEmpty) {
      _verifyOTP();
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          color: AppColors.black,
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),

              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.tealLight,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.sms_rounded,
                  color: AppColors.teal,
                  size: 28,
                ),
              ),
              const SizedBox(height: 20),

              Text(
                'Enter OTP',
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Sent to ${_argsLoaded ? _args['phone'] : ''}',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppColors.grey500,
                ),
              ),
              const SizedBox(height: 40),

              // OTP boxes
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (index) {
                  return SizedBox(
                    width: 48,
                    height: 56,
                    child: TextField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 1,
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        contentPadding: EdgeInsets.zero,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: AppColors.grey100),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: AppColors.teal, width: 2),
                        ),
                        filled: true,
                        fillColor: AppColors.white,
                      ),
                      onChanged: (value) => _onOtpDigitChanged(value, index),
                    ),
                  );
                }),
              ),

              // Error
              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          color: AppColors.error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _loading ? null : _verifyOTP,
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.white,
                          ),
                        )
                      : Text(
                          'Verify & Continue',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
