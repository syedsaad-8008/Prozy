import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String phone;
  final String role; // customer, professional, admin
  final String? name;
  final String? email;
  final String? profileImageUrl;
  final String? address;
  final GeoPoint? location;
  final String? prozyId;

  // Professional only
  final String? trade;
  final String? idUrl;
  final bool isApproved;
  final bool isActive;
  final int goodwillPoints;
  final List<Map<String, dynamic>> goodwillHistory;

  // Customer only
  final double? savedLat;
  final double? savedLng;

  final DateTime createdAt;

  UserModel({
    required this.uid,
    required this.phone,
    required this.role,
    this.name,
    this.email,
    this.profileImageUrl,
    this.address,
    this.location,
    this.prozyId,
    this.trade,
    this.idUrl,
    this.isApproved = false,
    this.isActive = false,
    this.goodwillPoints = 100,
    this.goodwillHistory = const [],
    this.savedLat,
    this.savedLng,
    required this.createdAt,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      uid: doc.id,
      phone: data['phone'] ?? '',
      role: data['role'] ?? 'customer',
      name: data['name'],
      email: data['email'],
      profileImageUrl: data['profileImageUrl'],
      address: data['address'],
      location: data['location'],
      prozyId: data['prozyId'],
      trade: data['trade'],
      idUrl: data['idUrl'],
      isApproved: data['isApproved'] ?? false,
      isActive: data['isActive'] ?? false,
      goodwillPoints: data['goodwillPoints'] ?? 100,
      goodwillHistory: List<Map<String, dynamic>>.from(
        data['goodwillHistory'] ?? [],
      ),
      savedLat: data['savedLat']?.toDouble(),
      savedLng: data['savedLng']?.toDouble(),
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'phone': phone,
      'role': role,
      if (name != null) 'name': name,
      if (email != null) 'email': email,
      if (profileImageUrl != null) 'profileImageUrl': profileImageUrl,
      if (address != null) 'address': address,
      if (location != null) 'location': location,
      if (prozyId != null) 'prozyId': prozyId,
      if (trade != null) 'trade': trade,
      if (idUrl != null) 'idUrl': idUrl,
      'isApproved': isApproved,
      'isActive': isActive,
      'goodwillPoints': goodwillPoints,
      'goodwillHistory': goodwillHistory,
      if (savedLat != null) 'savedLat': savedLat,
      if (savedLng != null) 'savedLng': savedLng,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
