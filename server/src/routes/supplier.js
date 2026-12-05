// Supplier portal: the signed-in supplier's own business, listings, photos and documents.
const express = require('express');
const { q, tx } = require('../db');
const { h, bad, notFound } = require('../errors');
const { needSupplier } = require('../auth');
const S = require('../shape');
const { str, num, bool, oneOf, b64, materialKeyOf, initialsOf } = require('../util');

const r = express.Router();

async function myListing(c, sid, id) {
  const { rows: [l] } = await c.query('SELECT * FROM listings WHERE id = $1 AND supplier_id = $2', [id, sid]);
  if (!l) throw notFound('Listing not found.');
  return l;
}
async function listingJson(id) {
  const { rows } = await q(`${S.LISTING_SELECT} WHERE l.id = $1`, [id]);
  return S.listing(rows[0]);
}

// ------------------------------------------------------------------ business profile
r.get('/my/supplier', h(async (req, res) => {
  const sid = needSupplier(req);
  const { rows } = await q(`${S.SUPPLIER_SELECT} WHERE s.id = $1`, [sid]);
  if (!rows[0]) throw notFound('Business not found.');
  res.json(S.supplier(rows[0]));
}));

/** Edits the business. Verification and owner can never be changed here (admins only). */
r.patch('/my/supplier', h(async (req, res) => {
  const sid = needSupplier(req);
  const b = req.body || {};
  const text = { name: ['name', 100], contactPerson: ['contact_person', 80], businessPhone: ['business_phone', 20],
    address: ['address', 200], area: ['area', 120], city: ['city', 60], type: ['type', 40], about: ['about', 1500],
    replyTime: ['reply_time', 20], panVat: ['pan_vat', 30], regNo: ['reg_no', 40] };
  const sets = [];
  const vals = [sid];
  const add = (col, v) => { vals.push(v); sets.push(`${col} = $${vals.length}`); };
  for (const [k, [col, max]] of Object.entries(text)) if (k in b) add(col, str(b[k], { max }));
  if ('name' in b) add('initials', initialsOf(str(b.name, { max: 100 })));
  if ('categories' in b) {
    if (!Array.isArray(b.categories) || !b.categories.length) throw bad('Choose at least one category.');
    add('categories', b.categories.map(String).slice(0, 20));
  }
  if (b.geo && typeof b.geo === 'object') { add('lat', num(b.geo.lat, { min: -90 })); add('lng', num(b.geo.lng, { min: -180 })); }
  if (sets.length) await q(`UPDATE suppliers SET ${sets.join(', ')}, updated_at = now() WHERE id = $1`, vals);
  const { rows } = await q(`${S.SUPPLIER_SELECT} WHERE s.id = $1`, [sid]);
  res.json(S.supplier(rows[0]));
}));

/** Logo / cover photo. Body: { "bytes": "<base64>" } or { "bytes": null } to remove. */
r.put('/my/supplier/media/:kind', h(async (req, res) => {
  const sid = needSupplier(req);
  const kind = oneOf(req.params.kind, ['logo', 'cover']);
  const col = `${kind}_version`;
  const raw = req.body?.bytes;
  await tx(async (c) => {
    if (raw == null) {
      await c.query('DELETE FROM supplier_media WHERE supplier_id = $1 AND kind = $2', [sid, kind]);
      await c.query(`UPDATE suppliers SET ${col} = 0 WHERE id = $1`, [sid]);
    } else {
      await c.query(
        `INSERT INTO supplier_media (supplier_id, kind, bytes) VALUES ($1, $2, $3)
         ON CONFLICT (supplier_id, kind) DO UPDATE SET bytes = EXCLUDED.bytes, updated_at = now()`,
        [sid, kind, b64(raw, 700000)]);
      await c.query(`UPDATE suppliers SET ${col} = ${col} + 1 WHERE id = $1`, [sid]);
    }
  });
  const { rows } = await q(`${S.SUPPLIER_SELECT} WHERE s.id = $1`, [sid]);
  res.json(S.supplier(rows[0]));
}));

/** Adds or replaces verification documents. Body: { "registration": "<base64>", "panVat": "…", "other": "…" } */
r.put('/my/supplier/documents', h(async (req, res) => {
  const sid = needSupplier(req);
  const entries = Object.entries(req.body || {});
  if (!entries.length) throw bad('Add at least one document photo.');
  await tx(async (c) => {
    for (const [k, v] of entries) {
      await c.query(
        `INSERT INTO supplier_documents (supplier_id, doc_id, bytes) VALUES ($1, $2, $3)
         ON CONFLICT (supplier_id, doc_id) DO UPDATE SET bytes = EXCLUDED.bytes, uploaded_at = now()`,
        [sid, oneOf(k, ['registration', 'panVat', 'other']), b64(v, 900000)]);
    }
    await c.query('UPDATE suppliers SET documents_updated_at = now() WHERE id = $1', [sid]);
  });
  res.status(204).end();
}));

// ------------------------------------------------------------------ listings
/** All of my listings, drafts and hidden ones included. */
r.get('/my/listings', h(async (req, res) => {
  const sid = needSupplier(req);
  const { rows } = await q(`${S.LISTING_SELECT} WHERE l.supplier_id = $1 ORDER BY l.updated_at DESC`, [sid]);
  res.json(rows.map(S.listing));
}));

/**
 * Create (POST) or update (PUT /:id) a listing.
 * photos: null/missing = unchanged, [] = remove all, ["<base64>", …] = up to 3, first is the cover.
 * Listing and photos are saved together.
 */
async function saveListing(req, id) {
  const sid = needSupplier(req);
  const b = req.body || {};
  const name = str(b.name, { max: 120 });
  if (!name) throw bad('Enter the material name.');
  const { rows: [cat] } = await q('SELECT id FROM categories WHERE id = $1', [String(b.categoryId || '')]);
  if (!cat) throw bad('Choose a category.');
  const price = num(b.price);
  const priceMax = num(b.priceMax);
  if (price != null && priceMax != null && priceMax < price) throw bad('The highest price can’t be lower than the starting price.');
  const specs = {};
  if (b.specs && typeof b.specs === 'object') {
    for (const [k, v] of Object.entries(b.specs).slice(0, 20)) specs[str(k, { max: 40 })] = str(String(v), { max: 120 });
  }
  const photos = Array.isArray(b.photos) ? b.photos.slice(0, 3).map((p) => b64(p, 700000)) : null;
  const vals = [sid, cat.id, materialKeyOf(name), name, str(b.grade, { max: 60 }), str(b.unit, { max: 20 }) || 'unit',
    price, priceMax, oneOf(b.stock || 'in', ['in', 'low', 'out']), str(b.minOrder, { max: 40 }),
    str(b.image, { max: 120 }) || `categories/${cat.id}`, str(b.description, { max: 2000 }), JSON.stringify(specs),
    b.published !== false];

  return tx(async (c) => {
    let lid = id;
    if (id) {
      await myListing(c, sid, id);
      await c.query(
        `UPDATE listings SET category_id=$2, material_key=$3, name=$4, grade=$5, unit=$6, price=$7, price_max=$8, stock=$9,
                min_order=$10, image=$11, description=$12, specs=$13, published=$14, updated_at=now()
         WHERE id = $15 AND supplier_id = $1`, [...vals, id]);
    } else {
      const { rows } = await c.query(
        `INSERT INTO listings (supplier_id, category_id, material_key, name, grade, unit, price, price_max, stock,
                               min_order, image, description, specs, published)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14) RETURNING id`, vals);
      lid = rows[0].id;
    }
    if (photos) {
      await c.query('DELETE FROM listing_photos WHERE listing_id = $1', [lid]);
      for (let i = 0; i < photos.length; i++) {
        await c.query('INSERT INTO listing_photos (listing_id, slot, bytes) VALUES ($1, $2, $3)', [lid, i, photos[i]]);
      }
      await c.query('UPDATE listings SET photo_count = $2, photo_version = photo_version + 1 WHERE id = $1', [lid, photos.length]);
    }
    return lid;
  });
}
r.post('/my/listings', h(async (req, res) => res.status(201).json(await listingJson(await saveListing(req, null)))));
r.put('/my/listings/:id', h(async (req, res) => res.json(await listingJson(await saveListing(req, req.params.id)))));

/** Quick changes from the list: { "stock": "low" } and/or { "published": false }. */
r.patch('/my/listings/:id', h(async (req, res) => {
  const sid = needSupplier(req);
  const b = req.body || {};
  await myListing({ query: q }, sid, req.params.id);
  if ('stock' in b) await q('UPDATE listings SET stock = $2, updated_at = now() WHERE id = $1', [req.params.id, oneOf(b.stock, ['in', 'low', 'out'])]);
  if ('published' in b) await q('UPDATE listings SET published = $2, updated_at = now() WHERE id = $1', [req.params.id, bool(b.published)]);
  res.json(await listingJson(req.params.id));
}));

r.delete('/my/listings/:id', h(async (req, res) => {
  const sid = needSupplier(req);
  await q('DELETE FROM listings WHERE id = $1 AND supplier_id = $2', [req.params.id, sid]); // photos cascade
  res.status(204).end();
}));

module.exports = r;
