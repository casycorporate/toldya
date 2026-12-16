/**
 * Kullanıcıya görünen metinler için temizlik: BOM ve kontrol karakterlerini atar, Türkçe dahil tüm
 * Unicode harfleri korur. (safeString yalnızca id/yol gibi ASCII beklenen değerler içindir.)
 */
// eslint-disable-next-line no-control-regex
const CONTROL_CHARS = /[﻿\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g;

function cleanText(str) {
  if (str == null) return "";
  return String(str).replace(CONTROL_CHARS, "");
}

module.exports = { cleanText };
