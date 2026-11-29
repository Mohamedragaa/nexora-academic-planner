const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { setGlobalOptions } = require('firebase-functions/v2');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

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

exports.listPendingTeachers = onCall(async (request) => {
  requireAdministrator(request);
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
