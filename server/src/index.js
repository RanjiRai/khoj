// Khoj API server
//   Flutter app  --(Firebase login token)-->  this server  -->  PostgreSQL
require('dotenv').config({ path: require('path').join(__dirname, '..', '.env') });

const express = require('express');
const cors = require('cors');
const { q, pool } = require('./db');
const { authenticate } = require('./auth');
const { ApiError, h } = require('./errors');
const S = require('./shape');

const app = express();
app.disable('x-powered-by');
app.use(cors()); // the admin web portal runs on another address
app.use(express.json({ limit: '12mb' })); // photos are sent as base64 inside JSON

// ---- open to everyone ----
app.get('/health', h(async (_req, res) => {
  await q('SELECT 1');
  res.json({ ok: true, database: 'connected' });
}));
/** Marketplace settings (support contact, announcement banner…) — shown before log-in too. */
app.get('/api/settings', h(async (_req, res) => {
  const { rows } = await q('SELECT * FROM app_settings WHERE id = 1');
  res.json(rows[0] ? S.settings(rows[0]) : {});
}));

// ---- everything below needs a Firebase login ----
app.use('/api', authenticate);
app.use('/api', require('./routes/account'));
app.use('/api', require('./routes/catalog'));
app.use('/api', require('./routes/enquiries'));
app.use('/api', require('./routes/supplier'));
app.use('/api', require('./routes/admin'));

app.use((req, res) => res.status(404).json({ error: `No such API route: ${req.method} ${req.path}`, code: 'not-found' }));

// ---- errors -> JSON { error, code } the app can show ----
// eslint-disable-next-line no-unused-vars
app.use((err, req, res, _next) => {
  if (err instanceof ApiError) return res.status(err.status).json({ error: err.message, code: err.code });
  if (err.type === 'entity.too.large') return res.status(413).json({ error: 'Photos are too large. Please choose smaller photos.', code: 'too-large' });
  if (err.type === 'entity.parse.failed') return res.status(400).json({ error: 'Invalid request.', code: 'invalid-argument' });
  const pg = { 23505: [409, 'This already exists.'], 23514: [400, 'Some details are not valid.'],
    23503: [400, 'This refers to something that doesn’t exist.'], '22P02': [400, 'Invalid value.'] }[err.code];
  if (pg) return res.status(pg[0]).json({ error: pg[1], code: 'invalid-argument', detail: err.detail || err.constraint });
  console.error(`${req.method} ${req.path} failed:`, err);
  res.status(500).json({ error: 'Something went wrong on the server. Please try again.', code: 'internal' });
});

module.exports = app;

if (require.main === module) {
  const port = Number(process.env.PORT) || 8080;
  pool.query('SELECT current_database() AS db')
    .then(({ rows }) => {
      app.listen(port, '0.0.0.0', () => {
        console.log(`✓ Connected to PostgreSQL database "${rows[0].db}"`);
        console.log(`✓ Khoj API running on http://localhost:${port}`);
        console.log(`  Check it: open http://localhost:${port}/health in your browser`);
      });
    })
    .catch((e) => {
      console.error('\n✗ Could not connect to PostgreSQL:', e.message);
      console.error('  Check PGPASSWORD and PGDATABASE in the .env file, and that PostgreSQL is running.\n');
      process.exit(1);
    });
}
