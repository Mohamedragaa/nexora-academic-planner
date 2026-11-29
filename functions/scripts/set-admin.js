// Run locally for a trusted administrator account only.
// Keep the service-account JSON outside this project and never commit it.
const admin = require('firebase-admin');
const path = require('path');

const keyPath = process.env.GOOGLE_APPLICATION_CREDENTIALS;
const uid = process.argv[2];

if (!keyPath || !uid) {
  console.error(
    'Usage: set GOOGLE_APPLICATION_CREDENTIALS=PATH_TO_SERVICE_ACCOUNT_JSON, then node scripts/set-admin.js FIREBASE_AUTH_UID',
  );
  process.exit(1);
}

admin.initializeApp({
  credential: admin.credential.cert(require(path.resolve(keyPath))),
});

admin.auth().setCustomUserClaims(uid, { admin: true })
  .then(() => {
    console.log(`Admin claim assigned to UID: ${uid}`);
    return admin.app().delete();
  })
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  });
