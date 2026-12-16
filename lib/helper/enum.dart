// Enum değer adları toString() ile veritabanına ve bildirim payload'larına
// yazılıyor (ör. "NotificationType.Like", Cloud Functions da aynı metni
// gönderiyor). Adları değiştirmek mevcut verileri bozar; bu yüzden
// lowerCamelCase kuralı bu dosyada kapalı.
// ignore_for_file: constant_identifier_names

enum AuthStatus {
  NOT_DETERMINED,
  NOT_LOGGED_IN,
  LOGGED_IN,
}
enum ToldyaType{
  Toldya,
  Detail,
  Reply,
  ParentToldya
}

enum SortUser{
  ByVerified,
  ByAlphabetically,
  ByNewest,
  ByOldest,
  ByXp
}

enum NotificationType{
  NOT_DETERMINED,
  Message,
  Toldya,
  Reply,
  Retoldya,
  Follow,
  Mention,
  Like,
  UnLike
}
enum ConfirmWinner{
  None,
  Like,
  Unlike
}