import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import 'dart:math' as math;

/// Full-screen tracking view with larger map and better controls
/// Animated marker movements and distance + ETA overlay
class FullscreenTrackingScreen extends StatefulWidget {
  final String jobId;
  final double customerLat;
  final double customerLng;

  const FullscreenTrackingScreen({
    super.key,
    required this.jobId,
    required this.customerLat,
    required this.customerLng,
  });

  @override
  State<FullscreenTrackingScreen> createState() =>
      _FullscreenTrackingScreenState();
}

class _FullscreenTrackingScreenState extends State<FullscreenTrackingScreen> {
  GoogleMapController? _mapController;
  StreamSubscription<DocumentSnapshot>? _jobSubscription;

  // Professional location
  double? _professionalLat;
  double? _professionalLng;
  double? _previousLat;
  double? _previousLng;

  // Calculated values
  double _distance = 0.0;
  int _eta = 0;

  // Map state
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    _listenToLocationUpdates();
  }

  @override
  void dispose() {
    _mapController?.dispose();
    _jobSubscription?.cancel();
    super.dispose();
  }

  /// Listen to job document for location updates
  void _listenToLocationUpdates() {
    _jobSubscription = FirebaseFirestore.instance
        .collection('jobs')
        .doc(widget.jobId)
        .snapshots()
        .listen((snapshot) {
      if (!snapshot.exists || !mounted) return;

      final data = snapshot.data()!;

      // Get professional's current location
      final newLat = data['servicemanLat'] as double?;
      final newLng = data['servicemanLng'] as double?;

      if (newLat != null && newLng != null) {
        setState(() {
          _previousLat = _professionalLat;
          _previousLng = _professionalLng;
          _professionalLat = newLat;
          _professionalLng = newLng;
        });

        // Calculate distance and ETA
        _calculateDistanceAndETA();

        // Update markers and camera
        _updateMapMarkersAndCamera();
      }
    });
  }

  /// Calculate distance and ETA
  void _calculateDistanceAndETA() {
    if (_professionalLat == null || _professionalLng == null) return;

    try {
      // Calculate distance in meters
      final distanceInMeters = Geolocator.distanceBetween(
        _professionalLat!,
        _professionalLng!,
        widget.customerLat,
        widget.customerLng,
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

  /// Update map markers, polyline, and camera position
  void _updateMapMarkersAndCamera() {
    if (_professionalLat == null || _professionalLng == null) return;

    final professionalPosition = LatLng(_professionalLat!, _professionalLng!);
    final customerPosition = LatLng(widget.customerLat, widget.customerLng);

    setState(() {
      _markers = {
        // Customer marker (blue house icon)
        Marker(
          markerId: const MarkerId('customer'),
          position: customerPosition,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueBlue,
          ),
          infoWindow: const InfoWindow(title: 'Your Location'),
        ),
        // Professional marker (teal/cyan icon)
        Marker(
          markerId: const MarkerId('professional'),
          position: professionalPosition,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueCyan,
          ),
          infoWindow: InfoWindow(
            title: 'Professional',
            snippet: '${AppConstants.formatDistance(_distance)} away',
          ),
        ),
      };

      // Dotted route line between markers
      _polylines = {
        Polyline(
          polylineId: const PolylineId('route'),
          points: [customerPosition, professionalPosition],
          color: AppColors.teal,
          width: 4,
          patterns: [
            PatternItem.dash(20),
            PatternItem.gap(10),
          ],
        ),
      };
    });

    // Animate camera to show both markers
    if (_mapController != null && _mapReady) {
      _animateCameraToFitMarkers();
    }
  }

  /// Animate camera to fit both markers with padding
  void _animateCameraToFitMarkers() {
    if (_professionalLat == null || _professionalLng == null) return;

    try {
      final bounds = LatLngBounds(
        southwest: LatLng(
          math.min(_professionalLat!, widget.customerLat),
          math.min(_professionalLng!, widget.customerLng),
        ),
        northeast: LatLng(
          math.max(_professionalLat!, widget.customerLat),
          math.max(_professionalLng!, widget.customerLng),
        ),
      );

      _mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(
          bounds,
          AppConstants.mapCameraPadding,
        ),
      );
    } catch (e) {
      print('Error animating camera: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Full-Screen Google Map
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: LatLng(widget.customerLat, widget.customerLng),
              zoom: AppConstants.defaultMapZoom,
            ),
            markers: _markers,
            polylines: _polylines,
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: true,
            mapToolbarEnabled: false,
            compassEnabled: true,
            onMapCreated: (controller) {
              _mapController = controller;
              setState(() => _mapReady = true);
              _updateMapMarkersAndCamera();
            },
          ),

          // Loading indicator
          if (!_mapReady)
            Container(
              color: AppColors.background,
              child: const Center(
                child: CircularProgressIndicator(
                  color: AppColors.teal,
                  strokeWidth: 2,
                ),
              ),
            ),

          // Top Bar with Close Button
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 8,
                left: 16,
                right: 16,
                bottom: 16,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.4),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Row(
                children: [
                  // Close Button
                  Material(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                    elevation: 4,
                    child: InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        child: const Icon(
                          Icons.close_rounded,
                          color: AppColors.black,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Title
                  Expanded(
                    child: Material(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      elevation: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Text(
                          'Tracking Professional',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.black,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Distance & ETA Card
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Material(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
              elevation: 8,
              child: Container(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    // Distance
                    Expanded(
                      child: Column(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            color: AppColors.teal,
                            size: 28,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppConstants.formatDistance(_distance),
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.teal,
                            ),
                          ),
                          Text(
                            'away',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.grey500,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Divider
                    Container(
                      width: 1,
                      height: 60,
                      color: AppColors.grey100,
                    ),

                    // ETA
                    Expanded(
                      child: Column(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            color: AppColors.teal,
                            size: 28,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppConstants.formatETA(_eta),
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.teal,
                            ),
                          ),
                          Text(
                            'ETA',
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}
