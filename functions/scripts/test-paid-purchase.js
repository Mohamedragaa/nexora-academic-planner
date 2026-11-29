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

process.env.TEST_BILLING_ENABLED = 'true';

const { getFirestore } = require('firebase-admin/firestore');
const { simulatePaidPdfPurchase } = require('../index');

const projectId = 'demo-paid-purchase';
const pdfId = 'purchase-test-pdf';
const teacherUid = 'purchase-test-teacher';
const buyerUid = 'purchase-test-buyer';
const premiumUid = 'purchase-test-premium-buyer';
const objectPath = `paid-course-pdfs/${teacherUid}/${pdfId}`;
const pdfDocument = {
  teacherUid,
  title: 'Purchase Test PDF',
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
  const adminDb = getFirestore();

  try {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'paidCoursePdfs', pdfId), pdfDocument);
      await setDoc(
        doc(context.firestore(), 'users', premiumUid, 'premium', 'status'),
        {
          status: 'active',
          expiresAt: new Date(Date.now() + 60_000),
        },
      );
      await uploadBytes(
        ref(context.storage(), objectPath),
        new Uint8Array([37, 80, 68]),
        { contentType: 'application/pdf' },
      );
    });

    const buyRequest = (uid) => ({
      auth: { uid, token: {} },
      data: { pdfId },
    });

    const firstPurchase = await simulatePaidPdfPurchase.run(buyRequest(buyerUid));
    assert.equal(firstPurchase.mode, 'test');
    assert.equal(firstPurchase.charged, false);
    const purchaseRef = adminDb.collection('users').doc(buyerUid)
      .collection('coursePurchases').doc(pdfId);
    const purchase = await purchaseRef.get();
    assert.equal(purchase.get('pdfId'), pdfId);
    assert.equal(purchase.get('source'), 'test');
    console.log('PASS: test purchase creates a server-side entitlement without charging');

    await assertSucceeds(
      getBytes(ref(testEnv.authenticatedContext(buyerUid).storage(), objectPath)),
    );
    await assertFails(
      getBytes(ref(testEnv.authenticatedContext('unentitled-buyer').storage(), objectPath)),
    );
    console.log('PASS: purchased buyer can download; unentitled buyer cannot');

    const retry = await simulatePaidPdfPurchase.run(buyRequest(buyerUid));
    assert.equal(retry.alreadyPurchased, true);
    const purchases = await adminDb.collection('users').doc(buyerUid)
      .collection('coursePurchases').get();
    assert.equal(purchases.size, 1);
    console.log('PASS: retry is idempotent and creates no duplicate entitlement');

    const premiumPurchase = await simulatePaidPdfPurchase.run(buyRequest(premiumUid));
    assert.equal(premiumPurchase.alreadyIncluded, true);
    const premiumEntitlement = await adminDb.collection('users').doc(premiumUid)
      .collection('coursePurchases').doc(pdfId).get();
    assert.equal(premiumEntitlement.exists, false);
    console.log('PASS: active Premium includes the PDF without creating an individual purchase');
  } finally {
    await testEnv.cleanup();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
