const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const { doc, setDoc } = require('firebase/firestore');
const { getBytes, ref, uploadBytes } = require('firebase/storage');

const projectId = 'demo-paid-pdf-access';
const pdfId = 'sample-paid-pdf';
const teacherUid = 'teacher-1';
const objectPath = `paid-course-pdfs/${teacherUid}/${pdfId}`;
const pdfDocument = {
  teacherUid,
  title: 'Sample PDF',
  major: 'Engineering',
  priceMinorUnits: 5000,
  currency: 'EGP',
  storagePath: objectPath,
  sizeBytes: 3,
  status: 'published',
  createdAt: new Date(),
  updatedAt: new Date(),
};

async function main() {
  const testEnv = await initializeTestEnvironment({
    projectId,
    firestore: {
      rules: fs.readFileSync(path.resolve(__dirname, '../../firestore.rules'), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
    storage: {
      rules: fs.readFileSync(path.resolve(__dirname, '../../storage.rules'), 'utf8'),
      host: '127.0.0.1',
      port: 9199,
    },
  });

  try {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'paidCoursePdfs', pdfId), pdfDocument);
      await setDoc(
        doc(context.firestore(), 'users', 'individually-purchased', 'coursePurchases', pdfId),
        { pdfId, source: 'test' },
      );
      await uploadBytes(
        ref(context.storage(), objectPath),
        new Uint8Array([37, 80, 68]),
        { contentType: 'application/pdf' },
      );
    });

    const storageFor = (uid, premiumUntilMs) => testEnv.authenticatedContext(
      uid,
      premiumUntilMs === undefined ? {} : { premiumUntilMs },
    ).storage();
    const download = (uid, premiumUntilMs) => getBytes(
      ref(storageFor(uid, premiumUntilMs), objectPath),
    );

    await assertFails(download('no-entitlement'));
    console.log('PASS: denies download without Premium or individual purchase');

    await assertFails(download('expired-premium', Date.now() - 60_000));
    console.log('PASS: denies download after Premium expiry');

    await assertSucceeds(download('active-premium', Date.now() + 60_000));
    console.log('PASS: allows download while Premium is active');

    await assertSucceeds(download('individually-purchased'));
    console.log('PASS: individual purchase remains accessible after Premium expiry');
  } finally {
    await testEnv.cleanup();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
