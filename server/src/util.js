// Input checks and small shared helpers.
const { bad } = require('./errors');

const str = (v, { max = 500, trim = true } = {}) => {
  if (v == null) return '';
  if (typeof v !== 'string') throw bad('Invalid text value.');
  const s = trim ? v.trim() : v;
  if (s.length > max) throw bad(`Text is too long (max ${max} characters).`);
  return s;
};
const num = (v, { allowNull = true, min = 0 } = {}) => {
  if (v == null || v === '') {
    if (allowNull) return null;
    throw bad('A number is required.');
  }
  const n = Number(v);
  if (!Number.isFinite(n) || n < min) throw bad('Invalid number.');
  return n;
};
const int = (v, opts) => {
  const n = num(v, opts);
  return n == null ? null : Math.round(n);
};
const bool = (v) => v === true;
const oneOf = (v, list, msg) => {
  if (!list.includes(v)) throw bad(msg || `Must be one of: ${list.join(', ')}`);
  return v;
};

/** base64 string -> Buffer, with a size limit (bytes). */
function b64(v, maxBytes) {
  if (typeof v !== 'string' || !v) throw bad('Missing image data.');
  const buf = Buffer.from(v, 'base64');
  if (!buf.length) throw bad('Image data is empty.');
  if (buf.length >= maxBytes) throw bad(`Image is too large (max ${Math.floor(maxBytes / 1000)} KB). Please choose a smaller photo.`);
  return buf;
}

/** Same rule as the app: "TMT Steel Rod 12mm" -> "tmt-steel-rod-12mm". */
const materialKeyOf = (name) => name.toLowerCase().replace(/[^a-z0-9ऀ-ॿ]+/g, '-').replace(/^-+|-+$/g, '');

/** "Everest Hardware" -> "EH", "Khoj" -> "KH". */
function initialsOf(name) {
  const w = name.trim().split(/\s+/).filter(Boolean);
  if (!w.length) return 'S';
  if (w.length === 1) return w[0].slice(0, 2).toUpperCase();
  return (w[0][0] + w[1][0]).toUpperCase();
}

/** Formats NPR like the app ("NPR 1,250"). */
const npr = (n) => `NPR ${Number(n).toLocaleString('en-IN', { maximumFractionDigits: 2 })}`;
const qty = (n) => (Number(n) % 1 === 0 ? String(Math.trunc(n)) : String(n));

/** Sends stored image bytes, or 404. */
function sendImage(res, row) {
  if (!row) return res.status(404).json({ error: 'No photo.', code: 'not-found' });
  res.set('Content-Type', row.content_type || 'image/jpeg');
  res.set('Cache-Control', 'private, max-age=86400');
  res.send(row.bytes);
}

module.exports = { str, num, int, bool, oneOf, b64, materialKeyOf, initialsOf, npr, qty, sendImage };
