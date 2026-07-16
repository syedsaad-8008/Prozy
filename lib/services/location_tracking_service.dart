import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/constants/app_constants.dart';

/// Professional-side location tracking service
/// Sends GPS updates every 30 seconds during active jobs
/// Singleton pattern ensures only one tracking session at a time
class LocationTrackingService {
  static final LocationTrackingService _instance =
      LocationTrackingService._internal();
  factory LocationTrackingService() => _instance;
  LocationTrackingService._internal();

  Timer? _trackingTimer;
  String? _activeJobId;
  bool _isTracking = false;
  StreamSubscription<DocumentSnapshot>? _jobStatusListener;

  final _firestore = FirebaseFirestore.instance;

  /// Start tracking for a specific job
  /// @param jobId - The job ID to track
  /// @throws Exception if location permission is denied
  Future<void> startTracking(String jobId) async {
    if (_isTracking && _activeJobId == jobId) {
      print('📍 Already tracking job: $jobId');
      return;
    }

    // Stop any existing tracking
    await stopTracking();

    // Check and request location permissions
    final hasPermission = await _checkLocationPermission();
    if (!hasPermission) {
      print('❌ Location permission denied');
      throw Exception(
          'Location permission denied. Please enable location access in settings.');
    }

    _activeJobId = jobId;
    _isTracking = true;

    print('📍 Starting location tracking for job: $jobId');

    // Send first update immediately
    await _updateLocation();

    // Then update every 30 seconds
    _trackingTimer = Timer.periodic(
      Duration(seconds: AppConstants.trackingIntervalSeconds),
      (_) => _updateLocation(),
    );

    // Listen for job status changes to auto-stop tracking
    _startJobStatusListener(jobId);
  }

  /// Stop tracking and cleanup resources
  Future<void> stopTracking() async {
    if (!_isTracking && _activeJobId == null) return;

    print('🛑 Stopping location tracking for job: $_activeJobId');

    _trackingTimer?.cancel();
    _trackingTimer = null;

    await _jobStatusListener?.cancel();
    _jobStatusListener = null;

    _activeJobId = null;
    _isTracking = false;
  }

  /// Check if currently tracking
  bool get isTracking => _isTracking;

  /// Get current tracking job ID
  String? get currentJobId => _activeJobId;

  /// Update professional's current location in Firestore
  Future<void> _updateLocation() async {
    if (_activeJobId == null || !_isTracking) return;

    try {
      // Get current position with high accuracy
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw TimeoutException('GPS timeout'),
      );

      // Update Firestore with new location
      await _firestore.collection('jobs').doc(_activeJobId).update({
        'servicemanLat': position.latitude,
        'servicemanLng': position.longitude,
        'lastLocationUpdate': FieldValue.serverTimestamp(),
      });

      print(
          '✅ Location updated: ${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}');
    } on TimeoutException catch (e) {
      print('⏱️ GPS timeout: $e');
      // Don't stop tracking, will retry in 30 seconds
    } catch (e) {
      print('❌ Location update failed: $e');
      // Don't stop tracking on single failure, will retry
    }
  }

  /// Listen to job status changes and auto-stop tracking when job completes
  void _startJobStatusListener(String jobId) {
    _jobStatusListener =
        _firestore.collection('jobs').doc(jobId).snapshots().listen((snapshot) {
      if (!snapshot.exists) {
        print('⚠️ Job $jobId not found, stopping tracking');
        stopTracking();
        return;
      }

      final data = snapshot.data();
      if (data == null) return;

      final status = data['status'] as String?;

      // Stop tracking when job is completed or cancelled
      if (status == AppConstants.statusCompleted ||
          status == AppConstants.statusCancelled) {
        print('🏁 Job $status, stopping tracking');
        stopTracking();
      }
    }, onError: (error) {
      print('❌ Job status listener error: $error');
    });
  }

  /// Check and request location permissions
  /// @return true if permission granted, false otherwise
  Future<bool> _checkLocationPermission() async {
    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print('⚠️ Location services are disabled');
        return false;
      }

      // Check current permission status
      LocationPermission permission = await Geolocator.checkPermission();

      // If denied, request permission
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print('⚠️ Location permission denied by user');
          return false;
        }
      }

      // Check for permanently denied
      if (permission == LocationPermission.deniedForever) {
        print('⚠️ Location permission permanently denied');
        return false;
      }

      return true;
    } catch (e) {
      print('❌ Permission check failed: $e');
      return false;
    }
  }

  /// Auto-start tracking based on job status
  /// Call this when job status changes
  /// @param jobId - The job ID
  /// @param status - Current job status
  Future<void> autoStartIfNeeded(String jobId, String status) async {
    try {
      // Start tracking when payment is verified or work starts
      if ((status == AppConstants.statusFeePaid ||
              status == AppConstants.statusWorkInProgress) &&
          !_isTracking) {
        await startTracking(jobId);
      }
      // Stop tracking when job completes or is cancelled
      else if ((status == AppConstants.statusCompleted ||
              status == AppConstants.statusCancelled) &&
          _activeJobId == jobId) {
        await stopTracking();
      }
    } catch (e) {
      print('❌ Auto-start tracking failed: $e');
    }
  }

  /// Check if there are any active jobs that need tracking
  /// Call this on app startup or when professional goes online
  Future<void> checkAndStartTracking() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      print('⚠️ No user logged in');
      return;
    }

    try {
      // Find jobs assigned to this professional that need tracking
      final snapshot = await _firestore
          .collection('jobs')
          .where('assignedTo', isEqualTo: uid)
          .where('status', whereIn: [
            AppConstants.statusFeePaid,
            AppConstants.statusWorkInProgress,
          ])
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final jobId = snapshot.docs.first.id;
        final status = snapshot.docs.first.data()['status'] as String;

        print('🔍 Found active job: $jobId with status: $status');
        await startTracking(jobId);
      } else {
        print('ℹ️ No active jobs requiring tracking');
      }
    } catch (e) {
      print('❌ Check and start tracking failed: $e');
    }
  }

  /// Manually send a location update (for testing or force update)
  Future<void> forceLocationUpdate() async {
    if (_activeJobId == null) {
      print('⚠️ No active tracking job');
      return;
    }
    await _updateLocation();
  }

  /// Get current location without updating Firestore (for testing)
  Future<Position?> getCurrentLocation() async {
    try {
      final hasPermission = await _checkLocationPermission();
      if (!hasPermission) return null;

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      return position;
    } catch (e) {
      print('❌ Get current location failed: $e');
      return null;
    }
  }

  /// Dispose all resources and stop tracking
  void dispose() {
    print('🗑️ Disposing LocationTrackingService');
    _trackingTimer?.cancel();
    _jobStatusListener?.cancel();
    _trackingTimer = null;
    _jobStatusListener = null;
    _activeJobId = null;
    _isTracking = false;
  }
}
