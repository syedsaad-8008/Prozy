import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:io';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../services/firestore_service.dart';
import '../../../services/storage_service.dart';
import '../../../services/location_service.dart';
import '../../../models/job_model.dart';

class CreateJobScreen extends StatefulWidget {
  const CreateJobScreen({super.key});

  @override
  State<CreateJobScreen> createState() => _CreateJobScreenState();
}

class _CreateJobScreenState extends State<CreateJobScreen> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();

  // New address field controllers
  final _houseNoController = TextEditingController();
  final _streetController = TextEditingController();
  final _landmarkController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _cityController = TextEditingController();

  final _firestoreService = FirestoreService();
  final _storageService = StorageService();
  final _locationService = LocationService();
  final _picker = ImagePicker();

  String _category = '';
  final List<File> _photos = [];
  final List<File> _videos = [];
  Position? _position;
  bool _loading = false;
  bool _gettingLocation = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args != null && _category.isEmpty) {
      _category = args as String;
    }
  }

  String get _categoryLabel {
    switch (_category) {
      case 'electrician':
        return 'Electrician';
      case 'plumber':
        return 'Plumber';
      case 'carpenter':
        return 'Carpenter';
      default:
        return _category;
    }
  }

  IconData get _categoryIcon {
    switch (_category) {
      case 'electrician':
        return Icons.electric_bolt_rounded;
      case 'plumber':
        return Icons.plumbing_rounded;
      case 'carpenter':
        return Icons.handyman_rounded;
      default:
        return Icons.build_rounded;
    }
  }

  Color get _categoryColor {
    switch (_category) {
      case 'electrician':
        return const Color(0xFFF39C12);
      case 'plumber':
        return const Color(0xFF2980B9);
      case 'carpenter':
        return const Color(0xFF8B4513);
      default:
        return AppColors.teal;
    }
  }

  Future<void> _pickPhotos() async {
    if (_photos.length >= AppConstants.maxPhotos) {
      _showSnack('Maximum ${AppConstants.maxPhotos} photos allowed');
      return;
    }
    final picked = await _picker.pickMultiImage(imageQuality: 75);
    if (picked.isNotEmpty) {
      final remaining = AppConstants.maxPhotos - _photos.length;
      final toAdd = picked.take(remaining).map((e) => File(e.path)).toList();
      setState(() => _photos.addAll(toAdd));
    }
  }

  Future<void> _pickVideo() async {
    if (_videos.length >= AppConstants.maxVideos) {
      _showSnack('Maximum ${AppConstants.maxVideos} videos allowed');
      return;
    }
    final picked = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(minutes: 3),
    );
    if (picked != null) {
      setState(() => _videos.add(File(picked.path)));
    }
  }

  Future<void> _getLocation() async {
    setState(() {
      _gettingLocation = true;
      _error = null;
    });

    try {
      // Get GPS position
      final position = await _locationService.getCurrentPosition();

      if (position == null) {
        setState(() => _gettingLocation = false);
        _showSnack('Could not get location. Please enter address manually.');
        return;
      }

      setState(() => _position = position);

      // Reverse geocode to get address
      try {
        List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );

        if (placemarks.isNotEmpty) {
          final place = placemarks.first;

          setState(() {
            // Auto-fill street (combines street + subLocality)
            final streetParts = [
              place.street,
              place.subLocality,
            ].where((e) => e != null && e.isNotEmpty).toList();
            _streetController.text = streetParts.join(', ');

            // Auto-fill pincode
            if (place.postalCode != null && place.postalCode!.isNotEmpty) {
              _pincodeController.text = place.postalCode!;
            }

            // Auto-fill city (locality or subAdministrativeArea)
            final city = place.locality ?? place.subAdministrativeArea ?? '';
            if (city.isNotEmpty) {
              _cityController.text = city;
            }

            _gettingLocation = false;
          });

          _showSnack('Location captured! Please add house number.');
        } else {
          setState(() => _gettingLocation = false);
          _showSnack('GPS captured. Please fill in address details manually.');
        }
      } catch (e) {
        setState(() => _gettingLocation = false);
        _showSnack('GPS captured. Please fill in address details manually.');
      }
    } catch (e) {
      setState(() {
        _gettingLocation = false;
        _error = 'Failed to get location. Please try again.';
      });
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.poppins(fontSize: 13)),
        backgroundColor: AppColors.black,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _submitJob() async {
    final title = _titleController.text.trim();
    final desc = _descController.text.trim();
    final houseNo = _houseNoController.text.trim();
    final street = _streetController.text.trim();
    final landmark = _landmarkController.text.trim();
    final pincode = _pincodeController.text.trim();
    final city = _cityController.text.trim();

    // Validation
    if (title.isEmpty) {
      setState(() => _error = 'Please enter a title for the job');
      return;
    }
    if (desc.isEmpty) {
      setState(() => _error = 'Please describe the issue');
      return;
    }
    if (houseNo.isEmpty) {
      setState(() => _error = 'Please enter your house/flat number');
      return;
    }
    if (street.isEmpty) {
      setState(() => _error = 'Please enter your street/area');
      return;
    }
    if (pincode.isEmpty) {
      setState(() => _error = 'Please enter your pincode');
      return;
    }
    if (city.isEmpty) {
      setState(() => _error = 'Please enter your city');
      return;
    }
    if (_position == null) {
      setState(() => _error = 'Please tap GPS button to capture your location');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final jobId = DateTime.now().millisecondsSinceEpoch.toString();

      // Upload media
      List<String> mediaUrls = [];
      if (_photos.isNotEmpty) {
        final photoUrls = await _storageService.uploadJobMedia(
          jobId: jobId,
          files: _photos,
        );
        mediaUrls.addAll(photoUrls);
      }
      if (_videos.isNotEmpty) {
        final videoUrls = await _storageService.uploadJobMedia(
          jobId: jobId,
          files: _videos,
        );
        mediaUrls.addAll(videoUrls);
      }

      // Build full address string
      final fullAddress = [
        houseNo,
        street,
        if (landmark.isNotEmpty) landmark,
        city,
        pincode,
      ].join(', ');

      // Create job
      final job = JobModel(
        jobId: jobId,
        customerId: uid,
        category: _category,
        title: title,
        description: desc,
        mediaUrls: mediaUrls,
        lat: _position!.latitude,
        lng: _position!.longitude,
        address: fullAddress,
        status: AppConstants.statusBroadcasting,
        createdAt: DateTime.now(),
      );

      await _firestoreService.createJob(job);

      if (!mounted) return;
      _showSnack('Job posted! Finding professionals near you...');
      Navigator.pop(context);
    } catch (e) {
      setState(() {
        _error = 'Failed to post job. Check your connection.';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _houseNoController.dispose();
    _streetController.dispose();
    _landmarkController.dispose();
    _pincodeController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        title: const Text('Post a Job'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              // Category badge
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _categoryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_categoryIcon, color: _categoryColor, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      _categoryLabel,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _categoryColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Title
              _Label('Job Title'),
              const SizedBox(height: 8),
              TextField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                style: GoogleFonts.poppins(fontSize: 14),
                decoration: const InputDecoration(
                  hintText: 'e.g. Fan not working in bedroom',
                ),
              ),
              const SizedBox(height: 20),

              // Description
              _Label('Describe the Issue'),
              const SizedBox(height: 8),
              TextField(
                controller: _descController,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: GoogleFonts.poppins(fontSize: 14),
                decoration: const InputDecoration(
                  hintText:
                      'Explain the problem in detail. When did it start? What have you tried?',
                ),
              ),
              const SizedBox(height: 20),

              // Photos
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Label(
                      'Photos (${_photos.length}/${AppConstants.maxPhotos})'),
                  if (_photos.isNotEmpty)
                    GestureDetector(
                      onTap: _pickPhotos,
                      child: Text(
                        '+ Add more',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.teal,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (_photos.isEmpty)
                _MediaUploadBox(
                  icon: Icons.add_photo_alternate_outlined,
                  label: 'Add Photos',
                  sublabel: 'Up to ${AppConstants.maxPhotos} photos',
                  onTap: _pickPhotos,
                )
              else
                SizedBox(
                  height: 90,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _photos.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      if (index == _photos.length) {
                        if (_photos.length < AppConstants.maxPhotos) {
                          return GestureDetector(
                            onTap: _pickPhotos,
                            child: Container(
                              width: 90,
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.grey100),
                              ),
                              child: const Icon(
                                Icons.add_rounded,
                                color: AppColors.grey300,
                              ),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      }
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              _photos[index],
                              width: 90,
                              height: 90,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => _photos.removeAt(index)),
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: const BoxDecoration(
                                  color: AppColors.error,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              const SizedBox(height: 20),

              // Videos
              _Label('Videos (${_videos.length}/${AppConstants.maxVideos})'),
              const SizedBox(height: 8),
              if (_videos.isEmpty)
                _MediaUploadBox(
                  icon: Icons.videocam_outlined,
                  label: 'Add Videos',
                  sublabel:
                      'Up to ${AppConstants.maxVideos} videos, max 3 min each',
                  onTap: _pickVideo,
                )
              else
                Column(
                  children: [
                    ..._videos.asMap().entries.map((entry) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.grey100),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.videocam_rounded,
                                  color: AppColors.teal, size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Video ${entry.key + 1}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    color: AppColors.black,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _videos.removeAt(entry.key)),
                                child: const Icon(Icons.close_rounded,
                                    color: AppColors.error, size: 20),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    if (_videos.length < AppConstants.maxVideos)
                      GestureDetector(
                        onTap: _pickVideo,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border:
                                Border.all(color: AppColors.teal, width: 1.5),
                          ),
                          child: Center(
                            child: Text(
                              '+ Add another video',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: AppColors.teal,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 24),

              // ── NEW ADDRESS SECTION ──
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Label('Your Location'),
                  GestureDetector(
                    onTap: _gettingLocation ? null : _getLocation,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _position != null
                            ? AppColors.teal.withOpacity(0.1)
                            : AppColors.tealLight,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _position != null
                              ? AppColors.teal
                              : AppColors.grey100,
                        ),
                      ),
                      child: _gettingLocation
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.teal,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Getting GPS...',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    color: AppColors.teal,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _position != null
                                      ? Icons.check_circle_rounded
                                      : Icons.gps_fixed_rounded,
                                  color: _position != null
                                      ? AppColors.success
                                      : AppColors.teal,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _position != null
                                      ? 'GPS Captured'
                                      : 'Use GPS',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    color: _position != null
                                        ? AppColors.success
                                        : AppColors.teal,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // House/Flat Number *
              TextField(
                controller: _houseNoController,
                textCapitalization: TextCapitalization.words,
                style: GoogleFonts.poppins(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'House / Flat Number *',
                  hintStyle: GoogleFonts.poppins(
                    fontSize: 14,
                    color: AppColors.grey300,
                  ),
                  prefixIcon: const Icon(Icons.home_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 12),

              // Street / Area *
              TextField(
                controller: _streetController,
                textCapitalization: TextCapitalization.words,
                style: GoogleFonts.poppins(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Street / Area *',
                  hintStyle: GoogleFonts.poppins(
                    fontSize: 14,
                    color: AppColors.grey300,
                  ),
                  prefixIcon: const Icon(Icons.map_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 12),

              // Landmark (optional)
              TextField(
                controller: _landmarkController,
                textCapitalization: TextCapitalization.words,
                style: GoogleFonts.poppins(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Landmark (optional)',
                  hintStyle: GoogleFonts.poppins(
                    fontSize: 14,
                    color: AppColors.grey300,
                  ),
                  prefixIcon:
                      const Icon(Icons.location_city_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 12),

              // Pincode & City (side by side)
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _pincodeController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      style: GoogleFonts.poppins(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Pincode *',
                        counterText: '',
                        hintStyle: GoogleFonts.poppins(
                          fontSize: 14,
                          color: AppColors.grey300,
                        ),
                        prefixIcon: const Icon(Icons.pin_outlined, size: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _cityController,
                      textCapitalization: TextCapitalization.words,
                      style: GoogleFonts.poppins(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'City *',
                        hintStyle: GoogleFonts.poppins(
                          fontSize: 14,
                          color: AppColors.grey300,
                        ),
                        prefixIcon:
                            const Icon(Icons.location_on_outlined, size: 20),
                      ),
                    ),
                  ),
                ],
              ),

              // Error
              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                  onPressed: _loading ? null : _submitJob,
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
                          'Post Job',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Shared widgets ────────────────────────────────────────

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.grey700,
      ),
    );
  }
}

class _MediaUploadBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sublabel;
  final VoidCallback onTap;

  const _MediaUploadBox({
    required this.icon,
    required this.label,
    required this.sublabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.grey100, width: 1.5),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.grey300, size: 32),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.grey700,
              ),
            ),
            Text(
              sublabel,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.grey300,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
