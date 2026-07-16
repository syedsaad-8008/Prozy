import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';

/// Professional detail card showing name, phone, rating, distance, and ETA
/// Updates in real-time as professional moves
class ProfessionalDetailCard extends StatefulWidget {
  final String jobId;
  final String professionalId;

  const ProfessionalDetailCard({
    super.key,
    required this.jobId,
    required this.professionalId,
  });

  @override
  State<ProfessionalDetailCard> createState() => _ProfessionalDetailCardState();
}

class _ProfessionalDetailCardState extends State<ProfessionalDetailCard> {
  StreamSubscription<DocumentSnapshot>? _jobSubscription;
  StreamSubscription<DocumentSnapshot>? _userSubscription;

  // Professional info
  String? _professionalName;
  String? _professionalPhone;
  String? _professionalTrade;
  double _professionalRating = 0.0;
  int _professionalReviewCount = 0;

  // Location data
  double? _professionalLat;
  double? _professionalLng;
  double? _customerLat;
  double? _customerLng;

  // Calculated values
  double _distance = 0.0;
  int _eta = 0;

  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProfessionalDetails();
    _listenToLocationUpdates();
  }

  @override
  void dispose() {
    _jobSubscription?.cancel();
    _userSubscription?.cancel();
    super.dispose();
  }

  /// Load professional details from Firestore
  Future<void> _loadProfessionalDetails() async {
    _userSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.professionalId)
        .snapshots()
        .listen((snapshot) {
      if (!snapshot.exists || !mounted) return;

      final data = snapshot.data()!;

      setState(() {
        _professionalName = data['name'] as String?;
        _professionalPhone = data['phone'] as String?;
        _professionalTrade = data['trade'] as String?;
        _professionalRating = (data['rating'] as num?)?.toDouble() ?? 0.0;
        _professionalReviewCount = data['reviewCount'] as int? ?? 0;
        _loading = false;
      });
    });
  }

  /// Listen to location updates from job document
  void _listenToLocationUpdates() {
    _jobSubscription = FirebaseFirestore.instance
        .collection('jobs')
        .doc(widget.jobId)
        .snapshots()
        .listen((snapshot) {
      if (!snapshot.exists || !mounted) return;

      final data = snapshot.data()!;

      // Get customer location
      final customerLat = data['lat'] as double?;
      final customerLng = data['lng'] as double?;

      // Get professional location
      final professionalLat = data['servicemanLat'] as double?;
      final professionalLng = data['servicemanLng'] as double?;

      if (customerLat != null &&
          customerLng != null &&
          professionalLat != null &&
          professionalLng != null) {
        setState(() {
          _customerLat = customerLat;
          _customerLng = customerLng;
          _professionalLat = professionalLat;
          _professionalLng = professionalLng;
        });

        _calculateDistanceAndETA();
      }
    });
  }

  /// Calculate distance and ETA
  void _calculateDistanceAndETA() {
    if (_professionalLat == null ||
        _professionalLng == null ||
        _customerLat == null ||
        _customerLng == null) {
      return;
    }

    try {
      // Calculate distance in meters
      final distanceInMeters = Geolocator.distanceBetween(
        _professionalLat!,
        _professionalLng!,
        _customerLat!,
        _customerLng!,
      );

      // Convert to kilometers
      final distanceInKm = distanceInMeters / 1000;

      // Calculate ETA using AppConstants
      final etaInMinutes = AppConstants.calculateETA(distanceInKm);

      setState(() {
        _distance = distanceInKm;
        _eta = etaInMinutes;
      });
    } catch (e) {
      print('Error calculating distance: $e');
    }
  }

  /// Make phone call
  Future<void> _makePhoneCall(String phone) async {
    final uri = Uri.parse('tel:$phone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    } catch (e) {
      print('Could not launch phone call: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Center(
          child: CircularProgressIndicator(
            color: AppColors.teal,
            strokeWidth: 2,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Professional Name & Trade with Call Button
          Row(
            children: [
              // Trade Icon
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.tealLight,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    AppConstants.getCategoryIcon(_professionalTrade ?? ''),
                    style: const TextStyle(fontSize: 28),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Name & Trade
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _professionalName ?? 'Professional',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppConstants.getCategoryLabel(_professionalTrade ?? ''),
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: AppColors.grey500,
                      ),
                    ),
                  ],
                ),
              ),
              // Call Button
              if (_professionalPhone != null)
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: AppColors.teal,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(
                      Icons.phone_rounded,
                      color: AppColors.white,
                      size: 22,
                    ),
                    onPressed: () => _makePhoneCall(_professionalPhone!),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 16),

          // Rating
          if (_professionalReviewCount >= AppConstants.minReviewsForRating) ...[
            Row(
              children: [
                ...List.generate(5, (index) {
                  return Icon(
                    index < _professionalRating.round()
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: const Color(0xFFF39C12),
                    size: 20,
                  );
                }),
                const SizedBox(width: 8),
                Text(
                  '${_professionalRating.toStringAsFixed(1)} ($_professionalReviewCount reviews)',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppColors.grey700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ] else ...[
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.info.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'New Professional',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.info,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // Distance & ETA
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.tealLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                // Distance
                Expanded(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: AppColors.teal,
                        size: 24,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppConstants.formatDistance(_distance),
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.teal,
                        ),
                      ),
                      Text(
                        'away',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppColors.grey500,
                        ),
                      ),
                    ],
                  ),
                ),

                // Divider
                Container(
                  width: 1,
                  height: 50,
                  color: AppColors.grey100,
                ),

                // ETA
                Expanded(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.access_time_rounded,
                        color: AppColors.teal,
                        size: 24,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppConstants.formatETA(_eta),
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.teal,
                        ),
                      ),
                      Text(
                        'ETA',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppColors.grey500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Status Indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Professional is on the way',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppColors.grey500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
