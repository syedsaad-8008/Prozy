import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'firebase_options.dart';
import 'core/constants/app_colors.dart';
import 'features/auth/splash_screen.dart';
import 'features/auth/role_selection_screen.dart';
import 'features/auth/admin_login_screen.dart';
import 'features/auth/phone_auth_screen.dart';
import 'features/auth/otp_verify_screen.dart';
import 'features/auth/pending_approval_screen.dart';
import 'features/onboarding/customer_onboarding_screen.dart';
import 'features/onboarding/professional_onboarding_screen.dart';
import 'features/customer/home/customer_home_screen.dart';
import 'features/customer/create_job/create_job_screen.dart';
import 'features/serviceman/radar/radar_screen.dart';
import 'features/serviceman/job_detail/job_detail_screen.dart';
import 'features/customer/payment/payment_screen.dart';
import 'features/serviceman/quote/provide_quote_screen.dart';
import 'features/admin/admin_home_screen.dart';
import 'features/admin/admin_professional_detail_screen.dart';
import 'features/admin/admin_job_detail_screen.dart';
import 'features/admin/admin_config_screen.dart';
import 'features/admin/admin_finance_screen.dart';
import 'features/admin/admin_search_screen.dart';
import 'services/notification_service.dart';

// Global navigator key for notification tap routing
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Set navigator key before initialize so tap routing works
  NotificationService.navigatorKey = navigatorKey;
  NotificationService().initialize(); // no await

  runApp(const ProzyApp());
}

class ProzyApp extends StatelessWidget {
  const ProzyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Prozy',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.teal,
          primary: AppColors.teal,
          secondary: AppColors.black,
        ),
        textTheme: GoogleFonts.poppinsTextTheme(),
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.black,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: GoogleFonts.poppins(
            color: AppColors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.teal,
            foregroundColor: AppColors.white,
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.grey100),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.grey100),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.teal, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/role_selection': (context) => const RoleSelectionScreen(),
        '/admin_login': (context) => const AdminLoginScreen(),
        '/phone_auth': (context) => const PhoneAuthScreen(),
        '/otp_verify': (context) => const OtpVerifyScreen(),
        '/customer_onboarding': (context) => const CustomerOnboardingScreen(),
        '/professional_onboarding': (context) =>
            const ProfessionalOnboardingScreen(),
        '/pending_approval': (context) => const PendingApprovalScreen(),
        '/customer_home': (context) => const CustomerHomeScreen(),
        '/create_job': (context) => const CreateJobScreen(),
        '/serviceman_radar': (context) => const ServicemanHomeScreen(),
        '/job_detail': (context) => const JobDetailScreen(),
        '/job_tracking': (context) => const JobTrackingScreen(),
        '/provide_quote': (context) => const ProvideQuoteScreen(),
        '/complete_job': (context) => const ProvideQuoteScreen(),
        '/admin_home': (context) => const AdminHomeScreen(),
        '/admin_pro_detail': (context) => const AdminProfessionalDetailScreen(),
        '/admin_job_detail': (context) => const AdminJobDetailScreen(),
        '/admin_config': (context) => const AdminConfigScreen(),
        '/admin_finance': (context) => const AdminFinanceScreen(),
        '/admin_search': (context) => const AdminSearchScreen(),
      },
    );
  }
}
