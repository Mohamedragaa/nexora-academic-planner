import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'appwrite_service.dart';
import 'firebase_runtime_config.dart';

/// Signs out of the app's identity and file-storage sessions together.
class AuthSessionService {
  AuthSessionService._();

  static final AuthSessionService instance = AuthSessionService._();

  Future<void> signOut() async {
    if (!useFirebaseEmulators) {
      try {
        await AppwriteService.instance.disconnectCurrentUser();
      } catch (error, stackTrace) {
        // Firebase sign-out must still proceed if file storage is offline.
        debugPrint('[APPWRITE] Sign-out cleanup error: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    await FirebaseAuth.instance.signOut();
  }
}
