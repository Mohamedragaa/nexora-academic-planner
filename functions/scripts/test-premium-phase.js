const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const { doc, setDoc, updateDoc } = require('firebase/firestore');

const projectId = 'demo-premium-phase';

async function main() {
  const testEnv = await initializeTestEnvironment({
    projectId,
    firestore: {
      rules: fs.readFileSync(path.resolve(__dirname, '../../firestore.rules'), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });

  try {
    const noPremiumUid = 'phase-no-premium';
    const premiumUid = 'phase-premium';
    const noPremiumDb = testEnv.authenticatedContext(noPremiumUid).firestore();
    const premiumDb = testEnv.authenticatedContext(premiumUid).firestore();
    const noPremiumCourse = doc(
      noPremiumDb,
      'users', noPremiumUid, 'roles', 'student', 'courses', 'extra-course',
    );
    const premiumCourse = doc(
      premiumDb,
      'users', premiumUid, 'roles', 'student', 'courses', 'extra-course',
    );

    await assertSucceeds(setDoc(
      doc(noPremiumDb, 'users', noPremiumUid, 'roles', 'student', 'courses', 'regular-course'),
      { name: 'Regular course', phase: 'first' },
    ));
    console.log('PASS: regular semester remains available without Premium');

    await assertFails(setDoc(noPremiumCourse, {
      name: 'Extra course',
      phase: 'extra',
    }));
    console.log('PASS: extra semester is denied without Premium');

    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), 'users', premiumUid, 'premium', 'status'),
        { status: 'active', expiresAt: new Date(Date.now() + 60_000) },
      );
    });

    await assertSucceeds(setDoc(premiumCourse, {
      name: 'Extra course',
      phase: 'extra',
    }));
    console.log('PASS: extra semester is allowed while Premium is active');

    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(
        doc(context.firestore(), 'users', premiumUid, 'premium', 'status'),
        { expiresAt: new Date(Date.now() - 1_000) },
      );
    });

    await assertFails(updateDoc(premiumCourse, {
      phase: 'extra',
      updatedAt: new Date(),
    }));
    console.log('PASS: extra semester is denied after Premium expires');
  } finally {
    await testEnv.cleanup();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
