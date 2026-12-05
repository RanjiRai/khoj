// Turns database rows into the JSON the Flutter app reads.
// Field names match the old Firestore documents (camelCase), so the app's
// models only need a small change (fromDoc -> fromJson).

const iso = (d) => (d instanceof Date ? d.toISOString() : d ?? null);
const geo = (lat, lng) => (lat == null || lng == null ? null : { lat, lng });

const user = (r) => r && ({
  uid: r.uid,
  name: r.name,
  email: r.email,
  role: r.role,
  phone: r.phone,
  city: r.city,
  area: r.area,
  buyerType: r.buyer_type,
  supplierId: r.supplier_id,
  lang: r.lang,
  photoVersion: r.photo_version,
  createdAt: iso(r.created_at),
});

const category = (r) => r && ({
  id: r.id,
  nameEn: r.name_en,
  nameNe: r.name_ne,
  image: r.image,
  order: r.sort_order,
  featured: r.featured,
  active: r.active,
  listingCount: r.listing_count ?? 0,
});
const CATEGORY_SELECT = `
  SELECT c.*, COALESCE(n.cnt, 0) AS listing_count
  FROM categories c
  LEFT JOIN (SELECT category_id, count(*)::int AS cnt FROM listings
             WHERE published AND NOT hidden GROUP BY category_id) n ON n.category_id = c.id`;

const supplier = (r) => r && ({
  id: r.id,
  ownerUid: r.owner_uid,
  name: r.name,
  initials: r.initials,
  contactPerson: r.contact_person,
  businessPhone: r.business_phone,
  email: r.email,
  area: r.area,
  city: r.city,
  address: r.address,
  geo: geo(r.lat, r.lng),
  type: r.type,
  categories: r.categories || [],
  verification: r.verification,
  reviewCount: r.review_count ?? 0,
  ratingSum: r.rating_sum ?? 0,
  replyTime: r.reply_time,
  since: r.since,
  cover: r.cover,
  about: r.about,
  panVat: r.pan_vat,
  regNo: r.reg_no,
  documents: r.documents || [],
  logoVersion: r.logo_version,
  coverVersion: r.cover_version,
  createdAt: iso(r.created_at),
  reviewedAt: iso(r.reviewed_at),
  verifiedAt: iso(r.verified_at),
});
const SUPPLIER_SELECT = `
  SELECT s.*, COALESCE(rv.cnt, 0) AS review_count, COALESCE(rv.total, 0) AS rating_sum,
         COALESCE(dc.docs, '{}') AS documents
  FROM suppliers s
  LEFT JOIN (SELECT supplier_id, count(*)::int AS cnt, sum(rating)::int AS total
             FROM reviews GROUP BY supplier_id) rv ON rv.supplier_id = s.id
  LEFT JOIN (SELECT supplier_id, array_agg(doc_id ORDER BY doc_id) AS docs
             FROM supplier_documents GROUP BY supplier_id) dc ON dc.supplier_id = s.id`;

const listing = (r) => r && ({
  id: r.id,
  supplierId: r.supplier_id,
  supplierName: r.s_name,
  supplierInitials: r.s_initials,
  supplierArea: r.s_area,
  supplierCity: r.s_city,
  supplierPhone: r.s_phone,
  supplierGeo: geo(r.s_lat, r.s_lng),
  supplierVerified: r.s_verification === 'verified',
  categoryId: r.category_id,
  materialKey: r.material_key,
  name: r.name,
  grade: r.grade,
  unit: r.unit,
  price: r.price,
  priceMax: r.price_max,
  stock: r.stock,
  minOrder: r.min_order,
  image: r.image,
  description: r.description,
  specs: r.specs || {},
  published: r.published,
  hidden: r.hidden,
  hiddenReason: r.hidden_reason,
  hiddenBy: r.hidden_by,
  photoCount: r.photo_count,
  photoVersion: r.photo_version,
  createdAt: iso(r.created_at),
  updatedAt: iso(r.updated_at),
});
// Supplier details are looked up live, so editing the business updates every listing.
const LISTING_SELECT = `
  SELECT l.*, s.name AS s_name, s.initials AS s_initials, s.area AS s_area, s.city AS s_city,
         s.business_phone AS s_phone, s.lat AS s_lat, s.lng AS s_lng, s.verification AS s_verification
  FROM listings l JOIN suppliers s ON s.id = l.supplier_id`;

const enquiry = (r) => r && ({
  id: r.id,
  buyerUid: r.buyer_uid,
  buyerName: r.buyer_name,
  buyerPhone: r.buyer_phone,
  buyerEmail: r.buyer_email,
  sharePhone: r.share_phone,
  supplierId: r.supplier_id,
  supplierName: r.supplier_name,
  listingId: r.listing_id,
  listingName: r.listing_name,
  listingImage: r.listing_image,
  quantity: r.quantity,
  unit: r.unit,
  message: r.message,
  neededBy: r.needed_by,
  status: r.status,
  accepted: r.accepted,
  lastReply: r.last_reply,
  quotePrice: r.quote_price,
  quoteDays: r.quote_days,
  transportCost: r.transport_cost,
  createdAt: iso(r.created_at),
  openedAt: iso(r.opened_at),
  repliedAt: iso(r.replied_at),
  updatedAt: iso(r.updated_at),
});

const message = (r) => ({
  id: String(r.id),
  from: r.sender_role,
  senderUid: r.sender_uid,
  senderName: r.sender_name,
  text: r.text,
  createdAt: iso(r.created_at),
});

const address = (r) => ({
  id: r.id,
  label: r.label,
  name: r.name,
  phone: r.phone,
  area: r.area,
  city: r.city,
  landmark: r.landmark,
  isDefault: r.is_default,
  updatedAt: iso(r.updated_at),
});

const notification = (r) => ({
  id: String(r.id),
  type: r.type,
  title: r.title,
  body: r.body,
  link: r.link,
  read: r.read,
  createdAt: iso(r.created_at),
});

const review = (r) => ({
  buyerUid: r.buyer_uid,
  supplierId: r.supplier_id,
  rating: r.rating,
  text: r.text,
  buyerName: r.buyer_name,
  listingName: r.listing_name,
  enquiryId: r.enquiry_id,
  createdAt: iso(r.created_at),
  updatedAt: iso(r.updated_at),
});

const support = (r) => ({
  id: String(r.id),
  uid: r.uid,
  name: r.name,
  email: r.email,
  phone: r.phone,
  role: r.role,
  topic: r.topic,
  message: r.message,
  status: r.status,
  createdAt: iso(r.created_at),
});

const settings = (r) => ({
  marketplaceName: r.marketplace_name,
  supportEmail: r.support_email,
  supportPhone: r.support_phone,
  announcement: r.announcement,
  allowSupplierSignup: r.allow_supplier_signup,
  requireDocuments: r.require_documents,
  updatedAt: iso(r.updated_at),
});

const adminLog = (r) => ({
  id: String(r.id),
  at: iso(r.at),
  by: r.by_name,
  action: r.action,
  note: r.note,
});

module.exports = {
  user, category, supplier, listing, enquiry, message, address, notification, review, support, settings, adminLog,
  CATEGORY_SELECT, SUPPLIER_SELECT, LISTING_SELECT,
};
