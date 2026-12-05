// Enquiries between buyers and suppliers, plus their conversation messages.
// Who can do what (same as the old firestore.rules):
//   buyer    — create, read own, send messages, accept quote / close
//   supplier — read ones sent to their business, mark opened, reply with a quote, close, send messages
//   admin    — read all, close, delete
const express = require('express');
const { q } = require('../db');
const { h, bad, denied, notFound } = require('../errors');
const { needProfile, needSupplier, isAdmin } = require('../auth');
const { notify, ownerOf } = require('../notify');
const S = require('../shape');
const { str, num, int, bool, npr, qty } = require('../util');

const r = express.Router();

async function loadEnquiry(req) {
  const { rows: [e] } = await q('SELECT * FROM enquiries WHERE id = $1', [req.params.id]);
  if (!e) throw notFound('Enquiry not found.');
  const isBuyer = e.buyer_uid === req.uid;
  const isSupplier = req.me?.role === 'supplier' && req.me.supplier_id === e.supplier_id;
  if (!isBuyer && !isSupplier && !isAdmin(req)) throw denied('This enquiry belongs to someone else.');
  return { e, isBuyer, isSupplier };
}

async function update(id, sets, vals) {
  const { rows } = await q(`UPDATE enquiries SET ${sets}, updated_at = now() WHERE id = $1 RETURNING *`, [id, ...vals]);
  return rows[0];
}

/** Buyer sends an enquiry about a live listing. Buyer and listing details are filled in here. */
r.post('/enquiries', h(async (req, res) => {
  const me = needProfile(req);
  const b = req.body || {};
  const quantity = num(b.quantity, { allowNull: false });
  if (!(quantity > 0)) throw bad('Enter the quantity you need.');
  const { rows: [l] } = await q(
    `SELECT l.*, s.name AS s_name FROM listings l JOIN suppliers s ON s.id = l.supplier_id
     WHERE l.id = $1 AND l.published AND NOT l.hidden`, [String(b.listingId || '')]);
  if (!l) throw notFound('This material is no longer available.');
  const sharePhone = bool(b.sharePhone);
  const message = str(b.message, { max: 1000 });
  const unit = str(b.unit, { max: 20 }) || l.unit;
  const { rows: [e] } = await q(
    `INSERT INTO enquiries (buyer_uid, buyer_name, buyer_phone, buyer_email, share_phone, supplier_id, supplier_name,
                            listing_id, listing_name, listing_image, quantity, unit, message, needed_by)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14) RETURNING *`,
    [req.uid, me.name, sharePhone ? me.phone : '', me.email, sharePhone, l.supplier_id, l.s_name,
      l.id, l.name, l.image, quantity, unit, message, b.neededBy ? str(b.neededBy, { max: 40 }) : null],
  );
  await notify({
    toUid: await ownerOf(l.supplier_id),
    fromUid: req.uid,
    type: 'enquiry',
    title: `New enquiry from ${me.name}`,
    body: `${l.name} · ${qty(quantity)} ${unit}${message ? ` — “${message}”` : ''}`,
    link: `/sp/enquiry/${e.id}`,
  });
  res.status(201).json(S.enquiry(e));
}));

/** The signed-in buyer's enquiries, newest first. */
r.get('/me/enquiries', h(async (req, res) => {
  const { rows } = await q('SELECT * FROM enquiries WHERE buyer_uid = $1 ORDER BY created_at DESC', [req.uid]);
  res.json(rows.map(S.enquiry));
}));

/** Enquiries sent to the signed-in supplier's business, newest first. */
r.get('/my/supplier/enquiries', h(async (req, res) => {
  const sid = needSupplier(req);
  const { rows } = await q('SELECT * FROM enquiries WHERE supplier_id = $1 ORDER BY created_at DESC', [sid]);
  res.json(rows.map(S.enquiry));
}));

r.get('/enquiries/:id', h(async (req, res) => {
  const { e } = await loadEnquiry(req);
  res.json(S.enquiry(e));
}));

/** Supplier opened a new enquiry for the first time. */
r.post('/enquiries/:id/open', h(async (req, res) => {
  const { e, isSupplier } = await loadEnquiry(req);
  if (!isSupplier) throw denied();
  if (e.status !== 'sent') return res.json(S.enquiry(e));
  res.json(S.enquiry(await update(e.id, "status = 'opened', opened_at = now()", [])));
}));

/** Supplier's reply with an optional quote: price per unit, delivery days, transport cost. */
r.post('/enquiries/:id/reply', h(async (req, res) => {
  const { e, isSupplier } = await loadEnquiry(req);
  if (!isSupplier) throw denied('Only the supplier can reply with a quote.');
  if (e.status === 'closed') throw bad('This enquiry is closed.');
  const b = req.body || {};
  const text = str(b.text, { max: 1000 });
  if (!text) throw bad('Write a reply to the buyer.');
  const price = num(b.quotePrice);
  const days = int(b.quoteDays);
  const updated = await update(e.id,
    `status = 'replied', last_reply = $2, quote_price = $3, quote_days = $4, transport_cost = $5, replied_at = now(),
     opened_at = COALESCE(opened_at, now())`,
    [text, price, days && days > 0 ? days : null, num(b.transportCost)]);
  await notify({
    toUid: e.buyer_uid,
    fromUid: req.uid,
    type: 'reply',
    title: price == null ? `${e.supplier_name} replied` : `${e.supplier_name} sent a quote: ${npr(price)} /${e.unit}`,
    body: `${e.listing_name}: ${text}`,
    link: `/enquiry/${e.id}`,
  });
  res.json(S.enquiry(updated));
}));

/** Close without accepting (buyer, supplier or admin). */
r.post('/enquiries/:id/close', h(async (req, res) => {
  const { e } = await loadEnquiry(req);
  res.json(S.enquiry(await update(e.id, "status = 'closed'", [])));
}));

/** Buyer accepts the supplier's quote: closed + accepted, and the supplier is told. */
r.post('/enquiries/:id/accept', h(async (req, res) => {
  const { e, isBuyer } = await loadEnquiry(req);
  if (!isBuyer) throw denied('Only the buyer can accept a quote.');
  const updated = await update(e.id, "status = 'closed', accepted = true", []);
  await notify({
    toUid: await ownerOf(e.supplier_id),
    fromUid: req.uid,
    type: 'accepted',
    title: `${e.buyer_name || 'A buyer'} accepted your quote`,
    body: `${e.listing_name} · ${qty(e.quantity)} ${e.unit}. Contact them to arrange delivery.`,
    link: `/sp/enquiry/${e.id}`,
  });
  res.json(S.enquiry(updated));
}));

// ------------------------------------------------------------------ conversation
r.get('/enquiries/:id/messages', h(async (req, res) => {
  const { e } = await loadEnquiry(req);
  const { rows } = await q('SELECT * FROM enquiry_messages WHERE enquiry_id = $1 ORDER BY created_at, id', [e.id]);
  res.json(rows.map(S.message));
}));

r.post('/enquiries/:id/messages', h(async (req, res) => {
  const { e, isBuyer, isSupplier } = await loadEnquiry(req);
  if (!isBuyer && !isSupplier) throw denied('Only the buyer and the supplier can send messages here.');
  const text = str(req.body?.text, { max: 2000 });
  if (!text) throw bad('Write a message.');
  const fromSupplier = isSupplier && !isBuyer;
  const senderName = fromSupplier ? e.supplier_name : (req.me?.name || e.buyer_name);
  const { rows: [m] } = await q(
    `INSERT INTO enquiry_messages (enquiry_id, sender_uid, sender_role, sender_name, text)
     VALUES ($1, $2, $3, $4, $5) RETURNING *`,
    [e.id, req.uid, fromSupplier ? 'supplier' : 'buyer', senderName, text]);
  await q('UPDATE enquiries SET updated_at = now() WHERE id = $1', [e.id]);
  if (fromSupplier) {
    await notify({ toUid: e.buyer_uid, fromUid: req.uid, type: 'message',
      title: `${e.supplier_name} sent a message`, body: `${e.listing_name}: ${text}`, link: `/enquiry/${e.id}` });
  } else {
    await notify({ toUid: await ownerOf(e.supplier_id), fromUid: req.uid, type: 'message',
      title: `${senderName || 'The buyer'} replied`, body: `${e.listing_name}: ${text}`, link: `/sp/enquiry/${e.id}` });
  }
  res.status(201).json(S.message(m));
}));

module.exports = r;
