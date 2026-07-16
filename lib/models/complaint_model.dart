import 'package:cloud_firestore/cloud_firestore.dart';

class ComplaintModel {
  final String complaintId;
  final String jobId;
  final String customerId;
  final String issue;
  final String status; // open, resolved
  final DateTime createdAt;

  ComplaintModel({
    required this.complaintId,
    required this.jobId,
    required this.customerId,
    required this.issue,
    required this.status,
    required this.createdAt,
  });

  factory ComplaintModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ComplaintModel(
      complaintId: doc.id,
      jobId: data['jobId'] ?? '',
      customerId: data['customerId'] ?? '',
      issue: data['issue'] ?? '',
      status: data['status'] ?? 'open',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'jobId': jobId,
      'customerId': customerId,
      'issue': issue,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
