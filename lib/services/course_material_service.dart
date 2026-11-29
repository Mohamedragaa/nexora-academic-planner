import 'dart:io';

import 'package:appwrite/appwrite.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'appwrite_service.dart';
import 'role_data_paths.dart';

/// Represents a PDF attached to a course in a specific role workspace.
class CourseMaterial {
  final String fileId;
  final String name;
  final int sizeBytes;
  final DateTime? uploadedAt;

  const CourseMaterial({
    required this.fileId,
    required this.name,
    required this.sizeBytes,
    this.uploadedAt,
  });

  factory CourseMaterial.fromFirestore(
    String fileId,
    Map<String, dynamic> data,
  ) {
    final timestamp = data['uploadedAt'];

    return CourseMaterial(
      fileId: fileId,
      name: data['name'] as String? ?? 'Untitled PDF',
      sizeBytes: (data['sizeBytes'] as num?)?.toInt() ?? 0,
      uploadedAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }
}

class CourseMaterialService {
  CourseMaterialService._();

  static final CourseMaterialService instance = CourseMaterialService._();

  final AppwriteService _appwrite = AppwriteService.instance;

  /// Returns the metadata collection for a course in a particular role:
  /// users/{uid}/roles/{role}/courses/{courseId}/materials
  CollectionReference<Map<String, dynamic>> _materialsCollection({
    required String userId,
    required String userType,
    required String courseId,
  }) {
    return RoleDataPaths.courseMaterialsCollection(
      userId: userId,
      role: userType,
      courseId: courseId,
    );
  }

  /// Uploads a PDF to Appwrite and saves role-specific metadata in Firestore.
  ///
  /// Existing metadata under users/{uid}/courses/{courseId}/materials is
  /// deliberately left untouched. New uploads use the selected role path.
  Future<CourseMaterial?> pickAndUploadPdf({
    required String courseId,
    required String userType,
  }) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;

    if (firebaseUser == null) {
      throw Exception('Please sign in before uploading a file.');
    }

    if (courseId.trim().isEmpty) {
      throw Exception('Invalid course ID.');
    }

    final normalizedRole = RoleDataPaths.normalizeRole(userType);

    // Check that an authenticated Appwrite session exists.
    final appwriteUser = await _appwrite.account.get();

    final FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      allowMultiple: false,
    );

    // The user cancelled the operation.
    if (result == null || result.files.isEmpty) {
      return null;
    }

    final PlatformFile pickedFile = result.files.single;
    final String fileName = pickedFile.name;
    final String? filePath = pickedFile.path;
    final int fileSize = pickedFile.size;

    if (!fileName.toLowerCase().endsWith('.pdf')) {
      throw Exception('Please select a PDF file.');
    }

    if (filePath == null || filePath.isEmpty) {
      throw Exception('Could not access the selected file.');
    }

    if (fileSize <= 0) {
      throw Exception('The selected PDF is empty or its size is unavailable.');
    }

    const int maxFileSize = 50 * 1024 * 1024;
    if (fileSize > maxFileSize) {
      throw Exception('The PDF must not exceed 50 MB.');
    }

    final uploadedFile = await _appwrite.storage.createFile(
      bucketId: AppwriteService.bucketId,
      fileId: ID.unique(),
      file: InputFile.fromPath(
        path: filePath,
        filename: fileName,
      ),
      permissions: [
        Permission.read(Role.user(appwriteUser.$id)),
        Permission.update(Role.user(appwriteUser.$id)),
        Permission.delete(Role.user(appwriteUser.$id)),
      ],
    );

    try {
      await _materialsCollection(
        userId: firebaseUser.uid,
        userType: normalizedRole,
        courseId: courseId,
      ).doc(uploadedFile.$id).set({
        'fileId': uploadedFile.$id,
        'courseId': courseId,
        'name': fileName,
        'sizeBytes': fileSize,
        'uploadedAt': FieldValue.serverTimestamp(),
        'ownerUid': firebaseUser.uid,
        'userType': normalizedRole,
        'contentType': 'application/pdf',
      });
    } catch (_) {
      // Remove the newly uploaded object if metadata could not be saved.
      // This cleanup only concerns the just-uploaded file, never old files.
      try {
        await _appwrite.storage.deleteFile(
          bucketId: AppwriteService.bucketId,
          fileId: uploadedFile.$id,
        );
      } catch (_) {
        // Preserve the original Firestore failure.
      }
      rethrow;
    }

    return CourseMaterial(
      fileId: uploadedFile.$id,
      name: fileName,
      sizeBytes: fileSize,
      uploadedAt: DateTime.now(),
    );
  }

  /// Retrieves the PDFs registered under a course and role.
  Future<List<CourseMaterial>> getCourseMaterials({
    required String courseId,
    required String userType,
  }) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;

    if (firebaseUser == null) {
      throw Exception('Please sign in to view course materials.');
    }

    final normalizedRole = RoleDataPaths.normalizeRole(userType);
    await _appwrite.account.get();

    final snapshot = await _materialsCollection(
      userId: firebaseUser.uid,
      userType: normalizedRole,
      courseId: courseId,
    ).orderBy('uploadedAt', descending: true).get();

    return snapshot.docs.map((doc) {
      final data = doc.data();

      // Additional defensive checks. Firestore rules also restrict access.
      if (data['ownerUid'] != firebaseUser.uid ||
          data['courseId'] != courseId ||
          data['userType'] != normalizedRole ||
          data['fileId'] != doc.id) {
        throw Exception('A course material record failed validation.');
      }

      return CourseMaterial.fromFirestore(doc.id, data);
    }).toList();
  }

  /// Downloads a role-specific course PDF to a temporary file and returns its path.
  Future<String> downloadPdfToTemporaryFile({
    required String courseId,
    required String fileId,
    required String fileName,
    required String userType,
  }) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;

    if (firebaseUser == null) {
      throw Exception('Please sign in to open this file.');
    }

    final normalizedRole = RoleDataPaths.normalizeRole(userType);
    await _appwrite.account.get();

    final metadata = await _materialsCollection(
      userId: firebaseUser.uid,
      userType: normalizedRole,
      courseId: courseId,
    ).doc(fileId).get();

    if (!metadata.exists) {
      throw Exception('File not found in this course.');
    }

    final data = metadata.data();
    if (data == null ||
        data['ownerUid'] != firebaseUser.uid ||
        data['fileId'] != fileId ||
        data['courseId'] != courseId ||
        data['userType'] != normalizedRole) {
      throw Exception('You do not have access to this file.');
    }

    final bytes = await _appwrite.storage.getFileDownload(
      bucketId: AppwriteService.bucketId,
      fileId: fileId,
    );

    if (bytes.isEmpty) {
      throw Exception('The downloaded PDF is empty.');
    }

    final directory = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final file = File(
      '${directory.path}${Platform.pathSeparator}${fileId}_$safeName',
    );

    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// Deletes a PDF and its role-specific Firestore metadata.
  Future<void> deleteMaterial({
    required String courseId,
    required String fileId,
    required String userType,
  }) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;

    if (firebaseUser == null) {
      throw Exception('Please sign in before deleting a file.');
    }

    final normalizedRole = RoleDataPaths.normalizeRole(userType);
    await _appwrite.account.get();

    final metadataRef = _materialsCollection(
      userId: firebaseUser.uid,
      userType: normalizedRole,
      courseId: courseId,
    ).doc(fileId);

    final metadata = await metadataRef.get();
    if (!metadata.exists) {
      throw Exception('File not found in this course.');
    }

    final data = metadata.data();
    if (data == null ||
        data['ownerUid'] != firebaseUser.uid ||
        data['fileId'] != fileId ||
        data['courseId'] != courseId ||
        data['userType'] != normalizedRole) {
      throw Exception('You do not have permission to delete this file.');
    }

    // Appwrite must authorize deletion before metadata is removed.
    await _appwrite.storage.deleteFile(
      bucketId: AppwriteService.bucketId,
      fileId: fileId,
    );

    await metadataRef.delete();
  }
}
