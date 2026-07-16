import 'package:cloud_firestore/cloud_firestore.dart';

class JobModel {
  final String jobId;
  final String customerId;
  final String category;
  final String title;
  final String description;
  final List<String> mediaUrls;
  final double lat;
  final double lng;
  final String address;
  final String status;
  final DateTime createdAt;

  // Payment
  final double? bookingFee;
  final String? receiptUrl;
  final bool? receiptApproved;

  // Assignment
  final String? assignedTo;
  final String? professionalId;
  final List<String> declinedBy;
  final String? rejectionReason;

  // Check-in
  final String? checkInPhotoUrl;
  final bool checkedIn;

  // Quote
  final Map<String, dynamic>? quote;

  // Completion
  final String? proofUrl;
  final List<String> partsInvoiceUrls;
  final double? tip;
  final double? rating;
  final String? review;

  // Live tracking
  final double? servicemanLat;
  final double? servicemanLng;

  // Max radius (admin configurable)
  final double maxRadius;

  // Complaint
  final bool? hasComplaint;
  final String? complaintId;

  // Admin actions
  final bool? frozen;
  final String? cancelReason;
  final String? cancelledBy;

  JobModel({
    required this.jobId,
    required this.customerId,
    required this.category,
    required this.title,
    required this.description,
    required this.mediaUrls,
    required this.lat,
    required this.lng,
    required this.address,
    required this.status,
    required this.createdAt,
    this.bookingFee,
    this.receiptUrl,
    this.receiptApproved,
    this.assignedTo,
    this.professionalId,
    this.declinedBy = const [],
    this.rejectionReason,
    this.checkInPhotoUrl,
    this.checkedIn = false,
    this.quote,
    this.proofUrl,
    this.partsInvoiceUrls = const [],
    this.tip,
    this.rating,
    this.review,
    this.servicemanLat,
    this.servicemanLng,
    this.maxRadius = 10.0,
    this.hasComplaint,
    this.complaintId,
    this.frozen,
    this.cancelReason,
    this.cancelledBy,
  });

  factory JobModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return JobModel(
      jobId: doc.id,
      customerId: data['customerId'] ?? '',
      category: data['category'] ?? '',
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      mediaUrls: List<String>.from(data['mediaUrls'] ?? []),
      lat: (data['lat'] ?? 0.0).toDouble(),
      lng: (data['lng'] ?? 0.0).toDouble(),
      address: data['address'] ?? '',
      status: data['status'] ?? 'broadcasting',
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      bookingFee: data['bookingFee']?.toDouble(),
      receiptUrl: data['receiptUrl'],
      receiptApproved: data['receiptApproved'],
      assignedTo: data['assignedTo'],
      professionalId: data['professionalId'],
      declinedBy: List<String>.from(data['declinedBy'] ?? []),
      rejectionReason: data['rejectionReason'],
      checkInPhotoUrl: data['checkInPhotoUrl'],
      checkedIn: data['checkedIn'] ?? false,
      quote: data['quote'],
      proofUrl: data['proofUrl'],
      partsInvoiceUrls: List<String>.from(data['partsInvoiceUrls'] ?? []),
      tip: data['tip']?.toDouble(),
      rating: data['rating']?.toDouble(),
      review: data['review'],
      servicemanLat: data['servicemanLat']?.toDouble(),
      servicemanLng: data['servicemanLng']?.toDouble(),
      maxRadius: (data['maxRadius'] ?? 10.0).toDouble(),
      hasComplaint: data['hasComplaint'],
      complaintId: data['complaintId'],
      frozen: data['frozen'],
      cancelReason: data['cancelReason'],
      cancelledBy: data['cancelledBy'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'customerId': customerId,
      'category': category,
      'title': title,
      'description': description,
      'mediaUrls': mediaUrls,
      'lat': lat,
      'lng': lng,
      'address': address,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
      'bookingFee': bookingFee,
      'receiptUrl': receiptUrl,
      'receiptApproved': receiptApproved,
      'assignedTo': assignedTo,
      'professionalId': professionalId,
      'declinedBy': declinedBy,
      'rejectionReason': rejectionReason,
      'checkInPhotoUrl': checkInPhotoUrl,
      'checkedIn': checkedIn,
      'quote': quote,
      'proofUrl': proofUrl,
      'partsInvoiceUrls': partsInvoiceUrls,
      'tip': tip,
      'rating': rating,
      'review': review,
      'servicemanLat': servicemanLat,
      'servicemanLng': servicemanLng,
      'maxRadius': maxRadius,
      'hasComplaint': hasComplaint,
      'complaintId': complaintId,
      'frozen': frozen,
      'cancelReason': cancelReason,
      'cancelledBy': cancelledBy,
    };
  }

  // Helper — current visible radius based on time elapsed
  double get currentRadius {
    final minutes = DateTime.now().difference(createdAt).inMinutes;
    if (minutes < 5) return 1.0;
    if (minutes < 10) return 3.0;
    if (minutes < 15) return 5.0;
    return maxRadius;
  }
}
