import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/job_model.dart';
import '../models/complaint_model.dart';
import '../core/constants/app_constants.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ─── JOBS ───────────────────────────────────────────

  // Create job (dual-sync WriteBatch)
  Future<String> createJob(JobModel job) async {
    final jobRef = _db.collection('jobs').doc();
    final customerJobRef = _db
        .collection('users')
        .doc(job.customerId)
        .collection('requestedJobs')
        .doc(jobRef.id);

    final batch = _db.batch();
    final data = job.toFirestore();

    batch.set(jobRef, data);
    batch.set(customerJobRef, data);

    await batch.commit();
    return jobRef.id;
  }

  // Update job status (dual-sync)
  Future<void> updateJobStatus({
    required String jobId,
    required String customerId,
    required String status,
    Map<String, dynamic>? extraData,
  }) async {
    final jobRef = _db.collection('jobs').doc(jobId);
    final customerJobRef = _db
        .collection('users')
        .doc(customerId)
        .collection('requestedJobs')
        .doc(jobId);

    final data = {'status': status, ...?extraData};

    final batch = _db.batch();
    batch.update(jobRef, data);
    batch.update(customerJobRef, data);
    await batch.commit();
  }

  // Hard delete job (broadcasting cancel)
  Future<void> hardDeleteJob({
    required String jobId,
    required String customerId,
  }) async {
    final batch = _db.batch();
    batch.delete(_db.collection('jobs').doc(jobId));
    batch.delete(
      _db
          .collection('users')
          .doc(customerId)
          .collection('requestedJobs')
          .doc(jobId),
    );
    await batch.commit();
  }

  // Stream single job
  Stream<JobModel?> streamJob(String jobId) {
    return _db
        .collection('jobs')
        .doc(jobId)
        .snapshots()
        .map((doc) => doc.exists ? JobModel.fromFirestore(doc) : null);
  }

  // Stream customer's jobs
  Stream<List<JobModel>> streamCustomerJobs(String customerId) {
    return _db
        .collection('users')
        .doc(customerId)
        .collection('requestedJobs')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => JobModel.fromFirestore(doc)).toList());
  }

  // Stream broadcasting jobs (for radar)
  Stream<List<JobModel>> streamBroadcastingJobs() {
    return _db
        .collection('jobs')
        .where('status', isEqualTo: AppConstants.statusBroadcasting)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => JobModel.fromFirestore(doc)).toList());
  }

  // Stream professional's pipeline jobs
  Stream<List<JobModel>> streamProfessionalJobs(String professionalId) {
    return _db
        .collection('jobs')
        .where('assignedTo', isEqualTo: professionalId)
        .where('status', whereNotIn: [
          AppConstants.statusBroadcasting,
          AppConstants.statusCancelled,
        ])
        .orderBy('status')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => JobModel.fromFirestore(doc)).toList());
  }

  // Decline job
  Future<void> declineJob({
    required String jobId,
    required String professionalId,
    required String reason,
  }) async {
    await _db.collection('jobs').doc(jobId).update({
      'declinedBy': FieldValue.arrayUnion([professionalId]),
      'rejectionReason': reason,
    });
  }

  // Update live location
  Future<void> updateServicemanLocation({
    required String jobId,
    required String customerId,
    required double lat,
    required double lng,
  }) async {
    final data = {'servicemanLat': lat, 'servicemanLng': lng};
    final batch = _db.batch();
    batch.update(_db.collection('jobs').doc(jobId), data);
    batch.update(
      _db
          .collection('users')
          .doc(customerId)
          .collection('requestedJobs')
          .doc(jobId),
      data,
    );
    await batch.commit();
  }

  // ─── COMPLAINTS ─────────────────────────────────────

  Future<void> createComplaint(ComplaintModel complaint) async {
    await _db.collection('complaints').add(complaint.toFirestore());
  }

  Stream<List<ComplaintModel>> streamComplaints() {
    return _db
        .collection('complaints')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => ComplaintModel.fromFirestore(doc)).toList());
  }

  // ─── ADMIN ──────────────────────────────────────────

  // Get all professionals pending approval
  Stream<List<Map<String, dynamic>>> streamPendingProfessionals() {
    return _db
        .collection('users')
        .where('role', isEqualTo: AppConstants.roleProfessional)
        .where('isApproved', isEqualTo: false)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }

  // Approve professional
  Future<void> approveProfessional({
    required String uid,
    required String trade,
  }) async {
    await _db.collection('users').doc(uid).update({
      'isApproved': true,
      'trade': trade,
    });
  }

  // Revoke access
  Future<void> revokeAccess(String uid) async {
    await _db.collection('users').doc(uid).update({
      'isApproved': false,
      'isActive': false,
    });
  }

  // Set booking fee for a job
  Future<void> setBookingFee({
    required String jobId,
    required String customerId,
    required double fee,
  }) async {
    await updateJobStatus(
      jobId: jobId,
      customerId: customerId,
      status: AppConstants.statusBroadcasting,
      extraData: {'bookingFee': fee},
    );
  }

  // Approve receipt
  Future<void> approveReceipt({
    required String jobId,
    required String customerId,
  }) async {
    await updateJobStatus(
      jobId: jobId,
      customerId: customerId,
      status: AppConstants.statusFeePaid,
      extraData: {'receiptApproved': true},
    );
  }

  // Get config (radius per category)
  Future<Map<String, dynamic>> getConfig() async {
    final doc = await _db.collection('config').doc('settings').get();
    return doc.data() ?? {};
  }

  // Update config
  Future<void> updateConfig(Map<String, dynamic> data) async {
    await _db
        .collection('config')
        .doc('settings')
        .set(data, SetOptions(merge: true));
  }

  // Deduct goodwill points
  Future<void> deductGoodwillPoints({
    required String uid,
    required int points,
    required String reason,
  }) async {
    await _db.collection('users').doc(uid).update({
      'goodwillPoints': FieldValue.increment(-points),
      'goodwillHistory': FieldValue.arrayUnion([
        {
          'type': 'deduction',
          'points': points,
          'reason': reason,
          'timestamp': DateTime.now().toIso8601String(),
        }
      ]),
    });
  }
}
