// The signed-in user's own account: profile, photo, addresses, saved items,
// notifications, support messages. Also the public marketplace settings.
const express = require('express');
const { q, tx } = require('../db');
const { h, bad, denied, notFound, ApiError } = require('../errors');
const { needProfile } = require('../auth');
const S = require('../shape');
const { str, bool, oneOf, b64, initialsOf, num, sendImage } = require('../util');

const r = express.Router();

// ------------------------------------------------------------------ profile
r.get('/me', h(async (req, res) => {
  res.json(S.user(needProfile(req)));
}));

/** Creates a buyer profile for the signed-in Firebase login (email sign-up or first Google log-in).
 *  If a profile already exists it is returned unchanged (the app checks the role). */
r.post('/me/buyer', h(async (req, res) => {
  if (req.me) return res.json(S.user(req.me));
  const b = req.body || {};
  const { rows } = await q(
    `INSERT INTO users (uid, name, email, role, phone, buyer_type, lang)
     VALUES ($1, $2, $3, 'buyer', $4, $5, $6) RETURNING *`,
    [req.uid, str(b.name, { max: 80 }) || 'Khoj buyer', req.email || str(b.email, { max: 120 }).toLowerCase(),
      str(b.phone, { max: 20 }), str(b.buyerType, { max: 30 }) || 'Individual', b.lang === 'ne' ? 'ne' : 'en'],
  );
  res.status(201).json(S.user(rows[0]));
}));

/** Creates a supplier account: profile + business (always "pending") + documents, all together. */
r.post('/me/supplier', h(async (req, res) => {
  if (req.me) throw new ApiError(409, 'This login already has a Khoj profile.');
  const { rows: [cfg] } = await q('SELECT * FROM app_settings WHERE id = 1');
  if (cfg && !cfg.allow_supplier_signup) throw denied('New supplier sign-ups are paused right now. Please try again later.');
  const b = req.body || {};
  const businessName = str(b.businessName, { max: 100 });
  const contact = str(b.contactPerson, { max: 80 });
  if (!businessName || !contact) throw bad('Business name and contact person are required.');
  const docs = b.documents && typeof b.documents === 'object' ? b.documents : {};
  const docEntries = Object.entries(docs).map(([k, v]) => [oneOf(k, ['registration', 'panVat', 'other']), b64(v, 900000)]);
  if (cfg?.require_documents && docEntries.length === 0) throw bad('Please add your registration document.');
  const address = str(b.address, { max: 200 });
  const city = str(b.city, { max: 60 });
  const phone = str(b.businessPhone, { max: 20 });
  const email = req.email || str(b.email, { max: 120 }).toLowerCase();
  const sid = req.uid; // same rule as before: the business id is the owner's uid

  const user = await tx(async (c) => {
    // users.supplier_id references suppliers, so create the user first without it
    await c.query(
      `INSERT INTO users (uid, name, email, role, phone, city, area, lang)
       VALUES ($1, $2, $3, 'supplier', $4, $5, $6, $7)`,
      [req.uid, contact, email, phone, city, address, b.lang === 'ne' ? 'ne' : 'en'],
    );
    await c.query(
      `INSERT INTO suppliers (id, owner_uid, name, initials, contact_person, business_phone, email, address, area, city,
                              lat, lng, type, categories, pan_vat, reg_no, verification, since, documents_updated_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, 'pending', $17, now())`,
      [sid, req.uid, businessName, initialsOf(businessName), contact, phone, email, address,
        address.split(',')[0].trim(), city, num(b.lat, { min: -90 }), num(b.lng, { min: -180 }),
        str(b.businessType, { max: 40 }), Array.isArray(b.categories) ? b.categories.map(String).slice(0, 20) : [],
        str(b.panVat, { max: 30 }), str(b.regNo, { max: 40 }), new Date().getFullYear()],
    );
    for (const [k, buf] of docEntries) {
      await c.query('INSERT INTO supplier_documents (supplier_id, doc_id, bytes) VALUES ($1, $2, $3)', [sid, k, buf]);
    }
    const { rows } = await c.query('UPDATE users SET supplier_id = $2 WHERE uid = $1 RETURNING *', [req.uid, sid]);
    return rows[0];
  });
  res.status(201).json(S.user(user));
}));

/** Edits your own profile. Role and supplier link can never be changed here. */
r.patch('/me', h(async (req, res) => {
  needProfile(req);
  const b = req.body || {};
  const fields = { name: 80, phone: 20, city: 60, area: 120, buyerType: 30 };
  const sets = [];
  const vals = [req.uid];
  for (const [k, max] of Object.entries(fields)) {
    if (k in b) {
      vals.push(str(b[k], { max }));
      sets.push(`${k === 'buyerType' ? 'buyer_type' : k} = $${vals.length}`);
    }
  }
  if ('lang' in b) {
    vals.push(b.lang === 'ne' ? 'ne' : 'en');
    sets.push(`lang = $${vals.length}`);
  }
  if (!sets.length) return res.json(S.user(req.me));
  const { rows } = await q(`UPDATE users SET ${sets.join(', ')}, updated_at = now() WHERE uid = $1 RETURNING *`, vals);
  res.json(S.user(rows[0]));
}));

/** Buyers delete their own data. The app checks the password with Firebase first,
 *  calls this, then deletes the Firebase login. */
r.delete('/me', h(async (req, res) => {
  const me = needProfile(req);
  if (me.role !== 'buyer') throw denied('Only buyer accounts can be deleted from the app. Contact Khoj support.');
  await q('DELETE FROM users WHERE uid = $1', [req.uid]); // addresses, saved, notifications, enquiries… cascade
  res.status(204).end();
}));

// ------------------------------------------------------------------ profile photo
r.get('/users/:uid/photo', h(async (req, res) => {
  const { rows } = await q('SELECT bytes, content_type FROM user_photos WHERE uid = $1', [req.params.uid]);
  sendImage(res, rows[0]);
}));

/** Body: { "bytes": "<base64>" }  — or { "bytes": null } to remove. */
r.put('/me/photo', h(async (req, res) => {
  needProfile(req);
  const raw = req.body?.bytes;
  const user = await tx(async (c) => {
    if (raw == null) {
      await c.query('DELETE FROM user_photos WHERE uid = $1', [req.uid]);
      return (await c.query('UPDATE users SET photo_version = 0 WHERE uid = $1 RETURNING *', [req.uid])).rows[0];
    }
    await c.query(
      `INSERT INTO user_photos (uid, bytes) VALUES ($1, $2)
       ON CONFLICT (uid) DO UPDATE SET bytes = EXCLUDED.bytes, updated_at = now()`,
      [req.uid, b64(raw, 400000)],
    );
    return (await c.query('UPDATE users SET photo_version = photo_version + 1 WHERE uid = $1 RETURNING *', [req.uid])).rows[0];
  });
  res.json(S.user(user));
}));

// ------------------------------------------------------------------ addresses
r.get('/me/addresses', h(async (req, res) => {
  const { rows } = await q('SELECT * FROM addresses WHERE uid = $1 ORDER BY is_default DESC, label, updated_at DESC', [req.uid]);
  res.json(rows.map(S.address));
}));

async function saveAddress(req, id) {
  needProfile(req);
  const b = req.body || {};
  const area = str(b.area, { max: 120 });
  if (!area) throw bad('Enter the area or street.');
  const vals = [
    oneOf(b.label || 'Other', ['Home', 'Site', 'Office', 'Other']), str(b.name, { max: 80 }), str(b.phone, { max: 20 }),
    area, str(b.city, { max: 60 }), str(b.landmark, { max: 200 }), bool(b.isDefault),
  ];
  return tx(async (c) => {
    if (bool(b.isDefault)) await c.query('UPDATE addresses SET is_default = false WHERE uid = $1 AND is_default', [req.uid]);
    if (id) {
      const { rows } = await c.query(
        `UPDATE addresses SET label=$3, name=$4, phone=$5, area=$6, city=$7, landmark=$8, is_default=$9, updated_at=now()
         WHERE id = $1 AND uid = $2 RETURNING *`, [id, req.uid, ...vals]);
      if (!rows[0]) throw notFound('Address not found.');
      return rows[0];
    }
    const { rows } = await c.query(
      `INSERT INTO addresses (uid, label, name, phone, area, city, landmark, is_default)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING *`, [req.uid, ...vals]);
    return rows[0];
  });
}
r.post('/me/addresses', h(async (req, res) => res.status(201).json(S.address(await saveAddress(req, null)))));
r.put('/me/addresses/:id', h(async (req, res) => res.json(S.address(await saveAddress(req, req.params.id)))));
r.delete('/me/addresses/:id', h(async (req, res) => {
  await q('DELETE FROM addresses WHERE id = $1 AND uid = $2', [req.params.id, req.uid]);
  res.status(204).end();
}));

// ------------------------------------------------------------------ saved materials / suppliers
r.get('/me/saved', h(async (req, res) => {
  const vals = [req.uid];
  let where = 'uid = $1';
  if (req.query.type) { vals.push(String(req.query.type)); where += ' AND type = $2'; }
  const { rows } = await q(`SELECT * FROM saved_items WHERE ${where} ORDER BY saved_at DESC`, vals);
  res.json(rows.map((x) => ({ type: x.type, refId: x.ref_id, savedAt: x.saved_at.toISOString() })));
}));
r.put('/me/saved/:type/:refId', h(async (req, res) => {
  needProfile(req);
  const type = oneOf(req.params.type, ['listing', 'supplier']);
  await q('INSERT INTO saved_items (uid, type, ref_id) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING', [req.uid, type, req.params.refId]);
  res.status(204).end();
}));
r.delete('/me/saved/:type/:refId', h(async (req, res) => {
  await q('DELETE FROM saved_items WHERE uid = $1 AND type = $2 AND ref_id = $3', [req.uid, req.params.type, req.params.refId]);
  res.status(204).end();
}));

// ------------------------------------------------------------------ notifications
r.get('/me/notifications', h(async (req, res) => {
  const { rows } = await q('SELECT * FROM notifications WHERE uid = $1 ORDER BY created_at DESC LIMIT 60', [req.uid]);
  res.json(rows.map(S.notification));
}));
/** Unread notification types, so the app can apply the user's muted groups to the 🔔 badge. */
r.get('/me/notifications/unread', h(async (req, res) => {
  const { rows } = await q('SELECT type, count(*)::int AS n FROM notifications WHERE uid = $1 AND NOT read GROUP BY type', [req.uid]);
  res.json(Object.fromEntries(rows.map((x) => [x.type, x.n])));
}));
r.post('/me/notifications/read-all', h(async (req, res) => {
  await q('UPDATE notifications SET read = true WHERE uid = $1 AND NOT read', [req.uid]);
  res.status(204).end();
}));
r.post('/me/notifications/:id/read', h(async (req, res) => {
  await q('UPDATE notifications SET read = true WHERE id = $1 AND uid = $2', [req.params.id, req.uid]);
  res.status(204).end();
}));
r.delete('/me/notifications/:id', h(async (req, res) => {
  await q('DELETE FROM notifications WHERE id = $1 AND uid = $2', [req.params.id, req.uid]);
  res.status(204).end();
}));

// ------------------------------------------------------------------ contact support
r.post('/support', h(async (req, res) => {
  const b = req.body || {};
  const message = str(b.message, { max: 2000 });
  if (message.length < 5) throw bad('Please write a little more (at least 5 characters).');
  const { rows } = await q(
    `INSERT INTO support_messages (uid, name, email, phone, role, topic, message)
     VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
    [req.me ? req.uid : null, str(b.name, { max: 80 }), str(b.email, { max: 120 }), str(b.phone, { max: 20 }),
      req.me?.role || str(b.role, { max: 20 }), str(b.topic, { max: 60 }), message],
  );
  res.status(201).json(S.support(rows[0]));
}));

module.exports = r;
