// PostgreSQL connection pool + small helpers.
const { Pool, types } = require('pg');

// Return numbers as JS numbers instead of strings.
types.setTypeParser(1700, (v) => (v === null ? null : parseFloat(v))); // numeric
types.setTypeParser(20, (v) => (v === null ? null : parseInt(v, 10))); // bigint / count(*)

// Connection details come from .env (PGHOST, PGPORT, PGDATABASE, PGUSER, PGPASSWORD).
const pool = new Pool({ max: 10 });

/** Run one query. */
const q = (text, params) => pool.query(text, params);

/** Run several queries together: all saved, or nothing (rollback on any error). */
async function tx(fn) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (e) {
    await client.query('ROLLBACK').catch(() => {});
    throw e;
  } finally {
    client.release();
  }
}

module.exports = { pool, q, tx };
