// In-app notifications. The server writes them when something happens,
// so nobody can send fake notifications from a modified app.
const { q } = require('./db');

const cut = (s, n) => (s.length > n ? `${s.slice(0, n - 3)}…` : s);

/**
 * Best effort: a failed notification never breaks the main action.
 * `db` can be a transaction client so the notification is saved together with the change.
 */
async function notify({ toUid, fromUid, type, title, body = '', link = '' }, db = { query: q }) {
  if (!toUid || toUid === fromUid) return;
  try {
    await db.query(
      `INSERT INTO notifications (uid, type, title, body, link, from_uid) VALUES ($1, $2, $3, $4, $5, $6)`,
      [toUid, type, cut(title, 110), cut(body, 380), cut(link, 200), fromUid || null],
    );
  } catch (e) {
    console.warn('notify failed:', e.message);
  }
}

/** The login that owns a supplier business. */
async function ownerOf(supplierId, db = { query: q }) {
  const { rows } = await db.query('SELECT owner_uid FROM suppliers WHERE id = $1', [supplierId]);
  return rows[0]?.owner_uid || null;
}

module.exports = { notify, ownerOf };
