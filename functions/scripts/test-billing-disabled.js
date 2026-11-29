const assert = require('node:assert/strict');

// Confirm the default server behavior, even if the shell has a local override.
delete process.env.TEST_BILLING_ENABLED;

const {
  simulatePaidPdfPurchase,
  startPremiumTestTrial,
} = require('../index');

async function main() {
  const request = {
    auth: { uid: 'billing-disabled-test-user', token: {} },
    data: { pdfId: 'sample-pdf' },
  };

  for (const [name, callable] of [
    ['PDF test purchase', simulatePaidPdfPurchase],
    ['Premium test trial', startPremiumTestTrial],
  ]) {
    await assert.rejects(
      callable.run(request),
      (error) => error.code === 'failed-precondition',
      `${name} must be disabled unless test billing is explicitly enabled`,
    );
    console.log(`PASS: ${name} is rejected when test billing is disabled`);
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
