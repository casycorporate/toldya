const functions = require("firebase-functions/v1");
// firebase-admin 14 eski namespace API'sini (admin.apps, admin.database() ...)
// kaldırdı; modüler girişler kullanılıyor.
const { initializeApp, getApps } = require("firebase-admin/app");
const { getDatabase, ServerValue } = require("firebase-admin/database");
const { getAuth } = require("firebase-admin/auth");
const { cleanText } = require("./text");

// Cloud Functions ortamında default app yoksa hemen başlat (soğuk start'ta "default app does not exist" önlenir).
// databaseURL, Cloud Functions ortamında FIREBASE_CONFIG'ten otomatik gelir. functions.config() (Runtime Config)
// Mart 2027'de kapandığı ve firebase-functions v7'de kaldırıldığı için artık kullanılmıyor; gerekirse
// DATABASE_URL, functions/.env dosyasıyla verilebilir.
if (!getApps().length) {
  const dbUrl = process.env.DATABASE_URL;
  if (dbUrl) initializeApp({ databaseURL: dbUrl });
  else initializeApp();
}

let _db = null;
function getDb() {
  if (!_db) _db = getDatabase();
  return _db;
}

// Statu değerleri (lib/helper/constant.dart ile uyumlu)
const STATU_LIVE = 0;
const STATU_LOCKED = 5;
const STATU_OK = 2;
const STATU_PENDING_ADMIN_REVIEW = 6;
const STATU_REJECTED_BY_ADMIN = 7;
/** Süresi içinde sonuçlandırılmadı, puanlar iade edildi (auto_cancel.js). */
const STATU_CANCELLED = 8;

// FeedResult değerleri (lib/helper/constant.dart ile uyumlu)
const FEED_RESULT_LIKE = 1; // Evet
const FEED_RESULT_UNLIKE = 2; // Hayır

/**
 * BOM (U+FEFF) ve 255+ kodlu karakterleri kaldırır; ByteString/Firebase hatasını önler.
 * Yalnızca id, uid, yol gibi değerler için. Kullanıcı metninde ş, ğ, ı, İ'yi boşluğa çevirir;
 * metinler için cleanText kullanın.
 */
function safeString(str) {
  if (str == null) return "";
  let s = String(str).replace(/\uFEFF/g, "");
  let out = "";
  for (let i = 0; i < s.length; i++) {
    const code = s.charCodeAt(i);
    out += code <= 255 ? s[i] : " ";
  }
  return out;
}

/**
 * Objeyi Firebase'e yazmadan önce tüm string değerlerden BOM ve kontrol karakterlerini atar
 * (iç içe dahil). Türkçe karakterler korunur: RTDB değerleri JSON gövdesinde gider, header'da değil.
 */
function deepSanitize(val) {
  if (val == null) return val;
  if (typeof val === "string") return cleanText(val);
  if (Array.isArray(val)) return val.map(deepSanitize);
  if (typeof val === "object") {
    const out = {};
    for (const [k, v] of Object.entries(val)) out[k] = deepSanitize(v);
    return out;
  }
  return val;
}

function sumOfVote(list) {
  if (!list || !Array.isArray(list)) return 0;
  return list.reduce((s, e) => s + (e.pegCount || 0), 0);
}

// --- Tokenomics: Rütbe ve tahmin katılım limitleri (lib/helper/constant.dart ile uyumlu) ---
const XP_CAYLAK_MAX = 500;
const XP_USTA_MIN = 2000;
const RANK_MULTIPLIER_CAYLAK = 0.10;
const RANK_MULTIPLIER_TAHMINCI = 0.25;
const RANK_MULTIPLIER_USTA = 0.50;
const POOL_THRESHOLD = 1000;
const MAX_STAKE_SMALL_POOL = 100;
const DAILY_BONUS_AMOUNT = 500;
const STASH_PAYOUT_RATIO = 0.3;
const STREAK_MIN = 3;
const STREAK_MULTIPLIER = 1.2;
const DRIP_AMOUNT = 200;
const DRIP_INTERVAL_MS = 24 * 60 * 60 * 1000;
const COMMISSION_RATE = 0.05;

function getRankMultiplier(xp) {
  const x = xp || 0;
  if (x < XP_CAYLAK_MAX) return RANK_MULTIPLIER_CAYLAK;
  if (x < XP_USTA_MIN) return RANK_MULTIPLIER_TAHMINCI;
  return RANK_MULTIPLIER_USTA;
}

module.exports = {
  functions,
  ServerValue,
  getAuth,
  getDb,
  safeString,
  cleanText,
  deepSanitize,
  sumOfVote,
  getRankMultiplier,
  // constants
  STATU_LIVE,
  STATU_LOCKED,
  STATU_OK,
  STATU_PENDING_ADMIN_REVIEW,
  STATU_REJECTED_BY_ADMIN,
  STATU_CANCELLED,
  FEED_RESULT_LIKE,
  FEED_RESULT_UNLIKE,
  POOL_THRESHOLD,
  MAX_STAKE_SMALL_POOL,
  DAILY_BONUS_AMOUNT,
  DRIP_AMOUNT,
  DRIP_INTERVAL_MS,
  COMMISSION_RATE,
  STASH_PAYOUT_RATIO,
  STREAK_MIN,
  STREAK_MULTIPLIER,
};

