import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class PaidCoursePdf {
  const PaidCoursePdf({
    required this.id,
    required this.teacherUid,
    required this.title,
    required this.major,
    required this.priceMinorUnits,
    required this.storagePath,
    required this.sizeBytes,
    this.createdAt,
  });

  final String id;
  final String teacherUid;
  final String title;
  final String major;
  final int priceMinorUnits;
  final String storagePath;
  final int sizeBytes;
  final DateTime? createdAt;

  factory PaidCoursePdf.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final timestamp = data['createdAt'];
    return PaidCoursePdf(
      id: document.id,
      teacherUid: data['teacherUid'] as String? ?? '',
      title: data['title'] as String? ?? 'Untitled PDF',
      major: data['major'] as String? ?? '',
      priceMinorUnits: (data['priceMinorUnits'] as num?)?.toInt() ?? 0,
      storagePath: data['storagePath'] as String? ?? '',
      sizeBytes: (data['sizeBytes'] as num?)?.toInt() ?? 0,
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }

  String get displayPrice =>
      'EGP ${(priceMinorUnits / 100).toStringAsFixed(2)}';
}

/// Owns the paid PDF catalog, teacher uploads, test purchases, and downloads.
class PaidCourseService {
  PaidCourseService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    FirebaseStorage? storage,
    FirebaseFunctions? functions,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _storage = storage ?? FirebaseStorage.instance,
        _functions = functions ??
            FirebaseFunctions.instanceFor(
              region: 'europe-west1',
            );

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final FirebaseStorage _storage;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _catalog =>
      _firestore.collection('paidCoursePdfs');

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Please sign in to continue.');
    }
    return uid;
  }

  Stream<List<PaidCoursePdf>> watchMarketplace() =>
      _catalog.where('status', isEqualTo: 'published').snapshots().map(
          (snapshot) => snapshot.docs.map(PaidCoursePdf.fromDocument).toList());

  Stream<List<PaidCoursePdf>> watchTeacherUploads() =>
      _catalog.where('teacherUid', isEqualTo: _uid).snapshots().map(
          (snapshot) => snapshot.docs.map(PaidCoursePdf.fromDocument).toList());

  Future<void> publishPdf({
    required String title,
    required String major,
    required int priceMinorUnits,
  }) async {
    final uid = _uid;
    final cleanTitle = title.trim();
    final cleanMajor = major.trim();
    if (cleanTitle.isEmpty || cleanMajor.isEmpty || priceMinorUnits <= 0) {
      throw ArgumentError('Title, major, and a positive price are required.');
    }

    final profile = await _firestore.collection('users').doc(uid).get();
    if (profile.data()?['userType'] != 'teacher' ||
        profile.data()?['teacherStatus'] != 'approved') {
      throw StateError('Only approved teachers can publish paid PDFs.');
    }

    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return;

    final file = result.files.single;
    final filePath = file.path;
    if (filePath == null ||
        filePath.isEmpty ||
        !file.name.toLowerCase().endsWith('.pdf')) {
      throw StateError('Choose a readable PDF file.');
    }
    if (file.size <= 0 || file.size > 50 * 1024 * 1024) {
      throw StateError('The PDF must be between 1 byte and 50 MB.');
    }

    final document = _catalog.doc();
    final storagePath = 'paid-course-pdfs/$uid/${document.id}';
    final now = FieldValue.serverTimestamp();
    final metadata = <String, dynamic>{
      'teacherUid': uid,
      'title': cleanTitle,
      'major': cleanMajor,
      'priceMinorUnits': priceMinorUnits,
      'currency': 'EGP',
      'storagePath': storagePath,
      'sizeBytes': file.size,
      'status': 'draft',
      'createdAt': now,
      'updatedAt': now,
    };

    await document.set(metadata);
    try {
      await _storage.ref(storagePath).putFile(
            File(filePath),
            SettableMetadata(contentType: 'application/pdf'),
          );
      await document.update({
        'status': 'published',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      try {
        await _storage.ref(storagePath).delete();
      } catch (_) {
        // Keep the original upload/publish failure.
      }
      try {
        await document.delete();
      } catch (_) {
        // Keep the original upload/publish failure.
      }
      rethrow;
    }
  }

  Future<bool> hasPurchased(String pdfId) async {
    final purchase = await _firestore
        .collection('users')
        .doc(_uid)
        .collection('coursePurchases')
        .doc(pdfId)
        .get();
    return purchase.exists;
  }

  Future<bool> canAccess(PaidCoursePdf pdf) async {
    if (pdf.teacherUid == _uid) return true;
    if (await premiumExpiry() != null) return true;
    return hasPurchased(pdf.id);
  }

  Future<void> simulatePurchase(String pdfId) async {
    if (!kDebugMode) {
      throw StateError('Test purchases are available in debug builds only.');
    }
    await _functions.httpsCallable('simulatePaidPdfPurchase').call({
      'pdfId': pdfId,
    });
  }

  Future<File> download(PaidCoursePdf pdf) async {
    final uid = _uid;
    if (pdf.storagePath.isEmpty) {
      throw StateError('This PDF is missing its storage location.');
    }

    const maxBytes = 50 * 1024 * 1024;
    final bytes = await _storage.ref(pdf.storagePath).getData(maxBytes);
    if (bytes == null || bytes.isEmpty) {
      throw StateError('The PDF is empty or exceeds 50 MB.');
    }

    final directory = await getTemporaryDirectory();
    final filename = pdf.title
        .replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    final output = File(
      '${directory.path}${Platform.pathSeparator}${filename.isEmpty ? '${uid}_${pdf.id}' : filename}.pdf',
    );
    await output.writeAsBytes(bytes, flush: true);
    return output;
  }

  Future<void> simulatePremiumTrial() async {
    if (!kDebugMode) {
      throw StateError('Test Premium is available in debug builds only.');
    }
    await _functions.httpsCallable('startPremiumTestTrial').call();
    await _auth.currentUser?.getIdToken(true);
  }

  Future<DateTime?> premiumExpiry() async {
    final uid = _uid;
    final snapshot = await _firestore
        .collection('users')
        .doc(uid)
        .collection('premium')
        .doc('status')
        .get();
    final expiry = snapshot.data()?['expiresAt'];
    if (expiry is! Timestamp || !expiry.toDate().isAfter(DateTime.now())) {
      return null;
    }
    return expiry.toDate();
  }
}
