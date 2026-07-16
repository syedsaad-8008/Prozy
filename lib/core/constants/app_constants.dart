import 'dart:math';

class AppConstants {
  // Admin
  static const String adminEmail = 'prozy.main@gmail.com';

  // Job Categories
  static const String electrician = 'electrician';
  static const String plumber = 'plumber';
  static const String carpenter = 'carpenter';

  static const List<Map<String, String>> categories = [
    {
      'id': 'electrician',
      'label': 'Electrician',
      'icon': '⚡',
    },
    {
      'id': 'plumber',
      'label': 'Plumber',
      'icon': '🔧',
    },
    {
      'id': 'carpenter',
      'label': 'Carpenter',
      'icon': '🪚',
    },
  ];

  // Job Status
  static const String statusBroadcasting = 'broadcasting';
  static const String statusAcceptedPendingPayment = 'accepted_pending_payment';
  static const String statusFeePaid = 'fee_paid';
  static const String statusQuoteProvided = 'quote_provided';
  static const String statusWorkInProgress = 'work_in_progress';
  static const String statusCompleted = 'completed';
  static const String statusCancelled = 'cancelled';

  // Expanding Radius (minutes → km)
  static const Map<int, double> radiusExpansion = {
    5: 1.0,
    10: 3.0,
    15: 5.0,
  };

  // Roles
  static const String roleCustomer = 'customer';
  static const String roleProfessional = 'professional';
  static const String roleAdmin = 'admin';

  // Media limits
  static const int maxPhotos = 5;
  static const int maxVideos = 2;

  // ══════════════════════════════════════════════════════════
  // LOCATION TRACKING CONFIGURATION
  // ══════════════════════════════════════════════════════════

  /// GPS update interval for professionals (in seconds)
  /// Professionals send their location every 30 seconds to minimize battery usage
  static const int trackingIntervalSeconds = 30;

  /// Customer map refresh interval (in seconds)
  /// Customer's map updates every 10 seconds to show smooth movement
  static const int customerRefreshSeconds = 10;

  /// Average walking speed for ETA calculation (km/h)
  /// Used to estimate arrival time (4 km/h = typical walking speed)
  static const double walkingSpeedKmPerHour = 4.0;

  /// Map camera padding (in pixels)
  /// Padding around map bounds when showing both markers
  static const double mapCameraPadding = 100.0;

  /// Default map zoom level
  static const double defaultMapZoom = 14.0;

  /// Default map tilt (0 = top-down view)
  static const double defaultMapTilt = 0.0;

  /// Minimum distance to show tracking (in meters)
  /// If professional is closer than this, show "Professional has arrived" message
  static const double minimumTrackingDistance = 50.0;

  /// Maximum distance to show map (in km)
  /// If professional is farther than this, show "Professional is on the way" without map
  static const double maximumTrackingDistance = 50.0;

  /// Marker animation duration (milliseconds)
  /// How long it takes for professional marker to move to new position
  static const int markerAnimationDuration = 800;

  /// Camera animation duration (milliseconds)
  /// How long it takes for camera to adjust when markers move
  static const int cameraAnimationDuration = 1000;

  // ══════════════════════════════════════════════════════════
  // RATING SYSTEM CONFIGURATION
  // ══════════════════════════════════════════════════════════

  /// Minimum rating value (1 star)
  static const double minRating = 1.0;

  /// Maximum rating value (5 stars)
  static const double maxRating = 5.0;

  /// Default rating for new professionals
  static const double defaultRating = 0.0;

  /// Minimum reviews needed to show rating
  /// If professional has fewer reviews, show "New Professional"
  static const int minReviewsForRating = 3;

  // ══════════════════════════════════════════════════════════
  // HELPER METHODS
  // ══════════════════════════════════════════════════════════

  /// Get category icon by ID
  static String getCategoryIcon(String categoryId) {
    final category = categories.firstWhere(
      (cat) => cat['id'] == categoryId,
      orElse: () => {'icon': '🔨'},
    );
    return category['icon']!;
  }

  /// Get category label by ID
  static String getCategoryLabel(String categoryId) {
    final category = categories.firstWhere(
      (cat) => cat['id'] == categoryId,
      orElse: () => {'label': 'Professional'},
    );
    return category['label']!;
  }

  /// Calculate ETA in minutes based on distance
  /// @param distanceKm - Distance in kilometers
  /// @return Estimated time in minutes
  static int calculateETA(double distanceKm) {
    if (distanceKm <= 0) return 0;
    final hours = distanceKm / walkingSpeedKmPerHour;
    return (hours * 60).ceil(); // Convert to minutes and round up
  }

  /// Format distance for display
  /// @param distanceKm - Distance in kilometers
  /// @return Formatted string (e.g., "2.3 km" or "450 m")
  static String formatDistance(double distanceKm) {
    if (distanceKm < 1.0) {
      final meters = (distanceKm * 1000).round();
      return '$meters m';
    }
    return '${distanceKm.toStringAsFixed(1)} km';
  }

  /// Format ETA for display
  /// @param minutes - ETA in minutes
  /// @return Formatted string (e.g., "5 mins" or "1 hour 20 mins")
  static String formatETA(int minutes) {
    if (minutes < 1) return 'Arriving now';
    if (minutes < 60) return '$minutes min';

    final hours = minutes ~/ 60;
    final mins = minutes % 60;

    if (mins == 0) return '$hours ${hours == 1 ? 'hour' : 'hours'}';
    return '$hours ${hours == 1 ? 'hr' : 'hrs'} $mins min';
  }

  /// Check if tracking should be shown based on distance
  /// @param distanceKm - Distance in kilometers
  /// @return true if map should be shown, false otherwise
  static bool shouldShowTracking(double distanceKm) {
    return distanceKm >= (minimumTrackingDistance / 1000) &&
        distanceKm <= maximumTrackingDistance;
  }

  /// Format rating for display
  /// @param rating - Rating value (0-5)
  /// @param reviewCount - Number of reviews
  /// @return Formatted string (e.g., "4.8" or "New")
  static String formatRating(double rating, int reviewCount) {
    if (reviewCount < minReviewsForRating) {
      return 'New';
    }
    return rating.toStringAsFixed(1);
  }

  // ══════════════════════════════════════════════════════════
  // PROZY ID GENERATOR
  // ══════════════════════════════════════════════════════════

  /// Generate unique Prozy ID for users
  /// Excludes I, O, 1, 0 to avoid confusion
  /// @param role - User role (customer or professional)
  /// @return Unique ID (e.g., "CUS-A3B7" or "PRO-K9L2")
  static String generateProzyId(String role) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    final code =
        List.generate(4, (_) => chars[random.nextInt(chars.length)]).join();
    final prefix = role == roleProfessional ? 'PRO' : 'CUS';
    return '$prefix-$code';
  }
}
