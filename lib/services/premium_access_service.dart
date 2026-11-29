import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'paid_course_service.dart';

/// Reads server-issued Premium access; test trials are started by a callable.
class PremiumAccessService {
  PremiumAccessService._();

  static final PaidCourseService _paidCourses = PaidCourseService();

  static Future<DateTime?> activeTrialExpiry() => _paidCourses.premiumExpiry();

  static Future<DateTime> startTestTrial() async {
    await _paidCourses.simulatePremiumTrial();
    final expiry = await _paidCourses.premiumExpiry();
    if (expiry == null) {
      throw StateError('The test trial was not activated.');
    }
    return expiry;
  }

  static Future<bool> canDownloadPaidPdf(String pdfId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return false;

    final expiry = await activeTrialExpiry();
    if (expiry != null) return true;

    final purchase = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('coursePurchases')
        .doc(pdfId)
        .get();
    return purchase.exists;
  }
}
