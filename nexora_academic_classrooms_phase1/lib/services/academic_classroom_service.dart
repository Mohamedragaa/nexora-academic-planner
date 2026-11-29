import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/academic_classroom.dart';

/// Firestore operations for official Nexora academic classrooms.
///
/// Security is enforced by Firestore Rules as well as these client checks.
/// A teacher must have users/{uid}.teacherStatus == 'approved'.
class AcademicClassroomService {
  AcademicClassroomService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const _joinCodeCharacters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Please sign in to use Academic Classrooms.');
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> get _classrooms =>
      _firestore.collection('academicClassrooms');

  CollectionReference<Map<String, dynamic>> get _myMemberships =>
      _firestore.collection('users').doc(_uid).collection('classroomMemberships');

  /// Creates a classroom and its owner membership atomically.
  ///
  /// The teacher approval flag must be assigned by an administrator, never
  /// by the client. Firestore Rules repeat this check on the server.
  Future<({AcademicClassroom classroom, String joinCode})> createClassroom({
    required String name,
    required String subject,
    required String description,
  }) async {
    final uid = _uid;
    final cleanName = name.trim();
    final cleanSubject = subject.trim();
    final cleanDescription = description.trim();

    if (cleanName.length < 3) {
      throw ArgumentError('Classroom name must contain at least 3 characters.');
    }
    if (cleanSubject.isEmpty) {
      throw ArgumentError('Please enter the classroom subject.');
    }

    final profile = await _firestore.collection('users').doc(uid).get();
    final profileData = profile.data() ?? const <String, dynamic>{};
    if (profileData['teacherStatus'] != 'approved') {
      throw StateError(
        'Teacher access is not approved yet. Ask the platform administrator '
        'to approve this account before creating a classroom.',
      );
    }

    final classroomRef = _classrooms.doc();
    final joinCode = _generateJoinCode();
    final joinCodeRef = _firestore.collection('classroomJoinCodes').doc(joinCode);
    final ownerMemberRef = classroomRef.collection('members').doc(uid);
    final userMembershipRef = _myMemberships.doc(classroomRef.id);
    final batch = _firestore.batch();

    batch.set(classroomRef, {
      'name': cleanName,
      'subject': cleanSubject,
      'description': cleanDescription,
      'ownerId': uid,
      'status': 'active',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    batch.set(joinCodeRef, {
      'classroomId': classroomRef.id,
      'classroomName': cleanName,
      'subject': cleanSubject,
      'status': 'active',
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.set(ownerMemberRef, {
      'userId': uid,
      'role': 'owner',
      'status': 'active',
      'joinedAt': FieldValue.serverTimestamp(),
    });

    batch.set(userMembershipRef, {
      'classroomId': classroomRef.id,
      'classroomName': cleanName,
      'subject': cleanSubject,
      'role': 'owner',
      'status': 'active',
      'joinedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();

    return (
      classroom: AcademicClassroom(
        id: classroomRef.id,
        name: cleanName,
        subject: cleanSubject,
        description: cleanDescription,
        ownerId: uid,
        status: 'active',
        createdAt: DateTime.now(),
      ),
      joinCode: joinCode,
    );
  }

  /// Joins an active classroom using its high-entropy invitation code.
  /// The code document is get-only; listing the code collection is forbidden.
  Future<AcademicClassroom> joinClassroom(String rawCode) async {
    final uid = _uid;
    final code = rawCode.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    if (code.length != 16 ||
        code.split('').any((character) => !_joinCodeCharacters.contains(character))) {
      throw ArgumentError('The classroom code is invalid. Check it and try again.');
    }

    final codeSnapshot = await _firestore
        .collection('classroomJoinCodes')
        .doc(code)
        .get();
    if (!codeSnapshot.exists) {
      throw StateError('No classroom was found for this code.');
    }

    final classroomId = codeSnapshot.data()?['classroomId'];
    if (classroomId is! String || classroomId.isEmpty) {
      throw StateError('This invitation code is no longer valid.');
    }

    final classroomRef = _classrooms.doc(classroomId);
    final codeData = codeSnapshot.data() ?? const <String, dynamic>{};
    if (codeData['status'] != 'active') {
      throw StateError('This classroom is not accepting members.');
    }
    final classroomName = codeData['classroomName'] is String
        ? codeData['classroomName'] as String
        : 'Academic classroom';
    final subject = codeData['subject'] is String
        ? codeData['subject'] as String
        : '';

    final memberRef = classroomRef.collection('members').doc(uid);
    final userMembershipRef = _myMemberships.doc(classroomId);
    final existingMember = await memberRef.get();
    if (existingMember.exists) {
      throw StateError('You have already joined this classroom.');
    }

    final batch = _firestore.batch();
    batch.set(memberRef, {
      'userId': uid,
      'role': 'student',
      'status': 'active',
      // Rules validate this code against classroomJoinCodes and it is only
      // readable by the classroom owner or this member.
      'joinCode': code,
      'joinedAt': FieldValue.serverTimestamp(),
    });
    batch.set(userMembershipRef, {
      'classroomId': classroomId,
      'classroomName': classroomName,
      'subject': subject,
      'role': 'student',
      'status': 'active',
      'joinedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();

    final joinedSnapshot = await classroomRef.get();
    if (joinedSnapshot.exists) {
      return AcademicClassroom.fromDocument(joinedSnapshot);
    }
    return AcademicClassroom(
      id: classroomId,
      name: classroomName,
      subject: subject,
      description: '',
      ownerId: '',
      status: 'active',
    );
  }

  /// Streams the classrooms the signed-in user belongs to.
  Stream<List<AcademicClassroom>> watchMyClassrooms() {
    return _myMemberships
        .where('status', isEqualTo: 'active')
        .snapshots()
        .asyncMap((snapshot) async {
      final documents = await Future.wait(
        snapshot.docs.map((membership) async {
          final classroomId = membership.data()['classroomId'];
          if (classroomId is! String || classroomId.isEmpty) return null;
          final classroom = await _classrooms.doc(classroomId).get();
          if (!classroom.exists) return null;
          return AcademicClassroom.fromDocument(classroom);
        }),
      );
      final result = documents.whereType<AcademicClassroom>().toList();
      result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return result;
    });
  }

  String _generateJoinCode() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => _joinCodeCharacters[random.nextInt(_joinCodeCharacters.length)],
    ).join();
  }
}
