-- =====================================================================
-- Khoj (खोज) — PostgreSQL database: tables + test data
-- Run in pgAdmin: select the "khoj" database → Tools → Query Tool →
-- open this file → Execute (F5).
--
-- ⚠ Safe to run again, but it DELETES all tables and data first
--   and puts the test data back.
--
-- Logins stay in Firebase Authentication. users.uid = the Firebase uid.
-- The test users below start with a temporary uid "pending:<email>".
-- The first time each one logs in, the API server swaps in their real
-- Firebase uid (ON UPDATE CASCADE fixes every linked row automatically).
-- =====================================================================

BEGIN;

DROP TABLE IF EXISTS
  app_settings, support_messages, notifications, saved_items, addresses,
  enquiry_messages, enquiries, listing_photos, listings, reviews,
  supplier_admin_log, supplier_documents, supplier_media, suppliers,
  categories, user_photos, users
CASCADE;

-- ---------------------------------------------------------------- users
CREATE TABLE users (
  uid           text PRIMARY KEY,                       -- Firebase uid
  name          text NOT NULL DEFAULT 'Khoj user',
  email         text NOT NULL UNIQUE,
  role          text NOT NULL DEFAULT 'buyer' CHECK (role IN ('buyer', 'supplier', 'admin')),
  phone         text NOT NULL DEFAULT '',
  city          text NOT NULL DEFAULT '',
  area          text NOT NULL DEFAULT '',
  buyer_type    text,                                   -- individual | contractor | business
  supplier_id   text,                                   -- FK added below (suppliers is created later)
  lang          text NOT NULL DEFAULT 'en' CHECK (lang IN ('en', 'ne')),
  photo_version int  NOT NULL DEFAULT 0,
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE user_photos (
  uid          text PRIMARY KEY REFERENCES users(uid) ON UPDATE CASCADE ON DELETE CASCADE,
  bytes        bytea NOT NULL CHECK (octet_length(bytes) < 400000),
  content_type text  NOT NULL DEFAULT 'image/jpeg',
  updated_at   timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------- categories
CREATE TABLE categories (
  id          text PRIMARY KEY,
  name_en     text NOT NULL,
  name_ne     text NOT NULL,
  image       text NOT NULL,                            -- asset key, e.g. 'categories/construction'
  sort_order  int  NOT NULL DEFAULT 0,
  featured    boolean NOT NULL DEFAULT false,
  active      boolean NOT NULL DEFAULT true,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------- suppliers
CREATE TABLE suppliers (
  id                   text PRIMARY KEY DEFAULT gen_random_uuid()::text,
  owner_uid            text UNIQUE REFERENCES users(uid) ON UPDATE CASCADE ON DELETE SET NULL,
  name                 text NOT NULL,
  initials             text NOT NULL DEFAULT 'S',
  contact_person       text NOT NULL DEFAULT '',
  business_phone       text NOT NULL DEFAULT '',
  email                text NOT NULL DEFAULT '',
  area                 text NOT NULL DEFAULT '',
  city                 text NOT NULL DEFAULT '',
  address              text NOT NULL DEFAULT '',
  lat                  double precision,
  lng                  double precision,
  type                 text NOT NULL DEFAULT '',        -- Wholesaler | Retailer | Manufacturer
  categories           text[] NOT NULL DEFAULT '{}',
  verification         text NOT NULL DEFAULT 'pending' CHECK (verification IN ('pending', 'verified', 'suspended')),
  reply_time           text NOT NULL DEFAULT '—',
  since                int,
  cover                text,                            -- asset key of a default cover photo
  about                text NOT NULL DEFAULT '',
  pan_vat              text NOT NULL DEFAULT '',
  reg_no               text NOT NULL DEFAULT '',
  logo_version         int  NOT NULL DEFAULT 0,
  cover_version        int  NOT NULL DEFAULT 0,
  reviewed_at          timestamptz,
  verified_at          timestamptz,
  documents_updated_at timestamptz,
  created_at           timestamptz NOT NULL DEFAULT now(),
  updated_at           timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE users
  ADD CONSTRAINT users_supplier_fk FOREIGN KEY (supplier_id)
  REFERENCES suppliers(id) ON UPDATE CASCADE ON DELETE SET NULL;

-- Logo and cover photo (shown to buyers)
CREATE TABLE supplier_media (
  supplier_id  text NOT NULL REFERENCES suppliers(id) ON UPDATE CASCADE ON DELETE CASCADE,
  kind         text NOT NULL CHECK (kind IN ('logo', 'cover')),
  bytes        bytea NOT NULL CHECK (octet_length(bytes) < 700000),
  content_type text  NOT NULL DEFAULT 'image/jpeg',
  updated_at   timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (supplier_id, kind)
);

-- Verification documents — PRIVATE (owner + admins only, enforced by the API server)
CREATE TABLE supplier_documents (
  supplier_id  text NOT NULL REFERENCES suppliers(id) ON UPDATE CASCADE ON DELETE CASCADE,
  doc_id       text NOT NULL CHECK (doc_id IN ('registration', 'panVat', 'other')),
  bytes        bytea NOT NULL CHECK (octet_length(bytes) < 900000),
  content_type text  NOT NULL DEFAULT 'image/jpeg',
  uploaded_at  timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (supplier_id, doc_id)
);

-- Admin review history and internal notes
CREATE TABLE supplier_admin_log (
  id          bigserial PRIMARY KEY,
  supplier_id text NOT NULL REFERENCES suppliers(id) ON UPDATE CASCADE ON DELETE CASCADE,
  at          timestamptz NOT NULL DEFAULT now(),
  by_name     text NOT NULL DEFAULT '',
  action      text NOT NULL,                            -- Verified | Rejected | Suspended | Note …
  note        text NOT NULL DEFAULT ''
);

-- ---------------------------------------------------------------- listings
CREATE TABLE listings (
  id             text PRIMARY KEY DEFAULT gen_random_uuid()::text,
  supplier_id    text NOT NULL REFERENCES suppliers(id) ON UPDATE CASCADE ON DELETE CASCADE,
  category_id    text NOT NULL REFERENCES categories(id) ON UPDATE CASCADE,
  material_key   text NOT NULL,
  name           text NOT NULL,
  grade          text NOT NULL DEFAULT '',
  unit           text NOT NULL DEFAULT 'unit',
  price          numeric(12,2),                         -- NULL = request a quote
  price_max      numeric(12,2),
  stock          text NOT NULL DEFAULT 'in' CHECK (stock IN ('in', 'low', 'out')),
  min_order      text NOT NULL DEFAULT '',
  image          text NOT NULL DEFAULT 'categories/construction',
  description    text NOT NULL DEFAULT '',
  specs          jsonb NOT NULL DEFAULT '{}',
  published      boolean NOT NULL DEFAULT true,
  hidden         boolean NOT NULL DEFAULT false,        -- only admins change this
  hidden_reason  text,
  hidden_by      text CHECK (hidden_by IN ('admin', 'suspension')),
  hidden_by_name text,
  hidden_at      timestamptz,
  photo_count    int NOT NULL DEFAULT 0 CHECK (photo_count BETWEEN 0 AND 3),
  photo_version  int NOT NULL DEFAULT 0,
  created_at     timestamptz NOT NULL DEFAULT now(),
  updated_at     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX listings_live_category ON listings (category_id)  WHERE published AND NOT hidden;
CREATE INDEX listings_live_material ON listings (material_key) WHERE published AND NOT hidden;
CREATE INDEX listings_supplier      ON listings (supplier_id);

CREATE TABLE listing_photos (
  listing_id   text NOT NULL REFERENCES listings(id) ON UPDATE CASCADE ON DELETE CASCADE,
  slot         int  NOT NULL CHECK (slot BETWEEN 0 AND 2),   -- 0 = cover photo
  bytes        bytea NOT NULL CHECK (octet_length(bytes) < 700000),
  content_type text  NOT NULL DEFAULT 'image/jpeg',
  updated_at   timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (listing_id, slot)
);

-- ---------------------------------------------------------------- enquiries
CREATE TABLE enquiries (
  id             text PRIMARY KEY DEFAULT gen_random_uuid()::text,
  buyer_uid      text NOT NULL REFERENCES users(uid) ON UPDATE CASCADE ON DELETE CASCADE,
  buyer_name     text NOT NULL DEFAULT '',
  buyer_phone    text NOT NULL DEFAULT '',
  buyer_email    text NOT NULL DEFAULT '',
  share_phone    boolean NOT NULL DEFAULT false,
  supplier_id    text NOT NULL REFERENCES suppliers(id) ON UPDATE CASCADE ON DELETE CASCADE,
  listing_id     text REFERENCES listings(id) ON UPDATE CASCADE ON DELETE SET NULL,
  -- copies kept so the enquiry still reads correctly if the listing changes or is deleted
  supplier_name  text NOT NULL DEFAULT '',
  listing_name   text NOT NULL DEFAULT '',
  listing_image  text NOT NULL DEFAULT 'categories/construction',
  quantity       numeric(14,2) NOT NULL DEFAULT 0,
  unit           text NOT NULL DEFAULT '',
  message        text NOT NULL DEFAULT '',
  needed_by      text,
  status         text NOT NULL DEFAULT 'sent' CHECK (status IN ('sent', 'opened', 'replied', 'closed')),
  accepted       boolean NOT NULL DEFAULT false,
  last_reply     text,
  quote_price    numeric(12,2),
  quote_days     int,
  transport_cost numeric(12,2),
  created_at     timestamptz NOT NULL DEFAULT now(),
  opened_at      timestamptz,
  replied_at     timestamptz,
  updated_at     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX enquiries_buyer    ON enquiries (buyer_uid, created_at DESC);
CREATE INDEX enquiries_supplier ON enquiries (supplier_id, created_at DESC);

CREATE TABLE enquiry_messages (
  id          bigserial PRIMARY KEY,
  enquiry_id  text NOT NULL REFERENCES enquiries(id) ON UPDATE CASCADE ON DELETE CASCADE,
  sender_uid  text NOT NULL REFERENCES users(uid) ON UPDATE CASCADE ON DELETE CASCADE,
  sender_role text NOT NULL CHECK (sender_role IN ('buyer', 'supplier')),
  sender_name text NOT NULL DEFAULT '',
  text        text NOT NULL CHECK (length(text) BETWEEN 1 AND 2000),
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX enquiry_messages_thread ON enquiry_messages (enquiry_id, created_at);

-- ---------------------------------------------------------------- reviews
-- One review per buyer per supplier. Rating and count are worked out from this
-- table (see the supplier_ratings view), so they can never get out of step.
CREATE TABLE reviews (
  supplier_id  text NOT NULL REFERENCES suppliers(id) ON UPDATE CASCADE ON DELETE CASCADE,
  buyer_uid    text NOT NULL REFERENCES users(uid) ON UPDATE CASCADE ON DELETE CASCADE,
  enquiry_id   text REFERENCES enquiries(id) ON UPDATE CASCADE ON DELETE SET NULL,
  rating       int  NOT NULL CHECK (rating BETWEEN 1 AND 5),
  text         text NOT NULL DEFAULT '' CHECK (length(text) <= 500),
  buyer_name   text NOT NULL DEFAULT '',
  listing_name text NOT NULL DEFAULT '',
  created_at   timestamptz NOT NULL DEFAULT now(),
  updated_at   timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (supplier_id, buyer_uid)
);

CREATE VIEW supplier_ratings AS
  SELECT s.id AS supplier_id,
         count(r.rating)::int AS review_count,
         COALESCE(round(avg(r.rating), 1), 0)::float AS rating
  FROM suppliers s LEFT JOIN reviews r ON r.supplier_id = s.id
  GROUP BY s.id;

CREATE VIEW category_counts AS
  SELECT c.id AS category_id,
         count(l.id) FILTER (WHERE l.published AND NOT l.hidden)::int AS listing_count
  FROM categories c LEFT JOIN listings l ON l.category_id = c.id
  GROUP BY c.id;

-- ---------------------------------------------------------------- buyer extras
CREATE TABLE addresses (
  id         text PRIMARY KEY DEFAULT gen_random_uuid()::text,
  uid        text NOT NULL REFERENCES users(uid) ON UPDATE CASCADE ON DELETE CASCADE,
  label      text NOT NULL DEFAULT 'Home',              -- Home | Site | Office | Other
  name       text NOT NULL DEFAULT '',
  phone      text NOT NULL DEFAULT '',
  area       text NOT NULL CHECK (length(area) BETWEEN 1 AND 120),
  city       text NOT NULL DEFAULT '',
  landmark   text NOT NULL DEFAULT '' CHECK (length(landmark) <= 200),
  is_default boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now()
);
-- At most one default address per user
CREATE UNIQUE INDEX addresses_one_default ON addresses (uid) WHERE is_default;

CREATE TABLE saved_items (
  uid      text NOT NULL REFERENCES users(uid) ON UPDATE CASCADE ON DELETE CASCADE,
  type     text NOT NULL,                               -- 'listing' | 'supplier' …
  ref_id   text NOT NULL,
  saved_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (uid, type, ref_id)
);

CREATE TABLE notifications (
  id         bigserial PRIMARY KEY,
  uid        text NOT NULL REFERENCES users(uid) ON UPDATE CASCADE ON DELETE CASCADE,
  type       text NOT NULL DEFAULT '',
  title      text NOT NULL CHECK (length(title) <= 120),
  body       text NOT NULL DEFAULT '' CHECK (length(body) <= 400),
  link       text NOT NULL DEFAULT '' CHECK (length(link) <= 200),
  read       boolean NOT NULL DEFAULT false,
  from_uid   text REFERENCES users(uid) ON UPDATE CASCADE ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX notifications_inbox ON notifications (uid, created_at DESC);

-- ---------------------------------------------------------------- support + settings
CREATE TABLE support_messages (
  id         bigserial PRIMARY KEY,
  uid        text REFERENCES users(uid) ON UPDATE CASCADE ON DELETE SET NULL,
  name       text NOT NULL DEFAULT '',
  email      text NOT NULL DEFAULT '',
  phone      text NOT NULL DEFAULT '',
  role       text NOT NULL DEFAULT '',
  topic      text NOT NULL DEFAULT '',
  message    text NOT NULL CHECK (length(message) BETWEEN 5 AND 2000),
  status     text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'resolved')),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Exactly one row (id = 1)
CREATE TABLE app_settings (
  id                    int PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  marketplace_name      text NOT NULL DEFAULT 'Khoj',
  support_email         text NOT NULL DEFAULT 'support@khoj.com.np',
  support_phone         text NOT NULL DEFAULT '',
  announcement          text NOT NULL DEFAULT '',
  allow_supplier_signup boolean NOT NULL DEFAULT true,
  require_documents     boolean NOT NULL DEFAULT true,
  updated_at            timestamptz NOT NULL DEFAULT now()
);

-- =====================================================================
-- TEST DATA (same as tool/seed/seed.js). Password for all: Khoj@2026
-- (passwords live in Firebase Auth, not here)
-- =====================================================================

INSERT INTO app_settings (id) VALUES (1);

INSERT INTO categories (id, name_en, name_ne, image, sort_order, featured) VALUES
  ('construction', 'Construction', 'निर्माण',       'categories/construction', 1, true),
  ('electronics',  'Electronics',  'इलेक्ट्रोनिक्स', 'categories/electronics',  2, true),
  ('plastics',     'Plastics',     'प्लास्टिक',      'categories/plastics',     3, false),
  ('textiles',     'Textiles',     'कपडा',          'categories/textiles',     4, false),
  ('machinery',    'Machinery',    'मेसिनरी',        'categories/machinery',    5, false),
  ('chemicals',    'Chemicals',    'रसायन',          'categories/chemicals',    6, false),
  ('agriculture',  'Agriculture',  'कृषि',           'categories/agriculture',  7, false),
  ('packaging',    'Packaging',    'प्याकेजिङ',       'categories/packaging',    8, false);

-- Users first (without supplier_id), then suppliers, then link them.
INSERT INTO users (uid, name, email, role, phone, city, area, created_at) VALUES
  ('pending:sunita@example.com',            'Sunita Maharjan',   'sunita@example.com',            'buyer',    '9841234567', 'Lalitpur',  'Kupondole', now() - interval '30 days'),
  ('pending:bikash@example.com',            'Bikash Thapa',      'bikash@example.com',            'buyer',    '9803456789', 'Kathmandu', 'Baneshwor', now() - interval '30 days'),
  ('pending:orders@himalayansteels.com.np', 'Ram Bahadur Karki', 'orders@himalayansteels.com.np', 'supplier', '9851023344', 'Kathmandu', '',          now() - interval '30 days'),
  ('pending:ramesh@everesthw.com.np',       'Ramesh Shrestha',   'ramesh@everesthw.com.np',       'supplier', '9851012345', 'Kathmandu', '',          now() - interval '30 days'),
  ('pending:admin@khoj.com.np',             'Sanjay K.',         'admin@khoj.com.np',             'admin',    '9800000000', 'Kathmandu', '',          now() - interval '30 days');

INSERT INTO suppliers (id, owner_uid, name, initials, contact_person, business_phone, email, area, city, lat, lng, type, categories, verification, reply_time, since, cover, about, created_at) VALUES
  ('himalayan-steels', 'pending:orders@himalayansteels.com.np', 'Himalayan Steels', 'HS', 'Ram Bahadur Karki', '01-4350112', 'orders@himalayansteels.com.np', 'Balaju Industrial Area', 'Kathmandu', 27.7300, 85.3000, 'Wholesaler', '{construction}', 'verified', '~2 hrs', 2020, 'suppliers/steel-warehouse', 'Steel rods, binding wire and structural steel for builders across the Kathmandu valley.', now() - interval '60 days'),
  ('everest-hardware', 'pending:ramesh@everesthw.com.np', 'Everest Hardware', 'EH', 'Ramesh Shrestha', '9851012345', 'ramesh@everesthw.com.np', 'Kalimati', 'Kathmandu', 27.6990, 85.2960, 'Wholesaler', '{construction,plastics,electronics}', 'pending', '~3 hrs', 2026, 'suppliers/hardware-shop', 'Hardware, plumbing and electrical supplies. Same-day pickup in Kalimati.', now() - interval '60 days'),
  ('nepal-build-mart', NULL, 'Nepal Build Mart', 'NB', 'Sita Gurung', '01-6619045', 'sales@nepalbuildmart.com.np', 'Suryabinayak', 'Bhaktapur', 27.6600, 85.4300, 'Wholesaler', '{construction}', 'verified', '~1 hr', 2019, NULL, 'Cement, bricks, sand and steel delivered to sites in Bhaktapur and Lalitpur.', now() - interval '60 days'),
  ('lalitpur-steel', NULL, 'Lalitpur Steel Suppliers', 'LS', 'Bikram Maharjan', '01-5551234', 'info@lalitpursteel.com.np', 'Satdobato', 'Lalitpur', 27.6500, 85.3270, 'Retailer', '{construction}', 'verified', '~3 hrs', 2021, NULL, 'Steel rods and wire for Lalitpur sites.', now() - interval '60 days'),
  ('balaju-iron', NULL, 'Balaju Iron Store', 'BI', 'Hari Thapa', '01-4351789', 'balajuiron@gmail.com', 'Balaju', 'Kathmandu', 27.7310, 85.3040, 'Retailer', '{construction}', 'verified', '~5 hrs', 2018, NULL, 'Iron and steel retail since 2018.', now() - interval '60 days'),
  ('bagmati-traders', NULL, 'Bagmati Traders', 'BT', 'Anil Shah', '9801234567', 'bagmatitraders@gmail.com', 'Kalanki', 'Kathmandu', 27.6930, 85.2810, 'Wholesaler', '{construction}', 'pending', '~1 day', 2026, NULL, 'Construction materials wholesale.', now() - interval '60 days'),
  ('panchakanya-depot', NULL, 'Panchakanya Depot', 'PD', 'Mohan Karki', '01-4270045', 'depot@panchakanya.example', 'Kalimati', 'Kathmandu', 27.6980, 85.2990, 'Manufacturer', '{construction,plastics}', 'verified', '~1 hr', 2017, NULL, 'Steel and PVC products direct from the depot.', now() - interval '60 days'),
  ('kathmandu-electricals', NULL, 'Kathmandu Electricals', 'KE', 'Suman Joshi', '01-4223344', 'sales@ktmelectricals.com.np', 'New Road', 'Kathmandu', 27.7040, 85.3100, 'Wholesaler', '{electronics}', 'verified', '~2 hrs', 2016, NULL, 'Wires, cables, boards and switchgear.', now() - interval '60 days'),
  ('birgunj-plastics', NULL, 'Birgunj Plastics', 'BP', 'Rakesh Gupta', '051-522334', 'info@birgunjplastics.com.np', 'Industrial Corridor', 'Birgunj', 27.0104, 84.8777, 'Manufacturer', '{plastics,packaging}', 'verified', '~4 hrs', 2015, NULL, 'PVC pipes, granules and packaging film.', now() - interval '60 days'),
  ('patan-yarn-house', NULL, 'Patan Yarn House', 'PY', 'Laxmi Shakya', '01-5524411', 'patanyarn@gmail.com', 'Mangal Bazaar', 'Lalitpur', 27.6730, 85.3250, 'Wholesaler', '{textiles}', 'verified', '~2 hrs', 2014, NULL, 'Cotton and blended yarn for weavers.', now() - interval '60 days'),
  ('chitwan-agro', NULL, 'Chitwan Agro Supplies', 'CA', 'Dipak Adhikari', '056-525566', 'chitwanagro@gmail.com', 'Bharatpur', 'Chitwan', 27.6766, 84.4300, 'Retailer', '{agriculture,chemicals}', 'verified', '~6 hrs', 2019, NULL, 'Fertiliser, seed and farm chemicals.', now() - interval '60 days'),
  ('bhaktapur-machinery', NULL, 'Bhaktapur Machinery', 'BM', 'Prakash Prajapati', '01-6612233', 'bktmachinery@gmail.com', 'Sallaghari', 'Bhaktapur', 27.6720, 85.4100, 'Retailer', '{machinery}', 'verified', '~1 day', 2020, NULL, 'Mixers, cutters and site machinery.', now() - interval '60 days');

UPDATE suppliers SET verified_at = created_at WHERE verification = 'verified';

UPDATE users SET supplier_id = 'himalayan-steels' WHERE email = 'orders@himalayansteels.com.np';
UPDATE users SET supplier_id = 'everest-hardware' WHERE email = 'ramesh@everesthw.com.np';

INSERT INTO listings (id, supplier_id, category_id, material_key, name, grade, unit, price, price_max, stock, min_order, image, description, specs, updated_at) VALUES
  ('hs-tmt12',   'himalayan-steels',      'construction', 'tmt-12mm',         'TMT Steel Rod 12mm',        'Fe 500D',    'kg',    98,   105,  'in',  '300 kg',   'materials/rebar',        'Thermo-mechanically treated rebar for columns, beams and slabs. Mill test certificate available.', '{"Diameter":"12 mm","Length":"12 m","Grade":"Fe 500D","Standard":"NS 191"}', now() - interval '2 hours'),
  ('hs-tmt16',   'himalayan-steels',      'construction', 'tmt-16mm',         'TMT Steel Rod 16mm',        'Fe 500D',    'kg',    97,   104,  'in',  '300 kg',   'materials/rebar',        'Heavy rebar for foundations and columns.', '{"Diameter":"16 mm","Length":"12 m","Grade":"Fe 500D"}', now() - interval '2 hours'),
  ('hs-wire',    'himalayan-steels',      'construction', 'binding-wire-18g', 'Binding Wire 18 gauge',     'Annealed',   'kg',    140,  140,  'low', '25 kg',    'materials/binding-wire', 'Soft annealed binding wire for tying rebar.', '{"Gauge":"18 SWG","Finish":"Black annealed","Coil":"25 kg"}', now() - interval '3 days 2 hours'),
  ('ls-tmt12',   'lalitpur-steel',        'construction', 'tmt-12mm',         'TMT Steel Rod 12mm',        'Fe 500',     'kg',    NULL, NULL, 'in',  '500 kg',   'materials/rebar',        'Price depends on quantity — request a quote.', '{"Diameter":"12 mm","Grade":"Fe 500"}', now() - interval '1 day 2 hours'),
  ('bi-tmt12',   'balaju-iron',           'construction', 'tmt-12mm',         'TMT Steel Rod 12mm',        'Fe 500',     'kg',    96,   96,   'in',  '500 kg',   'materials/rebar',        'Good value TMT rods, pickup from Balaju.', '{"Diameter":"12 mm","Grade":"Fe 500"}', now() - interval '2 hours'),
  ('bt-tmt12',   'bagmati-traders',       'construction', 'tmt-12mm',         'TMT Steel Rod 12mm',        'Fe 500D',    'kg',    99,   99,   'out', '1 ton',    'materials/rebar',        'Restock expected next week.', '{"Diameter":"12 mm","Grade":"Fe 500D"}', now() - interval '3 days 2 hours'),
  ('nb-tmt12',   'nepal-build-mart',      'construction', 'tmt-12mm',         'TMT Steel Rod 12mm',        'Fe 500D',    'kg',    101,  104,  'low', '200 kg',   'materials/rebar',        'Delivered to site in Bhaktapur and Lalitpur.', '{"Diameter":"12 mm","Grade":"Fe 500D"}', now() - interval '2 hours'),
  ('pd-tmt12',   'panchakanya-depot',     'construction', 'tmt-12mm',         'TMT Steel Rod 12mm',        'Fe 500D',    'kg',    97,   100,  'in',  '1 ton',    'materials/rebar',        'Direct from depot, bulk orders welcome.', '{"Diameter":"12 mm","Grade":"Fe 500D"}', now() - interval '2 hours'),
  ('pd-tmt16',   'panchakanya-depot',     'construction', 'tmt-16mm',         'TMT Steel Rod 16mm',        'Fe 500D',    'kg',    96,   99,   'in',  '1 ton',    'materials/rebar',        'Direct from depot.', '{"Diameter":"16 mm","Grade":"Fe 500D"}', now() - interval '1 day 2 hours'),
  ('eh-wire',    'everest-hardware',      'construction', 'binding-wire-18g', 'Binding Wire 18 gauge',     'Annealed',   'kg',    145,  145,  'in',  '10 kg',    'materials/binding-wire', 'Small quantities available.', '{"Gauge":"18 SWG"}', now() - interval '2 days 2 hours'),
  ('nb-cement',  'nepal-build-mart',      'construction', 'cement-opc-50',    'OPC Cement 50 kg',          'OPC 43',     'bag',   840,  860,  'in',  '20 bags',  'materials/cement',       'Ordinary Portland Cement, fresh stock.', '{"Type":"OPC 43","Bag":"50 kg"}', now() - interval '2 hours'),
  ('pd-cement',  'panchakanya-depot',     'construction', 'cement-opc-50',    'OPC Cement 50 kg',          'OPC 53',     'bag',   850,  850,  'in',  '50 bags',  'materials/cement',       'High strength OPC 53.', '{"Type":"OPC 53","Bag":"50 kg"}', now() - interval '1 day 2 hours'),
  ('nb-bricks',  'nepal-build-mart',      'construction', 'red-bricks',       'Red Bricks (machine made)', 'Class A',    'piece', 18,   20,   'in',  '2000 pcs', 'materials/bricks',       'Machine-made red bricks.', '{"Size":"230 × 110 × 55 mm","Class":"A"}', now() - interval '1 day 2 hours'),
  ('eh-pvc4',    'everest-hardware',      'plastics',     'pvc-pipe-4in',     'PVC Pipe 4 inch',           'SDR 21',     'piece', 520,  520,  'in',  '10 pcs',   'materials/pvc-pipe',     '3 m length pressure pipe.', '{"Size":"4 inch","Length":"3 m"}', now() - interval '1 day 2 hours'),
  ('bp-pvc4',    'birgunj-plastics',      'plastics',     'pvc-pipe-4in',     'PVC Pipe 4 inch',           'SDR 21',     'piece', 480,  495,  'in',  '50 pcs',   'materials/pvc-pipe',     'Factory price, transport from Birgunj extra.', '{"Size":"4 inch","Length":"3 m"}', now() - interval '2 days 2 hours'),
  ('ke-cu25',    'kathmandu-electricals', 'electronics',  'copper-wire-2.5',  'Copper Wire 2.5 mm²',       'FR PVC',     'coil',  3250, 3400, 'in',  '1 coil',   'materials/copper-wire',  '90 m coil, flame retardant.', '{"Size":"2.5 mm²","Length":"90 m"}', now() - interval '2 hours'),
  ('eh-cu25',    'everest-hardware',      'electronics',  'copper-wire-2.5',  'Copper Wire 2.5 mm²',       'FR PVC',     'coil',  3400, 3400, 'low', '1 coil',   'materials/copper-wire',  'Limited stock.', '{"Size":"2.5 mm²","Length":"90 m"}', now() - interval '4 days 2 hours'),
  ('ke-board',   'kathmandu-electricals', 'electronics',  'control-board',    'Motor Control Board',       'Industrial', 'piece', NULL, NULL, 'in',  '1 pc',     'materials/control-board', 'Made to order — request a quote with your motor rating.', '{"Use":"Motor starter","Voltage":"415 V"}', now() - interval '2 days 2 hours'),
  ('py-yarn',    'patan-yarn-house',      'textiles',     'cotton-yarn-30s',  'Cotton Yarn 30s',           'Combed',     'kg',    640,  680,  'in',  '20 kg',    'materials/cotton-yarn',  'Combed cotton yarn for weaving and knitting.', '{"Count":"30s","Type":"Combed"}', now() - interval '1 day 2 hours'),
  ('bm-mixer',   'bhaktapur-machinery',   'machinery',    'concrete-mixer',   'Concrete Mixer (half bag)', 'Diesel',     'piece', NULL, NULL, 'in',  '1 pc',     'categories/machinery',   'Half-bag diesel concrete mixer, sale or rent.', '{"Capacity":"Half bag","Engine":"Diesel"}', now() - interval '5 days 2 hours'),
  ('ca-urea',    'chitwan-agro',          'agriculture',  'urea-50',          'Urea Fertiliser 50 kg',     'N 46%',      'bag',   1000, 1050, 'low', '10 bags',  'categories/agriculture', 'Nitrogen fertiliser.', '{"Nitrogen":"46%","Bag":"50 kg"}', now() - interval '2 days 2 hours'),
  ('ca-caustic', 'chitwan-agro',          'chemicals',    'caustic-soda',     'Caustic Soda Flakes',       '98%',        'kg',    140,  150,  'in',  '25 kg',    'categories/chemicals',   'Industrial grade caustic soda.', '{"Purity":"98%"}', now() - interval '3 days 2 hours'),
  ('bp-boxes',   'birgunj-plastics',      'packaging',    'corrugated-box',   'Corrugated Box 5-ply',      'Medium',     'piece', 35,   40,   'in',  '500 pcs',  'categories/packaging',   'Custom printing available.', '{"Ply":"5","Size":"18 × 12 × 12 in"}', now() - interval '1 day 2 hours');

INSERT INTO enquiries (id, buyer_uid, buyer_name, buyer_phone, buyer_email, share_phone, supplier_id, supplier_name, listing_id, listing_name, listing_image, quantity, unit, message, status, last_reply, quote_price, created_at, opened_at, replied_at, updated_at) VALUES
  ('enq-sunita-tmt', 'pending:sunita@example.com', 'Sunita Maharjan', '9841234567', 'sunita@example.com', true,
   'himalayan-steels', 'Himalayan Steels', 'hs-tmt12', 'TMT Steel Rod 12mm', 'materials/rebar', 2000, 'kg',
   'Need 2,000 kg for a house in Kupondole. Can you deliver this week?', 'replied',
   'Yes, we can deliver on Thursday. Price NPR 100/kg including delivery inside the ring road.', 100,
   now() - interval '1 day 3 hours', now() - interval '1 day 2 hours', now() - interval '20 hours', now() - interval '20 hours'),
  ('enq-sunita-cement', 'pending:sunita@example.com', 'Sunita Maharjan', '', 'sunita@example.com', false,
   'nepal-build-mart', 'Nepal Build Mart', 'nb-cement', 'OPC Cement 50 kg', 'materials/cement', 50, 'bag',
   'Price for 50 bags delivered to Kupondole?', 'opened', NULL, NULL,
   now() - interval '6 hours', now() - interval '4 hours', NULL, now() - interval '4 hours'),
  ('enq-bikash-tmt', 'pending:bikash@example.com', 'Bikash Thapa', '9803456789', 'bikash@example.com', true,
   'himalayan-steels', 'Himalayan Steels', 'hs-tmt16', 'TMT Steel Rod 16mm', 'materials/rebar', 1200, 'kg',
   'Is 16mm available for pickup tomorrow?', 'sent', NULL, NULL,
   now() - interval '2 hours', NULL, NULL, now() - interval '2 hours');

-- ---------------------------------------------------------------- descriptions
-- Shown in pgAdmin (Properties → Comment) and by \d+ in psql.
COMMENT ON TABLE users              IS 'Every account (buyer, supplier, admin). uid is the Firebase Authentication uid; role decides what the API allows.';
COMMENT ON TABLE user_photos        IS 'Profile photo for a user, stored as bytes (max 400 KB). Deleted with the user.';
COMMENT ON TABLE categories         IS 'The 8 industries shown on the Home screen, with English and Nepali names.';
COMMENT ON TABLE suppliers          IS 'Supplier businesses. verification is pending, verified or suspended; only admins change it.';
COMMENT ON TABLE supplier_media     IS 'Logo and cover photo of a supplier.';
COMMENT ON TABLE supplier_documents IS 'Registration documents (PAN/VAT) a supplier uploads for verification. Visible only to the owner and admins.';
COMMENT ON TABLE supplier_admin_log IS 'History of admin actions on a supplier (verify, suspend, notes).';
COMMENT ON TABLE listings           IS 'Materials a supplier sells. Listings with the same material_key are compared side by side.';
COMMENT ON TABLE listing_photos     IS 'Up to several photos per listing, stored as bytes.';
COMMENT ON TABLE enquiries          IS 'Buyer request for a listing. Status moves sent -> opened -> replied -> closed.';
COMMENT ON TABLE enquiry_messages   IS 'Chat messages between buyer and supplier inside one enquiry.';
COMMENT ON TABLE reviews            IS 'One review per buyer per supplier (composite primary key), rating 1-5.';
COMMENT ON VIEW  supplier_ratings   IS 'Average rating and review count per supplier, calculated live from reviews.';
COMMENT ON VIEW  category_counts    IS 'Number of live listings per category, used on the Home and Categories screens.';
COMMENT ON TABLE addresses          IS 'Delivery addresses of a buyer. A partial unique index allows only one default address per user.';
COMMENT ON TABLE saved_items        IS 'Listings and suppliers a buyer has saved (the heart button).';
COMMENT ON TABLE notifications      IS 'In-app notifications, created only by the server when events happen.';
COMMENT ON TABLE support_messages   IS 'Help messages sent from the app to the admin support inbox.';
COMMENT ON TABLE app_settings       IS 'Single row of app-wide settings that admins can change.';

COMMIT;

-- Quick check — you should see the counts below:
-- users 5 · categories 8 · suppliers 12 · listings 23 · enquiries 3
SELECT 'users' AS "table", count(*) FROM users
UNION ALL SELECT 'categories', count(*) FROM categories
UNION ALL SELECT 'suppliers',  count(*) FROM suppliers
UNION ALL SELECT 'listings',   count(*) FROM listings
UNION ALL SELECT 'enquiries',  count(*) FROM enquiries;
