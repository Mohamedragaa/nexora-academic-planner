const assert = require('node:assert/strict');

// This script invokes only the test-trial callable against local emulators.
process.env.TEST_BILLING_ENABLED = 'true';

const { getAuth } = require('firebase-admin/auth');
const { FieldValue, Timestamp, getFirestore } = require('firebase-admin/firestore');
const { startPremiumTestTrial } = require('../index');

const auth = getAuth();
const db = getFirestore();

async function main() {
  const uid = `premium-trial-${Date.now()}-${Math.random().toString(16).slice(2)}`;
  const premiumRef = db.collection('users').doc(uid)
    .collection('premium').doc('status');
  const request = { auth: { uid, token: {} }, data: {} };

  try {
    await auth.createUser({ uid, email: `${uid}@example.com` });

    const first = await startPremiumTestTrial.run(request);
    assert.equal(first.mode, 'test');
    assert.equal(first.charged, false);

    const initialStatus = await premiumRef.get();
    assert.equal(initialStatus.get('trialUsed'), true);
    const initialTrialStartedAt = initialStatus.get('trialStartedAt').toMillis();
    const firstExpiry = Date.parse(first.expiresAt);
    assert(firstExpiry > Date.now() + 6 * 24 * 60 * 60 * 1000);
    assert(firstExpiry <= Date.now() + 7 * 24 * 60 * 60 * 1000 + 60_000);

    const whileActive = await startPremiumTestTrial.run(request);
    assert.equal(whileActive.alreadyActive, true);
    assert.equal(whileActive.expiresAt, first.expiresAt);
    console.log('PASS: first Premium test trial grants seven days; active requests do not extend it');

    await premiumRef.update({
      expiresAt: Timestamp.fromMillis(Date.now() - 1_000),
      updatedAt: FieldValue.serverTimestamp(),
    });

    await assert.rejects(
      startPremiumTestTrial.run(request),
      (error) => error.code === 'failed-precondition',
    );

    const afterRetry = await premiumRef.get();
    assert.equal(afterRetry.get('trialUsed'), true);
    assert.equal(afterRetry.get('trialStartedAt').toMillis(), initialTrialStartedAt);
    assert(afterRetry.get('expiresAt').toMillis() < Date.now());
    console.log('PASS: expired trial cannot be restarted and its original start time is preserved');
  } finally {
    await premiumRef.delete().catch(() => {});
    await auth.deleteUser(uid).catch(() => {});
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
