import 'dart:convert';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/enums.dart' as enums;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AppwriteService {
  AppwriteService._();

  static final AppwriteService instance = AppwriteService._();

  // Appwrite configuration.
  static const String endpoint = 'https://fra.cloud.appwrite.io/v1';

  static const String projectId = '6ace7f230038a94ecd5f';

  static const String bucketId = '6ace809a001ee2e5c255';

  static const String functionId = '6aced2c90002bf107c2f';

  late final Client client =
      Client().setEndpoint(endpoint).setProject(projectId);

  late final Storage storage = Storage(client);

  late final Functions functions = Functions(client);

  late final Account account = Account(client);

  // Prevent duplicate connection requests for the same Firebase user.
  Future<void>? _connectionInFlight;

  String? _connectionInFlightUid;

  /// Connects the currently authenticated Firebase user to Appwrite.
  ///
  /// If the same user already has a valid Appwrite session,
  /// the existing session is preserved.
  ///
  /// If another Appwrite user is signed in on this device,
  /// the old session is closed before creating the new session.
  Future<void> connectFirebaseUser() {
    final firebaseUser = FirebaseAuth.instance.currentUser;

    if (firebaseUser == null) {
      return Future<void>.error(
        StateError(
          'You must sign in with Firebase before connecting to Appwrite.',
        ),
      );
    }

    final pendingConnection = _connectionInFlight;

    if (pendingConnection != null) {
      // Reuse an ongoing connection for the same Firebase account.
      if (_connectionInFlightUid == firebaseUser.uid) {
        return pendingConnection;
      }

      // Serialize connection attempts when the Firebase account changes.
      return pendingConnection.then<void>(
        (_) => connectFirebaseUser(),
        onError: (Object error, StackTrace stackTrace) {
          return connectFirebaseUser();
        },
      );
    }

    late final Future<void> trackedConnection;

    trackedConnection = _connectFirebaseUserFor(
      firebaseUser.uid,
    ).whenComplete(() {
      if (identical(_connectionInFlight, trackedConnection)) {
        _connectionInFlight = null;
        _connectionInFlightUid = null;
      }
    });

    _connectionInFlightUid = firebaseUser.uid;
    _connectionInFlight = trackedConnection;

    return trackedConnection;
  }

  /// Performs the Firebase-to-Appwrite authentication flow.
  Future<void> _connectFirebaseUserFor(
    String expectedFirebaseUid,
  ) async {
    final auth = FirebaseAuth.instance;

    var firebaseUser = auth.currentUser;

    if (firebaseUser == null || firebaseUser.uid != expectedFirebaseUid) {
      throw StateError(
        'The Firebase account changed. Please try again.',
      );
    }

    // Refresh the Firebase user's verification status.
    await firebaseUser.reload();

    firebaseUser = auth.currentUser;

    if (firebaseUser == null || firebaseUser.uid != expectedFirebaseUid) {
      throw StateError(
        'Your Firebase session changed. Please sign in again.',
      );
    }

    if (!firebaseUser.emailVerified) {
      throw StateError(
        'Please verify your email address before connecting to Appwrite.',
      );
    }

    // Request a fresh Firebase ID token.
    final String? firebaseIdToken = await firebaseUser.getIdToken(true);

    if (firebaseIdToken == null || firebaseIdToken.isEmpty) {
      throw StateError(
        'Could not obtain a Firebase authentication token.',
      );
    }

    _ensureFirebaseUserUnchanged(expectedFirebaseUid);

    debugPrint(
      '[APPWRITE] Requesting an authenticated Appwrite session...',
    );

    // The existing Function verifies the Firebase token and returns
    // the mapped Appwrite user ID and a short-lived custom token.
    final execution = await functions.createExecution(
      functionId: functionId,
      xasync: false,
      path: '/',
      method: enums.ExecutionMethod.pOST,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'firebaseIdToken': firebaseIdToken,
      }),
    );

    _ensureFirebaseUserUnchanged(expectedFirebaseUid);

    final String responseBody = execution.responseBody;
    final int statusCode = execution.responseStatusCode;

    debugPrint(
      '[APPWRITE] Function response status: $statusCode',
    );

    if (statusCode != 200) {
      String errorMessage =
          'Appwrite authentication failed (HTTP $statusCode).';

      try {
        final dynamic decoded = jsonDecode(responseBody);

        if (decoded is Map && decoded['error'] is String) {
          errorMessage = decoded['error'] as String;
        }
      } catch (_) {
        // Preserve the general error when the response is not JSON.
      }

      throw StateError(errorMessage);
    }

    // Validate the Function's response.
    final dynamic decodedResponse;

    try {
      decodedResponse = jsonDecode(responseBody);
    } catch (_) {
      throw StateError(
        'The Appwrite Function returned invalid JSON.',
      );
    }

    if (decodedResponse is! Map ||
        decodedResponse['userId'] is! String ||
        decodedResponse['secret'] is! String) {
      throw StateError(
        'The Appwrite Function returned an invalid response.',
      );
    }

    final String appwriteUserId = (decodedResponse['userId'] as String).trim();

    final String appwriteTokenSecret =
        (decodedResponse['secret'] as String).trim();

    if (appwriteUserId.isEmpty || appwriteTokenSecret.isEmpty) {
      throw StateError(
        'The Appwrite Function returned incomplete session data.',
      );
    }

    _ensureFirebaseUserUnchanged(expectedFirebaseUid);

    // Check whether this device already has an Appwrite session.
    String? currentAppwriteUserId;

    try {
      final currentAppwriteUser = await account.get();

      currentAppwriteUserId = currentAppwriteUser.$id;
    } on AppwriteException catch (e) {
      // An unauthenticated device is expected when establishing
      // the first Appwrite session or recovering an expired session.
      if (e.code != 401 && e.code != 403) {
        rethrow;
      }
    }

    _ensureFirebaseUserUnchanged(expectedFirebaseUid);

    // Preserve the existing session when it belongs to the
    // expected Appwrite account.
    if (currentAppwriteUserId == appwriteUserId) {
      debugPrint(
        '[APPWRITE] The correct Appwrite session already exists.',
      );
      return;
    }

    // Close another account's session before switching identities.
    if (currentAppwriteUserId != null) {
      debugPrint(
        '[APPWRITE] A different Appwrite account is active. '
        'Closing the previous session before switching accounts.',
      );

      await account.deleteSession(
        sessionId: 'current',
      );
    }

    _ensureFirebaseUserUnchanged(expectedFirebaseUid);

    // Exchange the Function's custom token for an Appwrite session.
    await account.createSession(
      userId: appwriteUserId,
      secret: appwriteTokenSecret,
    );

    _ensureFirebaseUserUnchanged(expectedFirebaseUid);

    // Verify that the session now belongs to the expected account.
    final verifiedAppwriteUser = await account.get();

    if (verifiedAppwriteUser.$id != appwriteUserId) {
      // Do not retain a session that failed identity verification.
      await _deleteCurrentSessionIfPresent();

      throw StateError(
        'The Appwrite session does not match the signed-in Firebase user.',
      );
    }

    debugPrint(
      '[APPWRITE] Appwrite session created and verified successfully.',
    );
  }

  /// Ensures an asynchronous authentication request has not
  /// switched to another Firebase account while it was running.
  void _ensureFirebaseUserUnchanged(String expectedUid) {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null || currentUser.uid != expectedUid) {
      throw StateError(
        'The Firebase account changed during authentication. '
        'Please try again.',
      );
    }
  }

  /// Signs out the current Appwrite session on this device.
  ///
  /// This does not sign the user out of Firebase.
  Future<void> disconnectCurrentUser() async {
    await _deleteCurrentSessionIfPresent();
  }

  /// Deletes the current Appwrite session when one exists.
  Future<void> _deleteCurrentSessionIfPresent() async {
    try {
      await account.deleteSession(
        sessionId: 'current',
      );

      debugPrint(
        '[APPWRITE] Current Appwrite session ended.',
      );
    } on AppwriteException catch (e) {
      // No current session is not an error for this operation.
      if (e.code == 401 || e.code == 403 || e.code == 404) {
        debugPrint(
          '[APPWRITE] No active Appwrite session needs to be closed.',
        );
        return;
      }

      rethrow;
    }
  }
}
