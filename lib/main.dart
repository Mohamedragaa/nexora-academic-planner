import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'app/app.dart';
import 'firebase_options.dart';
import 'services/firebase_runtime_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final firebaseOptions = DefaultFirebaseOptions.currentPlatform;
  await Firebase.initializeApp(
    options: useFirebaseEmulators
        ? firebaseOptions.copyWith(projectId: firebaseEmulatorProjectId)
        : firebaseOptions,
  );

  if (useFirebaseEmulators) {
    // Firebase AI Logic has no local emulator. Give it a separately named app
    // configured for the real project while Auth, Firestore, Functions, and
    // Storage continue to use the demo project and local emulators below.
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      final aiApp = await Firebase.initializeApp(
        name: firebaseAiAppName,
        options: firebaseOptions,
      );

      if (defaultTargetPlatform == TargetPlatform.android) {
        await FirebaseAppCheck.instanceFor(app: aiApp).activate(
          providerAndroid: const AndroidDebugProvider(),
        );
      } else {
        await FirebaseAppCheck.instanceFor(app: aiApp).activate(
          providerApple: const AppleDebugProvider(),
        );
      }
    }

    final host = firebaseEmulatorHost;
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    FirebaseFunctions.instanceFor(region: 'europe-west1')
        .useFunctionsEmulator(host, 5001);
    FirebaseStorage.instance.useStorageEmulator(host, 9199);
    debugPrint('[FIREBASE] Connected to local emulators at $host.');
  } else if (!kIsWeb) {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        await FirebaseAppCheck.instance.activate(
          providerAndroid: kDebugMode
              ? const AndroidDebugProvider()
              : const AndroidPlayIntegrityProvider(),
        );
        break;

      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        await FirebaseAppCheck.instance.activate(
          providerApple: kDebugMode
              ? const AppleDebugProvider()
              : const AppleAppAttestWithDeviceCheckFallbackProvider(),
        );
        break;

      default:
        break;
    }
  }

  runApp(const StudentAcademicPlannerApp());
}
