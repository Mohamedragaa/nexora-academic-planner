const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { setGlobalOptions } = require('firebase-functions/v2');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldValue, Timestamp } = require('firebase-admin/firestore');

initializeApp();
setGlobalOptions({ region: 'europe-west1', maxInstances: 10 });

const db = getFirestore();
const ALLOWED_STATUSES = new Set(['approved', 'rejected', 'suspended']);

function requireAdministrator(request) {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Please sign in first.');
  }
  if (request.auth.token.admin !== true) {
    throw new HttpsError('permission-denied', 'Administrator access is required.');
  }
}

function requireTestBilling(request) {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Please sign in first.');
  }
  if (process.env.TEST_BILLING_ENABLED !== 'true') {
    throw new HttpsError(
      'failed-precondition',
      'Test billing is disabled for this deployment.',
    );
  }
}

exports.listPendingTeachers = onCall(async (request) => {
  requireAdministrator(request);

  // Query one field to avoid requiring a composite index, then validate the
  // role before returning any account details to the administrator.
  const snapshot = await db.collection('users')
    .where('teacherStatus', '==', 'pending')
    .limit(100)
    .get();
  const teacherDocs = snapshot.docs.filter((doc) => doc.get('userType') === 'teacher');
  if (teacherDocs.length === 0) return { teachers: [] };

  const authUsers = await getAuth().getUsers(
    teacherDocs.map((doc) => ({ uid: doc.id })),
  );
  const authByUid = new Map(authUsers.users.map((user) => [user.uid, user]));

  return {
    teachers: teacherDocs.map((doc) => {
      const authUser = authByUid.get(doc.id);
      const createdAt = doc.get('createdAt');
      return {
        uid: doc.id,
        email: authUser?.email ?? '',
        displayName: authUser?.displayName ?? '',
        createdAt: createdAt?.toDate?.().toISOString?.() ?? null,
      };
    }),
  };
});

exports.setTeacherStatus = onCall(async (request) => {
  requireAdministrator(request);

  const uid = typeof request.data?.uid === 'string' ? request.data.uid.trim() : '';
  const status = typeof request.data?.status === 'string' ? request.data.status.trim() : '';
  const note = typeof request.data?.note === 'string' ? request.data.note.trim().slice(0, 1000) : '';

  if (!uid || !ALLOWED_STATUSES.has(status)) {
    throw new HttpsError('invalid-argument', 'A valid teacher UID and status are required.');
  }

  const userRef = db.collection('users').doc(uid);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(userRef);
    if (!snap.exists || snap.get('userType') !== 'teacher') {
      throw new HttpsError('not-found', 'Teacher account was not found.');
    }
    tx.set(userRef, {
      teacherStatus: status,
      teacherStatusNote: note,
      teacherStatusUpdatedAt: FieldValue.serverTimestamp(),
      teacherStatusUpdatedBy: request.auth.uid,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
  });

  return { success: true, uid, status };
});

// Test-only purchase simulation. This endpoint never charges money and stays
// disabled unless TEST_BILLING_ENABLED=true is set for the Functions project.
exports.simulatePaidPdfPurchase = onCall(async (request) => {
  requireTestBilling(request);

  const pdfId = typeof request.data?.pdfId === 'string'
    ? request.data.pdfId.trim()
    : '';
  if (!pdfId || pdfId.length > 150) {
    throw new HttpsError('invalid-argument', 'A valid PDF ID is required.');
  }

  const uid = request.auth.uid;
  const pdfRef = db.collection('paidCoursePdfs').doc(pdfId);
  const purchaseRef = db.collection('users').doc(uid)
    .collection('coursePurchases').doc(pdfId);
  const premiumRef = db.collection('users').doc(uid)
    .collection('premium').doc('status');

  return db.runTransaction(async (transaction) => {
    const [pdf, purchase, premium] = await Promise.all([
      transaction.get(pdfRef),
      transaction.get(purchaseRef),
      transaction.get(premiumRef),
    ]);

    if (!pdf.exists || pdf.get('status') !== 'published') {
      throw new HttpsError('not-found', 'This paid PDF is not available.');
    }
    if (pdf.get('teacherUid') === uid) {
      throw new HttpsError('failed-precondition', 'You already own this PDF.');
    }
    const premiumExpiry = premium.get('expiresAt');
    if (premium.exists && premiumExpiry?.toMillis?.() > Date.now()) {
      return { success: true, alreadyIncluded: true };
    }
    if (purchase.exists) return { success: true, alreadyPurchased: true };

    transaction.create(purchaseRef, {
      pdfId,
      source: 'test',
      purchasedAt: FieldValue.serverTimestamp(),
    });
    return { success: true, mode: 'test', charged: false };
  });
});

// Debug subscription trial. No payment provider is contacted.
exports.startPremiumTestTrial = onCall(async (request) => {
  requireTestBilling(request);

  const uid = request.auth.uid;
  const premiumRef = db.collection('users').doc(uid)
    .collection('premium').doc('status');
  const now = Date.now();
  const trialExpiryMillis = now + 7 * 24 * 60 * 60 * 1000;

  const result = await db.runTransaction(async (transaction) => {
    const current = await transaction.get(premiumRef);
    const currentExpiry = current.get('expiresAt');
    if (current.exists && currentExpiry?.toMillis?.() > now) {
      return {
        success: true,
        expiresAt: currentExpiry.toDate().toISOString(),
        alreadyActive: true,
      };
    }
    if (current.get('trialUsed') === true) {
      throw new HttpsError(
        'failed-precondition',
        'The Premium test trial has already been used for this account.',
      );
    }

    transaction.set(premiumRef, {
      status: 'active',
      plan: 'premium-test-trial',
      source: 'test',
      trialUsed: true,
      trialStartedAt: Timestamp.fromMillis(now),
      startsAt: Timestamp.fromMillis(now),
      expiresAt: Timestamp.fromMillis(trialExpiryMillis),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return {
      success: true,
      expiresAt: new Date(trialExpiryMillis).toISOString(),
      mode: 'test',
      charged: false,
    };
  });

  // Keep the existing admin and role claims intact; Storage Rules uses this
  // timestamp claim to enforce Premium without extra Firestore reads.
  const expiresAtMillis = Date.parse(result.expiresAt);
  const authUser = await getAuth().getUser(uid);
  await getAuth().setCustomUserClaims(uid, {
    ...(authUser.customClaims ?? {}),
    premiumUntilMs: Math.max(
      Number(authUser.customClaims?.premiumUntilMs ?? 0),
      expiresAtMillis,
    ),
  });

  return result;
});
