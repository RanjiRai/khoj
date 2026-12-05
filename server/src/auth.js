// Checks the Firebase login token on every request and loads the Khoj profile.
//
// The app sends:   Authorization: Bearer <Firebase ID token>
// After this runs: req.uid, req.email, req.me (users row or null)
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { q } = require('./db');
const { ApiError, denied } = require('./errors');

// Verifying ID tokens only needs the project id — no service-account key file.
initializeApp({ projectId: process.env.FIREBASE_PROJECT_ID || 'khoj-nepal' });

let verify = (token) => getAuth().verifyIdToken(token);
/** Used by the automated tests only (replaces Firebase with a fake checker). */
const _setVerifierForTests = (fn) => { verify = fn; };

async function authenticate(req, _res, next) {
  try {
    const header = req.get('authorization') || '';
    const m = header.match(/^Bearer (.+)$/);
    if (!m) throw new ApiError(401, 'Please log in again.');
    let decoded;
    try {
      decoded = await verify(m[1]);
    } catch (_) {
      throw new ApiError(401, 'Your session has expired. Please log in again.');
    }
    req.uid = decoded.uid;
    req.email = (decoded.email || '').toLowerCase();
    req.emailVerified = decoded.email_verified === true;
    req.me = await loadProfile(req.uid, req.email, req.emailVerified);
    next();
  } catch (e) {
    next(e);
  }
}

/**
 * Finds users/{uid}. Test accounts loaded by khoj_database.sql have a temporary
 * uid "pending:<email>"; the first time that person logs in we swap in their real
 * Firebase uid (ON UPDATE CASCADE updates every linked row).
 */
async function loadProfile(uid, email, emailVerified) {
  const { rows } = await q('SELECT * FROM users WHERE uid = $1', [uid]);
  if (rows[0]) return rows[0];
  if (email && emailVerified) {
    const claimed = await q(
      'UPDATE users SET uid = $1, updated_at = now() WHERE uid = $2 RETURNING *',
      [uid, `pending:${email}`],
    );
    if (claimed.rows[0]) {
      console.log(`Linked test account ${email} to Firebase uid ${uid}`);
      return claimed.rows[0];
    }
    // Two requests can arrive together on the first log-in; the other one may have just linked it.
    const again = await q('SELECT * FROM users WHERE uid = $1', [uid]);
    if (again.rows[0]) return again.rows[0];
  }
  return null;
}

// ---- permission helpers (used inside routes) ----
function needProfile(req) {
  if (!req.me) throw new ApiError(404, 'No Khoj profile found for this account. Please create an account first.', 'no-profile');
  return req.me;
}
const isAdmin = (req) => req.me?.role === 'admin';
function needAdmin(req) {
  if (!isAdmin(req)) throw denied('Only Khoj administrators can do this.');
  return req.me;
}
/** Returns the signed-in supplier's business id. */
function needSupplier(req) {
  if (req.me?.role !== 'supplier' || !req.me.supplier_id) throw denied('Only suppliers can do this.');
  return req.me.supplier_id;
}

module.exports = { authenticate, needProfile, needAdmin, needSupplier, isAdmin, _setVerifierForTests };
