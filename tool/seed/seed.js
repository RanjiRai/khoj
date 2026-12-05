// Khoj — sample data seeder
// Run once from this folder:   npm install   then   node seed.js
// Needs serviceAccountKey.json in this folder (Firebase console → Project settings →
// Service accounts → Generate new private key). Never share or commit that file.
//
// Safe to run more than once: it updates the same documents instead of duplicating them.

const path = require('path');
const fs = require('fs');
// Modular firebase-admin API (works with current firebase-admin versions)
const { initializeApp, cert } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');

const keyPath = path.join(__dirname, 'serviceAccountKey.json');
if (!fs.existsSync(keyPath)) {
  console.error('\n✗ serviceAccountKey.json not found in tool/seed/.');
  console.error('  Download it from Firebase console → Project settings → Service accounts → Generate new private key,');
  console.error('  rename it to serviceAccountKey.json and put it in the tool/seed folder.\n');
  process.exit(1);
}
initializeApp({ credential: cert(require(keyPath)) });
const db = getFirestore();
const auth = getAuth();
const ts = (daysAgo, hours = 0) =>
  Timestamp.fromDate(new Date(Date.now() - (daysAgo * 24 + hours) * 3600 * 1000));

const PASSWORD = 'Khoj@2026';

// ---------------------------------------------------------------- categories
const categories = [
  { id: 'construction', nameEn: 'Construction', nameNe: 'निर्माण', image: 'categories/construction', order: 1 },
  { id: 'electronics', nameEn: 'Electronics', nameNe: 'इलेक्ट्रोनिक्स', image: 'categories/electronics', order: 2 },
  { id: 'plastics', nameEn: 'Plastics', nameNe: 'प्लास्टिक', image: 'categories/plastics', order: 3 },
  { id: 'textiles', nameEn: 'Textiles', nameNe: 'कपडा', image: 'categories/textiles', order: 4 },
  { id: 'machinery', nameEn: 'Machinery', nameNe: 'मेसिनरी', image: 'categories/machinery', order: 5 },
  { id: 'chemicals', nameEn: 'Chemicals', nameNe: 'रसायन', image: 'categories/chemicals', order: 6 },
  { id: 'agriculture', nameEn: 'Agriculture', nameNe: 'कृषि', image: 'categories/agriculture', order: 7 },
  { id: 'packaging', nameEn: 'Packaging', nameNe: 'प्याकेजिङ', image: 'categories/packaging', order: 8 },
];

// ---------------------------------------------------------------- suppliers
// owner: key of an auth account below (or null for sample suppliers without a login)
const suppliers = [
  { id: 'himalayan-steels', name: 'Himalayan Steels', initials: 'HS', owner: 'hs', contactPerson: 'Ram Bahadur Karki',
    businessPhone: '01-4350112', email: 'orders@himalayansteels.com.np', area: 'Balaju Industrial Area', city: 'Kathmandu',
    geo: { lat: 27.7300, lng: 85.3000 }, type: 'Wholesaler', categories: ['construction'], verification: 'verified',
    rating: 4.6, reviews: 38, replyTime: '~2 hrs', since: 2020, cover: 'suppliers/steel-warehouse',
    about: 'Steel rods, binding wire and structural steel for builders across the Kathmandu valley.' },
  { id: 'everest-hardware', name: 'Everest Hardware', initials: 'EH', owner: 'eh', contactPerson: 'Ramesh Shrestha',
    businessPhone: '9851012345', email: 'ramesh@everesthw.com.np', area: 'Kalimati', city: 'Kathmandu',
    geo: { lat: 27.6990, lng: 85.2960 }, type: 'Wholesaler', categories: ['construction', 'plastics', 'electronics'],
    verification: 'pending', rating: 4.7, reviews: 12, replyTime: '~3 hrs', since: 2026, cover: 'suppliers/hardware-shop',
    about: 'Hardware, plumbing and electrical supplies. Same-day pickup in Kalimati.' },
  { id: 'nepal-build-mart', name: 'Nepal Build Mart', initials: 'NB', owner: null, contactPerson: 'Sita Gurung',
    businessPhone: '01-6619045', email: 'sales@nepalbuildmart.com.np', area: 'Suryabinayak', city: 'Bhaktapur',
    geo: { lat: 27.6600, lng: 85.4300 }, type: 'Wholesaler', categories: ['construction'], verification: 'verified',
    rating: 4.5, reviews: 44, replyTime: '~1 hr', since: 2019, cover: null,
    about: 'Cement, bricks, sand and steel delivered to sites in Bhaktapur and Lalitpur.' },
  { id: 'lalitpur-steel', name: 'Lalitpur Steel Suppliers', initials: 'LS', owner: null, contactPerson: 'Bikram Maharjan',
    businessPhone: '01-5551234', email: 'info@lalitpursteel.com.np', area: 'Satdobato', city: 'Lalitpur',
    geo: { lat: 27.6500, lng: 85.3270 }, type: 'Retailer', categories: ['construction'], verification: 'verified',
    rating: 4.4, reviews: 17, replyTime: '~3 hrs', since: 2021, cover: null, about: 'Steel rods and wire for Lalitpur sites.' },
  { id: 'balaju-iron', name: 'Balaju Iron Store', initials: 'BI', owner: null, contactPerson: 'Hari Thapa',
    businessPhone: '01-4351789', email: 'balajuiron@gmail.com', area: 'Balaju', city: 'Kathmandu',
    geo: { lat: 27.7310, lng: 85.3040 }, type: 'Retailer', categories: ['construction'], verification: 'verified',
    rating: 4.3, reviews: 21, replyTime: '~5 hrs', since: 2018, cover: null, about: 'Iron and steel retail since 2018.' },
  { id: 'bagmati-traders', name: 'Bagmati Traders', initials: 'BT', owner: null, contactPerson: 'Anil Shah',
    businessPhone: '9801234567', email: 'bagmatitraders@gmail.com', area: 'Kalanki', city: 'Kathmandu',
    geo: { lat: 27.6930, lng: 85.2810 }, type: 'Wholesaler', categories: ['construction'], verification: 'pending',
    rating: 4.1, reviews: 9, replyTime: '~1 day', since: 2026, cover: null, about: 'Construction materials wholesale.' },
  { id: 'panchakanya-depot', name: 'Panchakanya Depot', initials: 'PD', owner: null, contactPerson: 'Mohan Karki',
    businessPhone: '01-4270045', email: 'depot@panchakanya.example', area: 'Kalimati', city: 'Kathmandu',
    geo: { lat: 27.6980, lng: 85.2990 }, type: 'Manufacturer', categories: ['construction', 'plastics'], verification: 'verified',
    rating: 4.8, reviews: 63, replyTime: '~1 hr', since: 2017, cover: null, about: 'Steel and PVC products direct from the depot.' },
  { id: 'kathmandu-electricals', name: 'Kathmandu Electricals', initials: 'KE', owner: null, contactPerson: 'Suman Joshi',
    businessPhone: '01-4223344', email: 'sales@ktmelectricals.com.np', area: 'New Road', city: 'Kathmandu',
    geo: { lat: 27.7040, lng: 85.3100 }, type: 'Wholesaler', categories: ['electronics'], verification: 'verified',
    rating: 4.5, reviews: 27, replyTime: '~2 hrs', since: 2016, cover: null, about: 'Wires, cables, boards and switchgear.' },
  { id: 'birgunj-plastics', name: 'Birgunj Plastics', initials: 'BP', owner: null, contactPerson: 'Rakesh Gupta',
    businessPhone: '051-522334', email: 'info@birgunjplastics.com.np', area: 'Industrial Corridor', city: 'Birgunj',
    geo: { lat: 27.0104, lng: 84.8777 }, type: 'Manufacturer', categories: ['plastics', 'packaging'], verification: 'verified',
    rating: 4.4, reviews: 19, replyTime: '~4 hrs', since: 2015, cover: null, about: 'PVC pipes, granules and packaging film.' },
  { id: 'patan-yarn-house', name: 'Patan Yarn House', initials: 'PY', owner: null, contactPerson: 'Laxmi Shakya',
    businessPhone: '01-5524411', email: 'patanyarn@gmail.com', area: 'Mangal Bazaar', city: 'Lalitpur',
    geo: { lat: 27.6730, lng: 85.3250 }, type: 'Wholesaler', categories: ['textiles'], verification: 'verified',
    rating: 4.6, reviews: 15, replyTime: '~2 hrs', since: 2014, cover: null, about: 'Cotton and blended yarn for weavers.' },
  { id: 'chitwan-agro', name: 'Chitwan Agro Supplies', initials: 'CA', owner: null, contactPerson: 'Dipak Adhikari',
    businessPhone: '056-525566', email: 'chitwanagro@gmail.com', area: 'Bharatpur', city: 'Chitwan',
    geo: { lat: 27.6766, lng: 84.4300 }, type: 'Retailer', categories: ['agriculture', 'chemicals'], verification: 'verified',
    rating: 4.3, reviews: 11, replyTime: '~6 hrs', since: 2019, cover: null, about: 'Fertiliser, seed and farm chemicals.' },
  { id: 'bhaktapur-machinery', name: 'Bhaktapur Machinery', initials: 'BM', owner: null, contactPerson: 'Prakash Prajapati',
    businessPhone: '01-6612233', email: 'bktmachinery@gmail.com', area: 'Sallaghari', city: 'Bhaktapur',
    geo: { lat: 27.6720, lng: 85.4100 }, type: 'Retailer', categories: ['machinery'], verification: 'verified',
    rating: 4.2, reviews: 8, replyTime: '~1 day', since: 2020, cover: null, about: 'Mixers, cutters and site machinery.' },
];
const supById = Object.fromEntries(suppliers.map((s) => [s.id, s]));

// ---------------------------------------------------------------- listings
// [id, supplierId, categoryId, materialKey, name, grade, unit, price, priceMax, stock, minOrder, image, daysAgo, description, specs]
const L = [
  ['hs-tmt12', 'himalayan-steels', 'construction', 'tmt-12mm', 'TMT Steel Rod 12mm', 'Fe 500D', 'kg', 98, 105, 'in', '300 kg', 'materials/rebar', 0,
    'Thermo-mechanically treated rebar for columns, beams and slabs. Mill test certificate available.', { Diameter: '12 mm', Length: '12 m', Grade: 'Fe 500D', Standard: 'NS 191' }],
  ['hs-tmt16', 'himalayan-steels', 'construction', 'tmt-16mm', 'TMT Steel Rod 16mm', 'Fe 500D', 'kg', 97, 104, 'in', '300 kg', 'materials/rebar', 0,
    'Heavy rebar for foundations and columns.', { Diameter: '16 mm', Length: '12 m', Grade: 'Fe 500D' }],
  ['hs-wire', 'himalayan-steels', 'construction', 'binding-wire-18g', 'Binding Wire 18 gauge', 'Annealed', 'kg', 140, 140, 'low', '25 kg', 'materials/binding-wire', 3,
    'Soft annealed binding wire for tying rebar.', { Gauge: '18 SWG', Finish: 'Black annealed', Coil: '25 kg' }],
  ['ls-tmt12', 'lalitpur-steel', 'construction', 'tmt-12mm', 'TMT Steel Rod 12mm', 'Fe 500', 'kg', null, null, 'in', '500 kg', 'materials/rebar', 1,
    'Price depends on quantity — request a quote.', { Diameter: '12 mm', Grade: 'Fe 500' }],
  ['bi-tmt12', 'balaju-iron', 'construction', 'tmt-12mm', 'TMT Steel Rod 12mm', 'Fe 500', 'kg', 96, 96, 'in', '500 kg', 'materials/rebar', 0,
    'Good value TMT rods, pickup from Balaju.', { Diameter: '12 mm', Grade: 'Fe 500' }],
  ['bt-tmt12', 'bagmati-traders', 'construction', 'tmt-12mm', 'TMT Steel Rod 12mm', 'Fe 500D', 'kg', 99, 99, 'out', '1 ton', 'materials/rebar', 3,
    'Restock expected next week.', { Diameter: '12 mm', Grade: 'Fe 500D' }],
  ['nb-tmt12', 'nepal-build-mart', 'construction', 'tmt-12mm', 'TMT Steel Rod 12mm', 'Fe 500D', 'kg', 101, 104, 'low', '200 kg', 'materials/rebar', 0,
    'Delivered to site in Bhaktapur and Lalitpur.', { Diameter: '12 mm', Grade: 'Fe 500D' }],
  ['pd-tmt12', 'panchakanya-depot', 'construction', 'tmt-12mm', 'TMT Steel Rod 12mm', 'Fe 500D', 'kg', 97, 100, 'in', '1 ton', 'materials/rebar', 0,
    'Direct from depot, bulk orders welcome.', { Diameter: '12 mm', Grade: 'Fe 500D' }],
  ['pd-tmt16', 'panchakanya-depot', 'construction', 'tmt-16mm', 'TMT Steel Rod 16mm', 'Fe 500D', 'kg', 96, 99, 'in', '1 ton', 'materials/rebar', 1,
    'Direct from depot.', { Diameter: '16 mm', Grade: 'Fe 500D' }],
  ['eh-wire', 'everest-hardware', 'construction', 'binding-wire-18g', 'Binding Wire 18 gauge', 'Annealed', 'kg', 145, 145, 'in', '10 kg', 'materials/binding-wire', 2,
    'Small quantities available.', { Gauge: '18 SWG' }],
  ['nb-cement', 'nepal-build-mart', 'construction', 'cement-opc-50', 'OPC Cement 50 kg', 'OPC 43', 'bag', 840, 860, 'in', '20 bags', 'materials/cement', 0,
    'Ordinary Portland Cement, fresh stock.', { Type: 'OPC 43', Bag: '50 kg' }],
  ['pd-cement', 'panchakanya-depot', 'construction', 'cement-opc-50', 'OPC Cement 50 kg', 'OPC 53', 'bag', 850, 850, 'in', '50 bags', 'materials/cement', 1,
    'High strength OPC 53.', { Type: 'OPC 53', Bag: '50 kg' }],
  ['nb-bricks', 'nepal-build-mart', 'construction', 'red-bricks', 'Red Bricks (machine made)', 'Class A', 'piece', 18, 20, 'in', '2000 pcs', 'materials/bricks', 1,
    'Machine-made red bricks.', { Size: '230 × 110 × 55 mm', Class: 'A' }],
  ['eh-pvc4', 'everest-hardware', 'plastics', 'pvc-pipe-4in', 'PVC Pipe 4 inch', 'SDR 21', 'piece', 520, 520, 'in', '10 pcs', 'materials/pvc-pipe', 1,
    '3 m length pressure pipe.', { Size: '4 inch', Length: '3 m' }],
  ['bp-pvc4', 'birgunj-plastics', 'plastics', 'pvc-pipe-4in', 'PVC Pipe 4 inch', 'SDR 21', 'piece', 480, 495, 'in', '50 pcs', 'materials/pvc-pipe', 2,
    'Factory price, transport from Birgunj extra.', { Size: '4 inch', Length: '3 m' }],
  ['ke-cu25', 'kathmandu-electricals', 'electronics', 'copper-wire-2.5', 'Copper Wire 2.5 mm²', 'FR PVC', 'coil', 3250, 3400, 'in', '1 coil', 'materials/copper-wire', 0,
    '90 m coil, flame retardant.', { Size: '2.5 mm²', Length: '90 m' }],
  ['eh-cu25', 'everest-hardware', 'electronics', 'copper-wire-2.5', 'Copper Wire 2.5 mm²', 'FR PVC', 'coil', 3400, 3400, 'low', '1 coil', 'materials/copper-wire', 4,
    'Limited stock.', { Size: '2.5 mm²', Length: '90 m' }],
  ['ke-board', 'kathmandu-electricals', 'electronics', 'control-board', 'Motor Control Board', 'Industrial', 'piece', null, null, 'in', '1 pc', 'materials/control-board', 2,
    'Made to order — request a quote with your motor rating.', { Use: 'Motor starter', Voltage: '415 V' }],
  ['py-yarn', 'patan-yarn-house', 'textiles', 'cotton-yarn-30s', 'Cotton Yarn 30s', 'Combed', 'kg', 640, 680, 'in', '20 kg', 'materials/cotton-yarn', 1,
    'Combed cotton yarn for weaving and knitting.', { Count: '30s', Type: 'Combed' }],
  ['bm-mixer', 'bhaktapur-machinery', 'machinery', 'concrete-mixer', 'Concrete Mixer (half bag)', 'Diesel', 'piece', null, null, 'in', '1 pc', 'categories/machinery', 5,
    'Half-bag diesel concrete mixer, sale or rent.', { Capacity: 'Half bag', Engine: 'Diesel' }],
  ['ca-urea', 'chitwan-agro', 'agriculture', 'urea-50', 'Urea Fertiliser 50 kg', 'N 46%', 'bag', 1000, 1050, 'low', '10 bags', 'categories/agriculture', 2,
    'Nitrogen fertiliser.', { Nitrogen: '46%', Bag: '50 kg' }],
  ['ca-caustic', 'chitwan-agro', 'chemicals', 'caustic-soda', 'Caustic Soda Flakes', '98%', 'kg', 140, 150, 'in', '25 kg', 'categories/chemicals', 3,
    'Industrial grade caustic soda.', { Purity: '98%' }],
  ['bp-boxes', 'birgunj-plastics', 'packaging', 'corrugated-box', 'Corrugated Box 5-ply', 'Medium', 'piece', 35, 40, 'in', '500 pcs', 'categories/packaging', 1,
    'Custom printing available.', { Ply: '5', Size: '18 × 12 × 12 in' }],
];

function terms(...parts) {
  const words = parts.join(' ').toLowerCase().replace(/[^a-z0-9ऀ-ॿ ]+/g, ' ').split(/\s+/).filter(Boolean);
  const out = new Set();
  for (const w of words) {
    for (let i = 2; i <= w.length; i++) out.add(w.slice(0, i));
    if (w.length === 1) out.add(w);
  }
  return [...out];
}

// ---------------------------------------------------------------- auth accounts
const accounts = {
  sunita: { email: 'sunita@example.com', name: 'Sunita Maharjan', role: 'buyer', phone: '9841234567', city: 'Lalitpur', area: 'Kupondole' },
  bikash: { email: 'bikash@example.com', name: 'Bikash Thapa', role: 'buyer', phone: '9803456789', city: 'Kathmandu', area: 'Baneshwor' },
  hs: { email: 'orders@himalayansteels.com.np', name: 'Ram Bahadur Karki', role: 'supplier', supplierId: 'himalayan-steels', phone: '9851023344', city: 'Kathmandu' },
  eh: { email: 'ramesh@everesthw.com.np', name: 'Ramesh Shrestha', role: 'supplier', supplierId: 'everest-hardware', phone: '9851012345', city: 'Kathmandu' },
  admin: { email: 'admin@khoj.com.np', name: 'Sanjay K.', role: 'admin', phone: '9800000000', city: 'Kathmandu' },
};

async function ensureUser(key) {
  const a = accounts[key];
  let user;
  try {
    user = await auth.getUserByEmail(a.email);
  } catch (e) {
    user = await auth.createUser({ email: a.email, password: PASSWORD, displayName: a.name, emailVerified: true });
    console.log(`  + created login ${a.email}`);
  }
  const doc = { name: a.name, email: a.email, role: a.role, phone: a.phone, city: a.city, area: a.area || '',
    lang: 'en', createdAt: ts(30) };
  if (a.supplierId) doc.supplierId = a.supplierId;
  await db.collection('users').doc(user.uid).set(doc, { merge: true });
  a.uid = user.uid;
}

async function main() {
  console.log('Seeding Khoj sample data…');
  for (const k of Object.keys(accounts)) await ensureUser(k);

  const batch1 = db.batch();
  const counts = {};
  L.forEach((r) => { counts[r[2]] = (counts[r[2]] || 0) + 1; });
  for (const c of categories) {
    batch1.set(db.collection('categories').doc(c.id), { ...c, listingCount: counts[c.id] || 0 }, { merge: true });
  }
  for (const s of suppliers) {
    const { id, owner, ...rest } = s;
    batch1.set(db.collection('suppliers').doc(id), {
      ...rest, ownerUid: owner ? accounts[owner].uid : null, createdAt: ts(60),
    }, { merge: true });
  }
  await batch1.commit();
  console.log(`  ✓ ${categories.length} categories, ${suppliers.length} suppliers`);

  const batch2 = db.batch();
  for (const r of L) {
    const [id, sid, cat, key, name, grade, unit, price, priceMax, stock, minOrder, image, daysAgo, description, specs] = r;
    const s = supById[sid];
    const c = categories.find((x) => x.id === cat);
    batch2.set(db.collection('listings').doc(id), {
      supplierId: sid, supplierName: s.name, supplierInitials: s.initials, supplierArea: s.area, supplierCity: s.city,
      supplierPhone: s.businessPhone, supplierGeo: s.geo, supplierVerified: s.verification === 'verified',
      categoryId: cat, materialKey: key, name, grade, unit, price, priceMax, stock, minOrder, image, description, specs,
      published: true, hidden: false, hiddenReason: null, updatedAt: ts(daysAgo, 2),
      searchTerms: terms(name, grade, c.nameEn, s.name, key.replace(/-/g, ' ')),
    }, { merge: true });
  }
  await batch2.commit();
  console.log(`  ✓ ${L.length} listings`);

  const sun = accounts.sunita, bik = accounts.bikash;
  const enquiries = [
    { id: 'enq-sunita-tmt', buyerUid: sun.uid, buyerName: sun.name, buyerPhone: sun.phone, sharePhone: true,
      supplierId: 'himalayan-steels', supplierName: 'Himalayan Steels', listingId: 'hs-tmt12', listingName: 'TMT Steel Rod 12mm',
      listingImage: 'materials/rebar', quantity: 2000, unit: 'kg', message: 'Need 2,000 kg for a house in Kupondole. Can you deliver this week?',
      status: 'replied', createdAt: ts(1, 3), updatedAt: ts(0, 20), openedAt: ts(1, 2), repliedAt: ts(0, 20),
      lastReply: 'Yes, we can deliver on Thursday. Price NPR 100/kg including delivery inside the ring road.', quotePrice: 100 },
    { id: 'enq-sunita-cement', buyerUid: sun.uid, buyerName: sun.name, buyerPhone: sun.phone, sharePhone: false,
      supplierId: 'nepal-build-mart', supplierName: 'Nepal Build Mart', listingId: 'nb-cement', listingName: 'OPC Cement 50 kg',
      listingImage: 'materials/cement', quantity: 50, unit: 'bag', message: 'Price for 50 bags delivered to Kupondole?',
      status: 'opened', createdAt: ts(0, 6), updatedAt: ts(0, 4), openedAt: ts(0, 4) },
    { id: 'enq-bikash-tmt', buyerUid: bik.uid, buyerName: bik.name, buyerPhone: bik.phone, sharePhone: true,
      supplierId: 'himalayan-steels', supplierName: 'Himalayan Steels', listingId: 'hs-tmt16', listingName: 'TMT Steel Rod 16mm',
      listingImage: 'materials/rebar', quantity: 1200, unit: 'kg', message: 'Is 16mm available for pickup tomorrow?',
      status: 'sent', createdAt: ts(0, 2), updatedAt: ts(0, 2) },
  ];
  const batch3 = db.batch();
  for (const e of enquiries) {
    const { id, ...rest } = e;
    batch3.set(db.collection('enquiries').doc(id), rest, { merge: true });
  }
  await batch3.commit();
  console.log(`  ✓ ${enquiries.length} enquiries`);

  console.log('\nDone! Test logins (password for all: ' + PASSWORD + ')');
  for (const k of Object.keys(accounts)) console.log(`  ${accounts[k].role.padEnd(8)} ${accounts[k].email}`);
  console.log('');
}

main().then(() => process.exit(0)).catch((e) => { console.error(e); process.exit(1); });
