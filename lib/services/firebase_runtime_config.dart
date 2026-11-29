import 'package:flutter/foundation.dart';

/// Local Firebase emulators are available only in debug builds and only when
/// explicitly enabled with --dart-define=USE_FIREBASE_EMULATORS=true.
const bool useFirebaseEmulators =
    kDebugMode && bool.fromEnvironment('USE_FIREBASE_EMULATORS');

const String firebaseEmulatorProjectId = 'demo-student-academic-planner';

/// The Firebase app used for AI Logic while the other Firebase services are
/// connected to local emulators. AI Logic does not run in the Firebase Emulator
/// Suite, so it must use the real Firebase project configuration.
const String firebaseAiAppName = 'firebase-ai-live';

const String _firebaseEmulatorHostOverride =
    String.fromEnvironment('FIREBASE_EMULATOR_HOST');

String get firebaseEmulatorHost {
  if (_firebaseEmulatorHostOverride.isNotEmpty) {
    return _firebaseEmulatorHostOverride;
  }

  if (kIsWeb) return 'localhost';

  return switch (defaultTargetPlatform) {
    TargetPlatform.android => '10.0.2.2',
    _ => '127.0.0.1',
  };
}
