import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../models/job_model.dart';
import '../../../services/location_service.dart';

class ServicemanHomeScreen extends StatefulWidget {
  const ServicemanHomeScreen({super.key});

  @override
  State<ServicemanHomeScreen> createState() => _ServicemanHomeScreenState();
}

class _ServicemanHomeScreenState extends State<ServicemanHomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _currentIndex,
        children: const [
          _RadarTab(),
          _PipelineTab(),
          _ServicemanProfileTab(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavItem(
                  icon: Icons.radar_rounded,
                  label: 'Radar',
                  active: _currentIndex == 0,
                  onTap: () => setState(() => _currentIndex = 0),
                ),
                _NavItem(
                  icon: Icons.work_rounded,
                  label: 'Pipeline',
                  active: _currentIndex == 1,
                  onTap: () => setState(() => _currentIndex = 1),
                ),
                _NavItem(
                  icon: Icons.person_rounded,
                  label: 'Profile',
                  active: _currentIndex == 2,
                  onTap: () => setState(() => _currentIndex = 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Radar Tab ─────────────────────────────────────────────

class _RadarTab extends StatefulWidget {
  const _RadarTab();

  @override
  State<_RadarTab> createState() => _RadarTabState();
}

class _RadarTabState extends State<_RadarTab> {
  final _locationService = LocationService();
  Position? _position;
  bool _isOnline = false;
  bool _loadingLocation = false;
  String? _trade;
  final _uid = FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _loadOnlineStatus();
  }

  Future<void> _loadOnlineStatus() async {
    if (_uid == null) return;
    final doc =
        await FirebaseFirestore.instance.collection('users').doc(_uid).get();
    if (mounted) {
      setState(() {
        _isOnline = doc.data()?['isActive'] ?? false;
        _trade = doc.data()?['trade'];
      });
      if (_isOnline) _getLocation();
    }
  }

  Future<void> _toggleOnline() async {
    if (_uid == null) return;

    if (!_isOnline) {
      setState(() => _loadingLocation = true);
      final position = await _locationService.getCurrentPosition();
      if (position == null) {
        setState(() => _loadingLocation = false);
        _showSnack('Could not get location. Enable GPS and try again.');
        return;
      }
      setState(() {
        _position = position;
        _isOnline = true;
        _loadingLocation = false;
      });
      await FirebaseFirestore.instance.collection('users').doc(_uid).update({
        'isActive': true,
        'location': {
          'lat': position.latitude,
          'lng': position.longitude,
        },
      });
    } else {
      setState(() => _isOnline = false);
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .update({'isActive': false});
    }
  }

  Future<void> _getLocation() async {
    final position = await _locationService.getCurrentPosition();
    if (mounted) setState(() => _position = position);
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

  List<JobModel> _filterJobsInRadius(List<JobModel> jobs) {
    if (_position == null) return [];
    return jobs.where((job) {
      if (job.declinedBy.contains(_uid)) return false;
      if (_trade != null && job.category != _trade) return false;
      final distance = _locationService.getDistanceInKm(
        startLat: _position!.latitude,
        startLng: _position!.longitude,
        endLat: job.lat,
        endLng: job.lng,
      );
      return distance <= job.currentRadius;
    }).toList()
      ..sort((a, b) {
        final distA = _locationService.getDistanceInKm(
          startLat: _position!.latitude,
          startLng: _position!.longitude,
          endLat: a.lat,
          endLng: a.lng,
        );
        final distB = _locationService.getDistanceInKm(
          startLat: _position!.latitude,
          startLng: _position!.longitude,
          endLat: b.lat,
          endLng: b.lng,
        );
        return distA.compareTo(distB);
      });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            color: AppColors.white,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Job Radar',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    Text(
                      _isOnline
                          ? 'Showing jobs near you'
                          : 'Go online to see jobs',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color:
                            _isOnline ? AppColors.success : AppColors.grey500,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: _loadingLocation ? null : _toggleOnline,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: _isOnline ? AppColors.success : AppColors.grey100,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: _loadingLocation
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _isOnline
                                      ? AppColors.white
                                      : AppColors.grey300,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _isOnline ? 'Online' : 'Offline',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _isOnline
                                      ? AppColors.white
                                      : AppColors.grey500,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),

          // Jobs list
          Expanded(
            child: !_isOnline
                ? _OfflineState(onGoOnline: _toggleOnline)
                : StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('jobs')
                        .where('status',
                            isEqualTo: AppConstants.statusBroadcasting)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                              color: AppColors.teal, strokeWidth: 2),
                        );
                      }

                      final allJobs = snapshot.data?.docs
                              .map((doc) => JobModel.fromFirestore(doc))
                              .toList() ??
                          [];

                      final nearbyJobs = _filterJobsInRadius(allJobs);

                      if (nearbyJobs.isEmpty) {
                        return _NoJobsState();
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: nearbyJobs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final job = nearbyJobs[index];
                          final distance = _position != null
                              ? _locationService.getDistanceInKm(
                                  startLat: _position!.latitude,
                                  startLng: _position!.longitude,
                                  endLat: job.lat,
                                  endLng: job.lng,
                                )
                              : 0.0;
                          return _RadarJobCard(
                            job: job,
                            distance: distance,
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Radar Job Card ────────────────────────────────────────

class _RadarJobCard extends StatelessWidget {
  final JobModel job;
  final double distance;

  const _RadarJobCard({required this.job, required this.distance});

  IconData get _icon {
    switch (job.category) {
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

  Color get _color {
    switch (job.category) {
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

  String get _timeAgo {
    final diff = DateTime.now().difference(job.createdAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }

  // ✅ NEW: Extract only city/area from full address
  String get _safeAddress {
    // Address format: "House, Street, Landmark, City, Pincode"
    // Show only "City area" before payment
    final parts = job.address.split(',').map((e) => e.trim()).toList();

    if (parts.length >= 2) {
      // Return last 2 parts (City, Pincode) or just City
      return parts.length >= 4 ? '${parts[parts.length - 2]} area' : parts.last;
    }

    return 'Nearby area';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(
        context,
        '/job_detail',
        arguments: job.jobId,
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: _color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_icon, color: _color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.title,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.black,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        job.category[0].toUpperCase() +
                            job.category.substring(1),
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.grey500,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.tealLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${distance.toStringAsFixed(1)} km',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.teal,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _timeAgo,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppColors.grey300,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              job.description,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppColors.grey700,
                height: 1.4,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 14, color: AppColors.grey300),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _safeAddress, // ✅ CHANGED: Only show city/area, not full address
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.grey500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (job.mediaUrls.isNotEmpty) ...[
                  const Icon(Icons.photo_library_outlined,
                      size: 14, color: AppColors.grey300),
                  const SizedBox(width: 4),
                  Text(
                    '${job.mediaUrls.length} media',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.grey500,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Pipeline Tab ──────────────────────────────────────────

class _PipelineTab extends StatelessWidget {
  const _PipelineTab();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Text(
              'My Pipeline',
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
          ),
          Expanded(
            child: uid == null
                ? const Center(child: Text('Not logged in'))
                : StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('jobs')
                        .where('assignedTo', isEqualTo: uid)
                        .where('status', whereNotIn: [
                      AppConstants.statusBroadcasting,
                      AppConstants.statusCancelled,
                    ]).snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                              color: AppColors.teal, strokeWidth: 2),
                        );
                      }

                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.work_outline_rounded,
                                  color: AppColors.grey300, size: 64),
                              const SizedBox(height: 16),
                              Text(
                                'No active jobs',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.grey700,
                                ),
                              ),
                              Text(
                                'Accept a job from Radar to start',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  color: AppColors.grey500,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        itemCount: snapshot.data!.docs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final doc = snapshot.data!.docs[index];
                          final job = JobModel.fromFirestore(doc);
                          return _PipelineJobCard(job: job);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _PipelineJobCard extends StatelessWidget {
  final JobModel job;
  const _PipelineJobCard({required this.job});

  Color _statusColor(String status) {
    switch (status) {
      case AppConstants.statusAcceptedPendingPayment:
        return AppColors.warning;
      case AppConstants.statusFeePaid:
        return AppColors.success;
      case AppConstants.statusQuoteProvided:
        return AppColors.info;
      case AppConstants.statusWorkInProgress:
        return AppColors.teal;
      case AppConstants.statusCompleted:
        return AppColors.success;
      default:
        return AppColors.grey500;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case AppConstants.statusAcceptedPendingPayment:
        return 'Awaiting Payment';
      case AppConstants.statusFeePaid:
        return 'Fee Paid — Go to site';
      case AppConstants.statusQuoteProvided:
        return 'Quote Sent';
      case AppConstants.statusWorkInProgress:
        return 'Work in Progress';
      case AppConstants.statusCompleted:
        return 'Completed';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(
        context,
        '/job_detail',
        arguments: job.jobId,
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _statusColor(job.status).withOpacity(0.3),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: _statusColor(job.status).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.work_rounded,
                color: _statusColor(job.status),
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job.title,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _statusColor(job.status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _statusLabel(job.status),
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _statusColor(job.status),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded,
                size: 14, color: AppColors.grey300),
          ],
        ),
      ),
    );
  }
}

// ── Serviceman Profile Tab ────────────────────────────────

class _ServicemanProfileTab extends StatelessWidget {
  const _ServicemanProfileTab();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Profile',
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 20),
            if (uid != null)
              StreamBuilder<DocumentSnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .snapshots(),
                builder: (context, snapshot) {
                  final data = snapshot.data?.data() as Map<String, dynamic>?;
                  final name = data?['name'] ?? '';
                  final phone = data?['phone'] ?? '';
                  final trade = data?['trade'] ?? 'Not assigned';
                  final points = data?['goodwillPoints'] ?? 100;
                  final prozyId = data?['prozyId'] as String?;

                  return Column(
                    children: [
                      // Avatar
                      Center(
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: const BoxDecoration(
                            color: AppColors.black,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : '?',
                              style: GoogleFonts.poppins(
                                fontSize: 32,
                                fontWeight: FontWeight.w700,
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          name,
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.black,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.tealLight,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            trade.toString()[0].toUpperCase() +
                                trade.toString().substring(1),
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.teal,
                            ),
                          ),
                        ),
                      ),

                      // Prozy ID badge
                      if (prozyId != null) ...[
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: prozyId));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Prozy ID copied!',
                                  style: GoogleFonts.poppins(fontSize: 13),
                                ),
                                backgroundColor: AppColors.teal,
                                behavior: SnackBarBehavior.floating,
                                duration: const Duration(seconds: 2),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppColors.tealLight,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: AppColors.teal.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.badge_rounded,
                                    size: 16, color: AppColors.teal),
                                const SizedBox(width: 8),
                                Text(
                                  prozyId,
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.teal,
                                    letterSpacing: 2,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.copy_rounded,
                                    size: 14, color: AppColors.teal),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap to copy your Prozy ID',
                          style: GoogleFonts.poppins(
                              fontSize: 11, color: AppColors.grey500),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Goodwill points card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF4ECDC4),
                              Color(0xFF3BAFA7),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.favorite_rounded,
                                color: AppColors.white, size: 28),
                            const SizedBox(width: 14),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Goodwill Points',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: AppColors.white.withOpacity(0.8),
                                  ),
                                ),
                                Text(
                                  '$points pts',
                                  style: GoogleFonts.poppins(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.white,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      _ProfileItem(
                          icon: Icons.phone_outlined,
                          label: 'Phone',
                          value: phone),
                      const SizedBox(height: 10),
                      _ProfileItem(
                          icon: Icons.build_outlined,
                          label: 'Trade',
                          value: trade.toString()[0].toUpperCase() +
                              trade.toString().substring(1)),
                    ],
                  );
                },
              ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                  if (!context.mounted) return;
                  Navigator.pushReplacementNamed(context, '/role_selection');
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.error),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Sign Out',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.error,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Offline State ─────────────────────────────────────────

class _OfflineState extends StatelessWidget {
  final VoidCallback onGoOnline;
  const _OfflineState({required this.onGoOnline});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.grey100,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.radar_rounded,
                  color: AppColors.grey300, size: 40),
            ),
            const SizedBox(height: 20),
            Text(
              'You\'re Offline',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Go online to start seeing jobs in your area',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppColors.grey500,
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: onGoOnline,
                child: Text(
                  'Go Online',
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
    );
  }
}

class _NoJobsState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.search_off_rounded,
              color: AppColors.grey300, size: 64),
          const SizedBox(height: 16),
          Text(
            'No jobs nearby',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.grey700,
            ),
          ),
          Text(
            'New jobs will appear here automatically',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.grey500,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Shared ────────────────────────────────────────────────

class _ProfileItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ProfileItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.grey100),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.teal, size: 20),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: GoogleFonts.poppins(
                      fontSize: 11, color: AppColors.grey500)),
              Text(value,
                  style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.black)),
            ],
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: active ? AppColors.teal : AppColors.grey300,
              size: 26,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: active ? AppColors.teal : AppColors.grey300,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
