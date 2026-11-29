const assert = require('node:assert/strict');
const { getAuth } = require('firebase-admin/auth');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const functions = require('../index');

const auth = getAuth();
const db = getFirestore();

async function main() {
  const suffix = `${Date.now()}-${Math.random().toString(16).slice(2)}`;
  const adminUid = `smoke-admin-${suffix}`;
  const approvedUid = `smoke-approved-${suffix}`;
  const rejectedUid = `smoke-rejected-${suffix}`;
  const teacherUids = [approvedUid, rejectedUid];

  try {
    const adminUser = await auth.createUser({
      uid: adminUid,
      email: `${adminUid}@example.com`,
    });
    await auth.setCustomUserClaims(adminUser.uid, { admin: true });

    for (const [uid, email] of [
      [approvedUid, `${approvedUid}@example.com`],
      [rejectedUid, `${rejectedUid}@example.com`],
    ]) {
      await auth.createUser({ uid, email });
      await db.collection('users').doc(uid).set({
        userType: 'teacher',
        teacherStatus: 'pending',
        createdAt: FieldValue.serverTimestamp(),
      });
    }

    const adminContext = {
      auth: { uid: adminUid, token: { admin: true } },
      data: {},
    };
    const pending = await functions.listPendingTeachers.run(adminContext);
    const listedUids = new Set(pending.teachers.map((teacher) => teacher.uid));
    assert(listedUids.has(approvedUid), 'admin list includes pending teacher');
    assert(listedUids.has(rejectedUid), 'admin list includes second pending teacher');

    await assert.rejects(
      functions.listPendingTeachers.run({
        auth: { uid: approvedUid, token: {} },
        data: {},
      }),
      (error) => error.code === 'permission-denied',
    );

    await functions.setTeacherStatus.run({
      ...adminContext,
      data: { uid: approvedUid, status: 'approved', note: 'Smoke check' },
    });
    await functions.setTeacherStatus.run({
      ...adminContext,
      data: { uid: rejectedUid, status: 'rejected' },
    });

    const [approvedProfile, rejectedProfile] = await Promise.all(
      teacherUids.map((uid) => db.collection('users').doc(uid).get()),
    );
    assert.equal(approvedProfile.get('teacherStatus'), 'approved');
    assert.equal(approvedProfile.get('teacherStatusUpdatedBy'), adminUid);
    assert.equal(rejectedProfile.get('teacherStatus'), 'rejected');

    console.log('Approval flow passed: pending list, admin guard, approve, reject, audit UID.');
  } finally {
    await Promise.all(
      [adminUid, ...teacherUids].map(async (uid) => {
        await db.collection('users').doc(uid).delete().catch(() => {});
        await auth.deleteUser(uid).catch(() => {});
      }),
    );
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
