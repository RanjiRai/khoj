// What buyers browse: categories, listings, suppliers, photos and reviews.
const express = require('express');
const { q, tx } = require('../db');
const { h, bad, denied, notFound } = require('../errors');
const { needProfile, needAdmin, isAdmin } = require('../auth');
const { notify, ownerOf } = require('../notify');
const S = require('../shape');
const { str, int, sendImage } = require('../util');

const r = express.Router();
const VISIBLE = 'l.published AND NOT l.hidden';

// ------------------------------------------------------------------ categories
/** Active categories, featured first, then by order. */
r.get('/categories', h(async (_req, res) => {
  const { rows } = await q(`${S.CATEGORY_SELECT} WHERE c.active ORDER BY c.featured DESC, c.sort_order, c.name_en`);
  res.json(rows.map(S.category));
}));
r.get('/categories/:id', h(async (req, res) => {
  const { rows } = await q(`${S.CATEGORY_SELECT} WHERE c.id = $1`, [req.params.id]);
  if (!rows[0]) throw notFound('Category not found.');
  res.json(S.category(rows[0]));
}));

// ------------------------------------------------------------------ listings (buyers see live ones only)
/**
 * GET /listings                 every live listing
 * GET /listings?category=ID     live listings in a category
 * GET /listings?material=KEY    live listings of one material (all suppliers)
 * GET /listings?supplier=ID     live listings of one supplier
 * GET /listings?limit=12        newest N
 */
r.get('/listings', h(async (req, res) => {
  const where = [VISIBLE];
  const vals = [];
  for (const [param, col] of [['category', 'l.category_id'], ['material', 'l.material_key'], ['supplier', 'l.supplier_id']]) {
    if (req.query[param]) { vals.push(String(req.query[param])); where.push(`${col} = $${vals.length}`); }
  }
  const limit = Math.min(int(req.query.limit) || 500, 500);
  const { rows } = await q(`${S.LISTING_SELECT} WHERE ${where.join(' AND ')} ORDER BY l.updated_at DESC LIMIT ${limit}`, vals);
  res.json(rows.map(S.listing));
}));

/** Search: every word must appear (as the start of a word) in the name, grade, category,
 *  supplier or material key. Nepali text works too. */
r.get('/listings/search', h(async (req, res) => {
  const words = String(req.query.q || '').toLowerCase().replace(/[^a-z0-9ऀ-ॿ ]+/g, ' ')
    .split(/\s+/).filter((w) => w.length >= 2).slice(0, 6);
  if (!words.length) return res.json([]);
  const haystack = `lower(l.name || ' ' || l.grade || ' ' || c.name_en || ' ' || c.name_ne || ' ' || s.name || ' ' || replace(l.material_key, '-', ' '))`;
  const conds = words.map((_, i) => `${haystack} ~ ('(^|[^a-z0-9\\u0900-\\u097f])' || $${i + 1})`);
  const sql = `${S.LISTING_SELECT} JOIN categories c ON c.id = l.category_id
               WHERE ${VISIBLE} AND ${conds.join(' AND ')} ORDER BY l.updated_at DESC LIMIT 100`;
  // escape regex characters in the words (only a-z, 0-9 and Devanagari remain, but be safe)
  const { rows } = await q(sql, words.map((w) => w.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')));
  res.json(rows.map(S.listing));
}));

/** One listing: buyers see it when live; its supplier and admins always. */
r.get('/listings/:id', h(async (req, res) => {
  const { rows } = await q(`${S.LISTING_SELECT} WHERE l.id = $1`, [req.params.id]);
  const l = rows[0];
  if (!l) throw notFound('This material is no longer available.');
  const mine = req.me?.role === 'supplier' && req.me.supplier_id === l.supplier_id;
  if (!(l.published && !l.hidden) && !mine && !isAdmin(req)) throw notFound('This material is no longer available.');
  res.json(S.listing(l));
}));

r.get('/listings/:id/photos/:slot', h(async (req, res) => {
  const { rows } = await q('SELECT bytes, content_type FROM listing_photos WHERE listing_id = $1 AND slot = $2',
    [req.params.id, int(req.params.slot)]);
  sendImage(res, rows[0]);
}));

// ------------------------------------------------------------------ suppliers
/** Suppliers buyers can browse (not suspended). */
r.get('/suppliers', h(async (_req, res) => {
  const { rows } = await q(`${S.SUPPLIER_SELECT} WHERE s.verification <> 'suspended' ORDER BY s.name`);
  res.json(rows.map(S.supplier));
}));
r.get('/suppliers/:id', h(async (req, res) => {
  const { rows } = await q(`${S.SUPPLIER_SELECT} WHERE s.id = $1`, [req.params.id]);
  if (!rows[0]) throw notFound('Supplier not found.');
  res.json(S.supplier(rows[0]));
}));
r.get('/suppliers/:id/media/:kind', h(async (req, res) => {
  const { rows } = await q('SELECT bytes, content_type FROM supplier_media WHERE supplier_id = $1 AND kind = $2',
    [req.params.id, req.params.kind]);
  sendImage(res, rows[0]);
}));

/** Verification documents: PRIVATE — only the owner and admins. Returns { key: base64 }. */
r.get('/suppliers/:id/documents', h(async (req, res) => {
  const mine = req.me?.supplier_id === req.params.id && req.me.role === 'supplier';
  if (!mine && !isAdmin(req)) throw denied('Only the business owner and Khoj admins can see these documents.');
  const { rows } = await q('SELECT doc_id, bytes FROM supplier_documents WHERE supplier_id = $1', [req.params.id]);
  res.json(Object.fromEntries(rows.map((d) => [d.doc_id, d.bytes.toString('base64')])));
}));

// ------------------------------------------------------------------ reviews
r.get('/suppliers/:id/reviews', h(async (req, res) => {
  const limit = Math.min(int(req.query.limit) || 30, 100);
  const { rows } = await q(`SELECT * FROM reviews WHERE supplier_id = $1 ORDER BY updated_at DESC LIMIT ${limit}`, [req.params.id]);
  res.json(rows.map(S.review));
}));
r.get('/suppliers/:id/reviews/mine', h(async (req, res) => {
  const { rows } = await q('SELECT * FROM reviews WHERE supplier_id = $1 AND buyer_uid = $2', [req.params.id, req.uid]);
  res.json(rows[0] ? S.review(rows[0]) : null);
}));

/** One review per buyer per supplier, only after an enquiry the supplier replied to (or that was closed). */
r.put('/suppliers/:id/reviews/mine', h(async (req, res) => {
  const me = needProfile(req);
  const b = req.body || {};
  const rating = int(b.rating);
  if (!(rating >= 1 && rating <= 5)) throw bad('Choose a rating from 1 to 5 stars.');
  const text = str(b.text, { max: 500 });
  const { rows: [e] } = await q('SELECT * FROM enquiries WHERE id = $1', [String(b.enquiryId || '')]);
  if (!e || e.buyer_uid !== req.uid || e.supplier_id !== req.params.id || !['replied', 'closed'].includes(e.status)) {
    throw denied('You can review a supplier after they reply to your enquiry.');
  }
  const { rows: [old] } = await q('SELECT rating FROM reviews WHERE supplier_id = $1 AND buyer_uid = $2', [req.params.id, req.uid]);
  const { rows } = await q(
    `INSERT INTO reviews (supplier_id, buyer_uid, enquiry_id, rating, text, buyer_name, listing_name)
     VALUES ($1, $2, $3, $4, $5, $6, $7)
     ON CONFLICT (supplier_id, buyer_uid) DO UPDATE
       SET enquiry_id = EXCLUDED.enquiry_id, rating = EXCLUDED.rating, text = EXCLUDED.text,
           buyer_name = EXCLUDED.buyer_name, listing_name = EXCLUDED.listing_name, updated_at = now()
     RETURNING *`,
    [req.params.id, req.uid, e.id, rating, text, me.name, e.listing_name],
  );
  await notify({
    toUid: await ownerOf(req.params.id),
    fromUid: req.uid,
    type: 'review',
    title: `${'★'.repeat(rating)} ${old ? 'Updated review' : 'New review'} from ${me.name}`,
    body: text ? `“${text}”` : e.listing_name,
    link: '/sp/reviews',
  });
  res.json(S.review(rows[0]));
}));

/** Admin: remove a spam review. */
r.delete('/suppliers/:id/reviews/:buyerUid', h(async (req, res) => {
  needAdmin(req);
  await q('DELETE FROM reviews WHERE supplier_id = $1 AND buyer_uid = $2', [req.params.id, req.params.buyerUid]);
  res.status(204).end();
}));

module.exports = r;
