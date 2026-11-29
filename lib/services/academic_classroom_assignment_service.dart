import 'dart:typed_data';

import 'package:appwrite/appwrite.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/classroom_assignment.dart';
import 'appwrite_service.dart';

class AcademicClassroomAssignmentService {
  AcademicClassroomAssignmentService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    Storage? storage,
    AppwriteService? appwrite,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _storage = storage ?? AppwriteService.instance.storage,
        _appwrite = appwrite ?? AppwriteService.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final Storage _storage;
  final AppwriteService _appwrite;

  String get _uid => _auth.currentUser?.uid ??
      (throw StateError('Please sign in to use this classroom.'));

  CollectionReference<Map<String, dynamic>> _assignments(String classroomId) =>
      _firestore
          .collection('academicClassrooms')
          .doc(classroomId)
          .collection('assignments');

  Stream<List<ClassroomAssignment>> watchAssignments(String classroomId) =>
      _assignments(classroomId)
          .orderBy('dueAt')
          .snapshots()
          .map((snapshot) => snapshot.docs
              .map(ClassroomAssignment.fromDocument)
              .toList(growable: false));

  Future<void> createAssignment({
    required String classroomId,
    required String title,
    required String description,
    required DateTime dueAt,
  }) async {
    final uid = _uid;
    final cleanTitle = title.trim();
    final cleanDescription = description.trim();
    if (cleanTitle.isEmpty || cleanTitle.length > 120) {
      throw ArgumentError('Assignment title must contain 1 to 120 characters.');
    }
    if (cleanDescription.length > 5000) {
      throw ArgumentError('Instructions cannot exceed 5000 characters.');
    }
    final batch = _firestore.batch();
    final assignmentRef = _assignments(classroomId).doc();
    batch.set(assignmentRef, {
      'title': cleanTitle,
      'description': cleanDescription,
      'ownerId': uid,
      'dueAt': Timestamp.fromDate(dueAt),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_firestore.collection('academicClassrooms').doc(classroomId), {
      'lastActivityAt': FieldValue.serverTimestamp(),
      'lastActivityTitle': cleanTitle,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Stream<ClassroomSubmission?> watchMySubmission({
    required String classroomId,
    required String assignmentId,
  }) =>
      _assignments(classroomId)
          .doc(assignmentId)
          .collection('submissions')
          .doc(_uid)
          .snapshots()
          .map((snapshot) => snapshot.exists
              ? ClassroomSubmission.fromDocument(snapshot)
              : null);

  Stream<List<ClassroomSubmission>> watchSubmissions({
    required String classroomId,
    required String assignmentId,
  }) =>
      _assignments(classroomId)
          .doc(assignmentId)
          .collection('submissions')
          .orderBy('submittedAt', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
              .map(ClassroomSubmission.fromDocument)
              .toList(growable: false));

  Future<void> submit({
    required String classroomId,
    required ClassroomAssignment assignment,
    required String responseText,
    required String linkUrl,
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    final uid = _uid;
    final text = responseText.trim();
    final link = linkUrl.trim();
    if (text.isEmpty &&
        link.isEmpty &&
        (fileBytes == null || fileBytes.isEmpty || fileName == null)) {
      throw ArgumentError('Add a response, link, or file before submitting.');
    }
    if (link.isNotEmpty) {
      final uri = Uri.tryParse(link);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        throw ArgumentError('Use a secure link starting with https://.');
      }
    }
    if (fileBytes != null && fileBytes.length > 10 * 1024 * 1024) {
      throw ArgumentError('Submission files must be 10 MB or smaller.');
    }

    final submissionRef = _assignments(classroomId)
        .doc(assignment.id)
        .collection('submissions')
        .doc(uid);
    final previous = await submissionRef.get();
    if (previous.data()?['status'] == 'graded') {
      throw StateError('This submission has already been graded.');
    }

    String? newFileId;
    if (fileBytes != null && fileName != null) {
      final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final appwriteUser = await _appwrite.account.get();
      final classroomSnapshot = await _firestore
          .collection('academicClassrooms')
          .doc(classroomId)
          .get();
      final ownerAppwriteId = classroomSnapshot.data()?['ownerAppwriteId'];
      if (ownerAppwriteId is! String || ownerAppwriteId.isEmpty) {
        throw StateError(
          'The classroom owner must open this classroom once before file submissions are enabled.',
        );
      }
      final fileId = ID.unique();
      final ext = safeName.split('.').last.toLowerCase();
      final contentType = switch (ext) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        'jpg' || 'jpeg' => 'image/jpeg',
        _ => 'application/octet-stream',
      };
      await _storage.createFile(
        bucketId: AppwriteService.bucketId,
        fileId: fileId,
        file: InputFile.fromBytes(
          bytes: fileBytes,
          filename: safeName,
          contentType: contentType,
        ),
        permissions: [
          Permission.read(Role.user(appwriteUser.$id)),
          Permission.update(Role.user(appwriteUser.$id)),
          Permission.delete(Role.user(appwriteUser.$id)),
          Permission.read(Role.user(ownerAppwriteId)),
        ],
      );
      newFileId = fileId;
    }

    final fields = <String, dynamic>{
      'userId': uid,
      'responseText': text,
      'linkUrl': link,
      if (newFileId != null) ...{
        'fileId': newFileId,
        'fileName': fileName,
        if (previous.data()?['filePath'] is String)
          'filePath': FieldValue.delete(),
      },
      'submittedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (!previous.exists) fields['status'] = 'submitted';
    try {
      await submissionRef.set(fields, SetOptions(merge: true));
    } catch (_) {
      if (newFileId != null) {
        await _storage
            .deleteFile(bucketId: AppwriteService.bucketId, fileId: newFileId)
            .catchError((_) {});
      }
      rethrow;
    }

    final oldFileId = previous.data()?['fileId'];
    if (newFileId != null &&
        oldFileId is String &&
        oldFileId.isNotEmpty &&
        oldFileId != newFileId) {
      await _storage
          .deleteFile(bucketId: AppwriteService.bucketId, fileId: oldFileId)
          .catchError((_) {});
    }
  }

  Future<void> grade({
    required String classroomId,
    required String assignmentId,
    required String studentId,
    required double grade,
    required String feedback,
  }) async {
    if (grade < 0 || grade > 100) {
      throw ArgumentError('Grade must be between 0 and 100.');
    }
    if (feedback.trim().length > 2000) {
      throw ArgumentError('Feedback cannot exceed 2000 characters.');
    }
    await _assignments(classroomId)
        .doc(assignmentId)
        .collection('submissions')
        .doc(studentId)
        .update({
      'status': 'graded',
      'grade': grade,
      'feedback': feedback.trim(),
      'gradedBy': _uid,
      'gradedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<Uint8List> downloadSubmissionFile(String fileId) =>
      _storage.getFileDownload(
        bucketId: AppwriteService.bucketId,
        fileId: fileId,
      );
}
