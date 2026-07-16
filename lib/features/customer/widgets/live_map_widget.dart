import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../screens/fullscreen_tracking_screen.dart';
import 'dart:math' as math;

/// Embedded live map widget with customer and professional markers
/// Updates every 10 seconds, shows "Expand to Fullscreen" button
class LiveMapWidget extends StatefulWidget {
  final String jobId;
  final double customerLat;
  final double customerLng;

  const LiveMapWidget({
    super.key,
    required this.jobId,
    required this.customerLat,
    required this.customerLng,
  });

  @override
  State<LiveMapWidget> createState() => _LiveMapWidgetState();
}

class _LiveMapWidgetState extends State<LiveMapWidget> {
  GoogleMapController? _mapController;
  StreamSubscription<DocumentSnapshot>? _jobSubscription;

  // Professional location
  double? _professionalLat;
  double? _professionalLng;
  double? _previousLat;
  double? _previousLng;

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

        // Update markers and camera
        _updateMapMarkersAndCamera();
      }
    });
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
          infoWindow: const InfoWindow(title: 'Professional'),
        ),
      };

      // Dotted route line between markers
      _polylines = {
        Polyline(
          polylineId: const PolylineId('route'),
          points: [customerPosition, professionalPosition],
          color: AppColors.teal,
          width: 3,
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

  /// Open fullscreen tracking screen
  void _openFullscreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullscreenTrackingScreen(
          jobId: widget.jobId,
          customerLat: widget.customerLat,
          customerLng: widget.customerLng,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 250,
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            // Google Map
            GoogleMap(
              initialCameraPosition: CameraPosition(
                target: LatLng(widget.customerLat, widget.customerLng),
                zoom: AppConstants.defaultMapZoom,
              ),
              markers: _markers,
              polylines: _polylines,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              compassEnabled: false,
              onMapCreated: (controller) {
                _mapController = controller;
                setState(() => _mapReady = true);
                _updateMapMarkersAndCamera();
              },
            ),

            // Expand to Fullscreen Button (Overlay)
            Positioned(
              top: 12,
              right: 12,
              child: Material(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
                elevation: 4,
                child: InkWell(
                  onTap: _openFullscreen,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.fullscreen_rounded,
                          color: AppColors.teal,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Expand',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.teal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Loading indicator (shown until map is ready)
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
          ],
        ),
      ),
    );
  }
}
