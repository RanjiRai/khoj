// Admin portal. Every route here is for role = 'admin' only.
const express = require('express');
const { q, tx } = require('../db');
const { h, bad, notFound } = require('../errors');
const { needAdmin } = require('../auth');
const { notify } = require('../notify');
const S = require('../shape');
const { str, int, bool, oneOf } = require('../util');

const r = express.Router();
r.use('/admin', (req, _res, next) => { try { needAdmin(req); next(); } catch (e) { next(e); } });

// ------------------------------------------------------------------ dashboard
r.get('/admin/counts', h(async (_req, res) => {
  const { rows: [c] } = await q(`SELECT
    (SELECT count(*) FROM users WHERE role = 'buyer')                       AS buyers,
    (SELECT count(*) FROM suppliers)                                        AS suppliers,
    (SELECT count(*) FROM suppliers WHERE verification = 'pending')         AS pending_suppliers,
    (SELECT count(*) FROM listings WHERE published AND NOT hidden)          AS live_listings,
    (SELECT count(*) FROM listings WHERE hidden)                            AS hidden_listings,
    (SELECT count(*) FROM listings)                                         AS all_listings,
    (SELECT count(*) FROM enquiries WHERE status IN ('sent', 'opened'))     AS open_enquiries,
    (SELECT count(*) FROM enquiries WHERE status = 'sent')                  AS new_enquiries,
    (SELECT count(*) FROM categories)                                       AS categories,
    (SELECT count(*) FROM support_messages WHERE status = 'open')           AS open_support`);
  res.json({
    buyers: c.buyers, suppliers: c.suppliers, pendingSuppliers: c.pending_suppliers, liveListings: c.live_listings,
    hiddenListings: c.hidden_listings, allListings: c.all_listings, openEnquiries: c.open_enquiries,
    newEnquiries: c.new_enquiries, categories: c.categories, openSupport: c.open_support,
  });
}));

// ------------------------------------------------------------------ suppliers
r.get('/admin/suppliers', h(async (_req, res) => {
  const { rows } = await q(`${S.SUPPLIER_SELECT} ORDER BY lower(s.name)`);
  res.json(rows.map(S.supplier));
}));

r.get('/admin/suppliers/:id/log', h(async (req, res) => {
  const { rows } = await q('SELECT * FROM supplier_admin_log WHERE supplier_id = $1 ORDER BY at DESC, id DESC LIMIT 20', [req.params.id]);
  res.json(rows.map(S.adminLog));
}));

r.post('/admin/suppliers/:id/notes', h(async (req, res) => {
  const note = str(req.body?.note, { max: 1000 });
  if (!note) throw bad('Write a note.');
  const { rows } = await q(
    `INSERT INTO supplier_admin_log (supplier_id, by_name, action, note) VALUES ($1, $2, 'Note', $3) RETURNING *`,
    [req.params.id, req.me.name, note]);
  res.status(201).json(S.adminLog(rows[0]));
}));

/**
 * verified  -> Verified badge everywhere
 * pending   -> no badge
 * suspended -> no badge and every listing hidden from buyers
 * Leaving "suspended" un-hides only the listings the suspension hid.
 */
r.post('/admin/suppliers/:id/verification', h(async (req, res) => {
  const status = oneOf(req.body?.status, ['pending', 'verified', 'suspended']);
  const note = str(req.body?.note, { max: 1000 });
  const sup = await tx(async (c) => {
    const { rows: [s] } = await c.query(
      `UPDATE suppliers SET verification = $2, reviewed_at = now(),
              verified_at = CASE WHEN $2 = 'verified' THEN now() ELSE verified_at END, updated_at = now()
       WHERE id = $1 RETURNING *`, [req.params.id, status]);
    if (!s) throw notFound('Supplier not found.');
    if (status === 'suspended') {
      await c.query(
        `UPDATE listings SET hidden = true, hidden_reason = 'Supplier account on hold', hidden_by = 'suspension'
         WHERE supplier_id = $1 AND NOT hidden`, [s.id]);
    } else {
      await c.query(
        `UPDATE listings SET hidden = false, hidden_reason = NULL, hidden_by = NULL
         WHERE supplier_id = $1 AND hidden_by = 'suspension'`, [s.id]);
    }
    await c.query('INSERT INTO supplier_admin_log (supplier_id, by_name, action, note) VALUES ($1, $2, $3, $4)', [
      s.id, req.me.name,
      { verified: 'Verified the business', suspended: 'Suspended the account' }[status] || 'Set back to pending', note]);
    return s;
  });
  await notify({
    toUid: sup.owner_uid,
    fromUid: req.uid,
    type: status,
    title: { verified: 'You’re verified! 🎉', suspended: 'Your account is on hold' }[status] || 'Your verification is being reviewed again',
    body: {
      verified: `${sup.name} now shows the Verified badge on its profile and listings.`,
      suspended: 'Buyers can’t see your listings right now. Contact Khoj support to sort it out.',
    }[status] || 'Khoj admin is checking your details again. Buyers see “Verification pending”.',
    link: '/sp/verification',
  });
  const { rows } = await q(`${S.SUPPLIER_SELECT} WHERE s.id = $1`, [sup.id]);
  res.json(S.supplier(rows[0]));
}));

// ------------------------------------------------------------------ listings moderation
/** Every listing (unpublished and hidden too). ?supplier=ID for one supplier. */
r.get('/admin/listings', h(async (req, res) => {
  const vals = [];
  let where = '';
  if (req.query.supplier) { vals.push(String(req.query.supplier)); where = 'WHERE l.supplier_id = $1'; }
  const { rows } = await q(`${S.LISTING_SELECT} ${where} ORDER BY l.updated_at DESC`, vals);
  res.json(rows.map(S.listing));
}));

r.post('/admin/listings/:id/hide', h(async (req, res) => {
  const reason = str(req.body?.reason, { max: 300 });
  if (!reason) throw bad('Write the reason the supplier will see.');
  const { rows: [l] } = await q(
    `UPDATE listings SET hidden = true, hidden_reason = $2, hidden_by = 'admin', hidden_by_name = $3, hidden_at = now()
     WHERE id = $1 RETURNING id, name, supplier_id`, [req.params.id, reason, req.me.name]);
  if (!l) throw notFound('Listing not found.');
  const { rows: [s] } = await q('SELECT owner_uid FROM suppliers WHERE id = $1', [l.supplier_id]);
  await notify({ toUid: s?.owner_uid, fromUid: req.uid, type: 'hidden',
    title: `“${l.name}” was hidden by Khoj admin`,
    body: `Reason: ${reason}. Update the listing and save to request a review.`, link: `/sp/listing/${l.id}` });
  const { rows } = await q(`${S.LISTING_SELECT} WHERE l.id = $1`, [l.id]);
  res.json(S.listing(rows[0]));
}));

r.post('/admin/listings/:id/restore', h(async (req, res) => {
  const { rows: [l] } = await q(
    `UPDATE listings SET hidden = false, hidden_reason = NULL, hidden_by = NULL, hidden_by_name = NULL, hidden_at = NULL
     WHERE id = $1 RETURNING id, name, supplier_id`, [req.params.id]);
  if (!l) throw notFound('Listing not found.');
  const { rows: [s] } = await q('SELECT owner_uid FROM suppliers WHERE id = $1', [l.supplier_id]);
  await notify({ toUid: s?.owner_uid, fromUid: req.uid, type: 'restored',
    title: `“${l.name}” is visible again`,
    body: 'Khoj admin restored your listing. Buyers can find it in search and categories.', link: `/sp/listing/${l.id}` });
  const { rows } = await q(`${S.LISTING_SELECT} WHERE l.id = $1`, [l.id]);
  res.json(S.listing(rows[0]));
}));

// ------------------------------------------------------------------ categories
r.get('/admin/categories', h(async (_req, res) => {
  const { rows } = await q(`${S.CATEGORY_SELECT} ORDER BY c.sort_order, c.name_en`);
  res.json(rows.map(S.category));
}));

function categoryVals(b) {
  const nameEn = str(b.nameEn, { max: 60 });
  if (!nameEn) throw bad('Enter the English name.');
  return [nameEn, str(b.nameNe, { max: 60 }) || nameEn, str(b.image, { max: 120 }) || 'categories/construction',
    bool(b.featured), b.active !== false, int(b.order) ?? 0];
}
r.post('/admin/categories', h(async (req, res) => {
  const vals = categoryVals(req.body || {});
  // New id from the English name: "Paints & Coatings" -> "paints-coatings" (-2, -3… if taken)
  const base = vals[0].toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '') || 'category';
  let id = base;
  for (let n = 2; (await q('SELECT 1 FROM categories WHERE id = $1', [id])).rowCount; n++) id = `${base}-${n}`;
  await q(`INSERT INTO categories (id, name_en, name_ne, image, featured, active, sort_order)
           VALUES ($1, $2, $3, $4, $5, $6, $7)`, [id, ...vals]);
  const { rows } = await q(`${S.CATEGORY_SELECT} WHERE c.id = $1`, [id]);
  res.status(201).json(S.category(rows[0]));
}));
r.put('/admin/categories/:id', h(async (req, res) => {
  const { rowCount } = await q(
    `UPDATE categories SET name_en=$2, name_ne=$3, image=$4, featured=$5, active=$6, sort_order=$7, updated_at=now()
     WHERE id = $1`, [req.params.id, ...categoryVals(req.body || {})]);
  if (!rowCount) throw notFound('Category not found.');
  const { rows } = await q(`${S.CATEGORY_SELECT} WHERE c.id = $1`, [req.params.id]);
  res.json(S.category(rows[0]));
}));
r.delete('/admin/categories/:id', h(async (req, res) => {
  const { rows: [{ n }] } = await q('SELECT count(*)::int AS n FROM listings WHERE category_id = $1', [req.params.id]);
  if (n > 0) throw bad(`This category still has ${n} listing${n === 1 ? '' : 's'}. Move or delete them first, or switch the category off instead.`);
  await q('DELETE FROM categories WHERE id = $1', [req.params.id]);
  res.status(204).end();
}));

// ------------------------------------------------------------------ users & enquiries
r.get('/admin/users', h(async (_req, res) => {
  const { rows } = await q('SELECT * FROM users ORDER BY created_at DESC');
  res.json(rows.map(S.user));
}));
r.get('/admin/users/:uid/enquiry-count', h(async (req, res) => {
  const { rows: [{ n }] } = await q('SELECT count(*)::int AS n FROM enquiries WHERE buyer_uid = $1', [req.params.uid]);
  res.json({ count: n });
}));

/** Newest enquiries. ?limit=6 for the dashboard, ?since=ISO-date for charts (default newest 500). */
r.get('/admin/enquiries', h(async (req, res) => {
  const vals = [];
  let where = '';
  if (req.query.since) {
    const d = new Date(String(req.query.since));
    if (Number.isNaN(d.getTime())) throw bad('Invalid date.');
    vals.push(d); where = 'WHERE created_at >= $1';
  }
  const limit = Math.min(int(req.query.limit) || 500, 5000);
  const { rows } = await q(`SELECT * FROM enquiries ${where} ORDER BY created_at DESC LIMIT ${limit}`, vals);
  res.json(rows.map(S.enquiry));
}));
r.delete('/admin/enquiries/:id', h(async (req, res) => {
  await q('DELETE FROM enquiries WHERE id = $1', [req.params.id]);
  res.status(204).end();
}));

// ------------------------------------------------------------------ support inbox & settings
r.get('/admin/support', h(async (_req, res) => {
  const { rows } = await q('SELECT * FROM support_messages ORDER BY created_at DESC LIMIT 100');
  res.json(rows.map(S.support));
}));
r.patch('/admin/support/:id', h(async (req, res) => {
  const status = oneOf(req.body?.status, ['open', 'resolved']);
  const { rows } = await q('UPDATE support_messages SET status = $2 WHERE id = $1 RETURNING *', [req.params.id, status]);
  if (!rows[0]) throw notFound('Message not found.');
  res.json(S.support(rows[0]));
}));

r.patch('/admin/settings', h(async (req, res) => {
  const b = req.body || {};
  const cols = { marketplaceName: ['marketplace_name', 60], supportEmail: ['support_email', 120],
    supportPhone: ['support_phone', 30], announcement: ['announcement', 300] };
  const sets = [];
  const vals = [];
  const add = (col, v) => { vals.push(v); sets.push(`${col} = $${vals.length}`); };
  for (const [k, [col, max]] of Object.entries(cols)) if (k in b) add(col, str(b[k], { max }));
  if ('allowSupplierSignup' in b) add('allow_supplier_signup', bool(b.allowSupplierSignup));
  if ('requireDocuments' in b) add('require_documents', bool(b.requireDocuments));
  const { rows } = await q(
    `UPDATE app_settings SET ${[...sets, 'updated_at = now()'].join(', ')} WHERE id = 1 RETURNING *`, vals);
  res.json(S.settings(rows[0]));
}));

module.exports = r;
