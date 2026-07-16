import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final Uuid _uuid = const Uuid();

  // Upload single file
  Future<String> uploadFile({
    required File file,
    required String folder,
  }) async {
    final fileName = '${_uuid.v4()}.${file.path.split('.').last}';
    final ref = _storage.ref().child('$folder/$fileName');
    final task = await ref.putFile(file);
    return await task.ref.getDownloadURL();
  }

  // Upload multiple files
  Future<List<String>> uploadMultipleFiles({
    required List<File> files,
    required String folder,
  }) async {
    final urls = <String>[];
    for (final file in files) {
      final url = await uploadFile(file: file, folder: folder);
      urls.add(url);
    }
    return urls;
  }

  // Upload job media
  Future<List<String>> uploadJobMedia({
    required String jobId,
    required List<File> files,
  }) async {
    return uploadMultipleFiles(
      files: files,
      folder: 'jobs/$jobId/media',
    );
  }

  // Upload receipt
  Future<String> uploadReceipt({
    required String jobId,
    required File file,
  }) async {
    return uploadFile(
      file: file,
      folder: 'jobs/$jobId/receipts',
    );
  }

  // Upload ID document
  Future<String> uploadIdDocument({
    required String uid,
    required File file,
  }) async {
    return uploadFile(
      file: file,
      folder: 'users/$uid/id',
    );
  }

  // Upload check-in photo
  Future<String> uploadCheckInPhoto({
    required String jobId,
    required File file,
  }) async {
    return uploadFile(
      file: file,
      folder: 'jobs/$jobId/checkin',
    );
  }

  // Upload proof of work
  Future<String> uploadProofOfWork({
    required String jobId,
    required File file,
  }) async {
    return uploadFile(
      file: file,
      folder: 'jobs/$jobId/proof',
    );
  }

  // Upload parts invoice
  Future<List<String>> uploadPartsInvoices({
    required String jobId,
    required List<File> files,
  }) async {
    return uploadMultipleFiles(
      files: files,
      folder: 'jobs/$jobId/invoices',
    );
  }

  // Upload profile image
  Future<String> uploadProfileImage({
    required String uid,
    required File file,
  }) async {
    return uploadFile(
      file: file,
      folder: 'users/$uid/profile',
    );
  }

  // Delete file by URL
  Future<void> deleteFile(String url) async {
    try {
      final ref = _storage.refFromURL(url);
      await ref.delete();
    } catch (e) {
      // ignore if already deleted
    }
  }
}
