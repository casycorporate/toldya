// database.rules.json üreticisi. Kurallar burada okunabilir biçimde tutulur;
// `npm run build:rules` çıktıyı repo kökündeki database.rules.json'a yazar.
// CI, üretilmiş dosyanın bu betikle aynı olduğunu kontrol eder.
const fs = require("fs");
const path = require("path");

const SIGNED_IN = "auth != null";
const ADMIN_FLAG = "root.child('profile').child(auth.uid).child('isAdmin').val()";
const IS_ADMIN = `(auth != null && (${ADMIN_FLAG} === true || ${ADMIN_FLAG} === 'true' || ${ADMIN_FLAG} === 1))`;
const or = (...xs) => xs.map((x) => `(${x})`).join(" || ");
const and = (...xs) => xs.map((x) => `(${x})`).join(" && ");

// Eski uygulama sürümleri (mağazadaki 1.0.0) hâlâ kullanımdayken `true` kalır: o sürüm
// e-posta, telefon, doğum tarihi ve FCM token'ını herkese açık `profile/{uid}` altına,
// favori/şikâyetleri de tahminin içindeki dizilere yazar. Bu yazmalar reddedilirse eski
// uygulamada profil kaydı ve favori/şikâyet bozulur. Remote Config `appVersion` ile eski
// sürüm zorunlu güncellemeye alındıktan sonra `false` yapılıp kurallar yeniden yayınlanır
// (2. aşama, docs/PROFIL_GIZLILIGI.md).
const LEGACY_CLIENTS = true;

// Kişisel alanlar: herkese açık profile yerine yalnızca sahibinin okuyabildiği
// `profilePrivate/{uid}` altında tutulur.
const PRIVATE_PROFILE_FIELDS = {
  email: 320,
  contact: 50,
  dob: 50,
  fcmFid: 512,
  fcmToken: 4096,
};

function buildRules({ legacyClients }) {
  // ---------------------------------------------------------------- toldya
  const OWNER_OF_EXISTING = "data.parent().child('userId').val() === auth.uid";
  const TOLDYA_EXISTS = "data.parent().exists()";

  // Yeni tahmin: sahibi kendisi, yönetici onayı bekler (statu 6). Bitiş tarihi olmayan
  // paylaşımlar (retoldya, childRetoldyaKey dolu) doğrudan yayında (statu 0) olabilir. Sunucu alanları
  // `$other` ile reddedilir (yalnızca yöneticiler yazabilir).
  const CREATE = and(
    SIGNED_IN,
    "!data.exists()",
    "newData.child('userId').val() === auth.uid",
    or(
      "newData.child('statu').val() === 6",
      "newData.child('statu').val() === 0 && newData.child('childRetoldyaKey').isString() && !newData.child('endDate').exists()",
    ),
  );
  // Sahibi silebilir; katılım varsa silemez (katılımcıların puanı yanar).
  const OWNER_DELETE = and(
    SIGNED_IN,
    "data.exists()",
    "!newData.exists()",
    "data.child('userId').val() === auth.uid",
    "!data.child('likeList').exists()",
    "!data.child('unlikeList').exists()",
  );

  const stringList = (maxLen) => ({
    ".validate": "newData.hasChildren()",
    $i: { ".validate": `newData.isString() && newData.val().length <= ${maxLen}` },
  });
  const createOnlyString = (maxLen) => ({
    ".validate": `newData.isString() && newData.val().length <= ${maxLen}`,
  });

  const toldya = {
    ".read": SIGNED_IN,
    ".indexOn": ["userId", "statu", "disputeStatus"],
    $toldyaId: {
      ".write": or(IS_ADMIN, CREATE, OWNER_DELETE),

      // --- Yalnızca oluştururken yazılır
      userId: { ".validate": or(IS_ADMIN, "newData.val() === auth.uid && !data.exists()") },
      createdAt: createOnlyString(64),
      statu: {
        ".validate": or(
          IS_ADMIN,
          "!data.exists() && (newData.val() === 6 || (newData.val() === 0 && newData.parent().child('childRetoldyaKey').isString() && !newData.parent().child('endDate').exists()))",
        ),
      },
      endDate: createOnlyString(64),
      topic: createOnlyString(100),
      resolutionCriteria: createOnlyString(280),
      resolutionCriteriaSourceUrl: createOnlyString(500),
      parentkey: createOnlyString(128),
      childRetoldyaKey: createOnlyString(128),
      challengeeUserId: createOnlyString(128),
      distributionDone: { ".validate": or(IS_ADMIN, "newData.val() === false") },

      // --- Kullanılmayan eski oy alanları. Eski uygulama sürümleri düzenlemede bunları
      // da gönderdiği için sahibine yalnızca aynı değeri yazma izni verilir.
      upvoteCount: {
        ".write": OWNER_OF_EXISTING,
        ".validate": or(IS_ADMIN, "(!data.exists() && newData.val() === 0) || newData.val() === data.val()"),
      },
      downvoteCount: {
        ".write": OWNER_OF_EXISTING,
        ".validate": or(IS_ADMIN, "(!data.exists() && newData.val() === 0) || newData.val() === data.val()"),
      },
      upvoteUserIds: { ".write": OWNER_OF_EXISTING, ".validate": IS_ADMIN },
      downvoteUserIds: { ".write": OWNER_OF_EXISTING, ".validate": IS_ADMIN },

      // --- Sahibi sonradan düzenleyebilir
      description: {
        ".write": OWNER_OF_EXISTING,
        ".validate": "newData.isString() && newData.val().length <= 2000",
      },
      imagePath: {
        ".write": OWNER_OF_EXISTING,
        ".validate": "newData.isString() && newData.val().length <= 1000",
      },
      tags: { ".write": OWNER_OF_EXISTING, ...stringList(100) },
      user: {
        ".write": OWNER_OF_EXISTING,
        ".validate": "newData.child('userId').val() === newData.parent().child('userId').val()",
      },

      // --- Eski sürümün şikâyet/favori dizileri. Herkes tüm diziyi yazabildiği için
      // başkalarının kaydını silebilir ve kimin şikâyet ettiği herkese görünür. Yeni
      // uygulama `toldyaReports` ve `userFavorites` kullanır; 2. aşamada yalnızca yönetici.
      ...(legacyClients
        ? {
            reportList: { ".write": and(SIGNED_IN, TOLDYA_EXISTS), ...stringList(128) },
            reportReasons: {
              ".write": and(SIGNED_IN, TOLDYA_EXISTS),
              $uid: { ".validate": "newData.isString() && newData.val().length <= 64" },
            },
            favList: { ".write": and(SIGNED_IN, TOLDYA_EXISTS), ...stringList(128) },
          }
        : {}),

      // --- Her giriş yapmış kullanıcı (yanıt listesi, yorum/paylaşım sayacı)
      replyToldyaKeyList: { ".write": and(SIGNED_IN, TOLDYA_EXISTS), ...stringList(128) },
      commentCount: {
        ".write": and(SIGNED_IN, TOLDYA_EXISTS),
        ".validate": "newData.isNumber() && newData.val() >= 0",
      },
      retoldyaCount: {
        ".write": and(SIGNED_IN, TOLDYA_EXISTS),
        ".validate": "newData.isNumber() && newData.val() >= 0",
      },

      // --- Geri kalan her şey sunucuya ait (likeList, unlikeList, likeCount, feedResult,
      // collateralAmount, disputeUserIds, disputeStatus, aiResolution, moderasyon alanları...).
      // Admin SDK kuralları atlar; istemcide yalnızca yönetici yazabilir.
      $other: { ".validate": IS_ADMIN },
    },
  };

  // ---------------------------------------------------------------- profile
  const SELF = "auth != null && auth.uid === $uid";
  const ownerString = (maxLen) => ({
    ".write": SELF,
    ".validate": `newData.isString() && newData.val().length <= ${maxLen}`,
  });
  // Sunucuya ait alanlar: kullanıcı yalnızca ilk kayıtta varsayılan değeri yazabilir;
  // sonrasında yalnızca aynı değeri (etkisiz yazma) gönderebilir.
  const initialOnly = (value) => ({
    ".write": and(
      SELF,
      `(!data.exists() && (!newData.exists() || newData.val() === ${value})) || (data.exists() && newData.val() === data.val())`,
    ),
  });

  const profile = {
    ".read": SIGNED_IN,
    $uid: {
      key: { ".write": SELF, ".validate": "newData.val() === $uid" },
      userId: { ".write": SELF, ".validate": "newData.val() === $uid" },
      // Kişisel alanlar `profilePrivate`'a taşındı. Eski sürüm buraya yazmaya devam eder
      // (sunucu tetikleyicisi hemen taşır); 2. aşamada sahibi yalnızca silebilir.
      ...Object.fromEntries(
        Object.entries(PRIVATE_PROFILE_FIELDS).map(([k, maxLen]) => [
          k,
          legacyClients ? ownerString(maxLen) : { ".write": and(SELF, "!newData.exists()") },
        ]),
      ),
      displayName: ownerString(100),
      userName: ownerString(100),
      profilePic: ownerString(2000),
      bannerImage: ownerString(2000),
      bio: ownerString(500),
      location: ownerString(200),
      webSite: ownerString(500),
      createdAt: ownerString(64),
      blackList: { ".write": SELF, ...stringList(128) },
      mutedPostIds: { ".write": SELF, ...stringList(128) },

      pegCount: initialOnly(50000),
      stashCount: initialOnly(0),
      xp: initialOnly(0),
      rank: initialOnly(1),
      predictorScore: initialOnly(0),
      currentStreak: initialOnly(0),
      role: initialOnly(1),
      isVerified: initialOnly(false),

      // isAdmin, weeklyXp, tier, lastDailyClaimAt, lig alanları ve diğer her şey sunucuya ait.
      // Yalnızca var olmayan bir alana null yazmaya (etkisiz) izin verilir; istemci
      // `update` haritasında null alan gönderdiğinde tüm yazma reddedilmesin.
      $other: { ".write": and(SELF, "!data.exists()", "!newData.exists()") },
    },
  };

  // ---------------------------------------------------------------- diğerleri
  const notification = {
    $uid: {
      ".read": SELF,
      // Kayıtları submitStake (sunucu) yazar; kullanıcı yalnızca kendininkini silebilir.
      $toldyaId: { ".write": and(SELF, "!newData.exists()") },
    },
  };

  const IN_CHANNEL = "auth != null && ($channel.beginsWith(auth.uid + '-') || $channel.endsWith('-' + auth.uid))";
  const chats = {
    $channel: {
      ".read": IN_CHANNEL,
      $messageId: {
        ".write": and(IN_CHANNEL, "!data.exists()"),
        ".validate": and(
          "newData.child('sender_id').val() === auth.uid",
          "$channel === auth.uid + '-' + newData.child('receiverId').val() || $channel === newData.child('receiverId').val() + '-' + auth.uid",
        ),
      },
    },
  };

  const chatUsers = {
    $uid: {
      ".read": SELF,
      $otherId: {
        ".write": "auth != null && (auth.uid === $uid || auth.uid === $otherId)",
        ".validate": "newData.child('sender_id').val() === auth.uid",
      },
    },
  };

  const leagues = { ".read": SIGNED_IN };

  // Yalnızca sahibinin (ve Admin SDK ile sunucunun) okuyabildiği kişisel profil alanları.
  const profilePrivate = {
    $uid: {
      ".read": SELF,
      ...Object.fromEntries(Object.entries(PRIVATE_PROFILE_FIELDS).map(([k, maxLen]) => [k, ownerString(maxLen)])),
      $other: { ".validate": false },
    },
  };

  // Favoriler kullanıcının kendi listesinde: kim neyi favorilemiş başkasına görünmez.
  const userFavorites = {
    $uid: {
      ".read": SELF,
      $toldyaId: { ".write": SELF, ".validate": "newData.val() === true" },
    },
  };

  // Şikâyetler: kullanıcı yalnızca kendi şikâyetini yazar/okur/geri alır; tamamını yönetici okur.
  const toldyaReports = {
    ".read": IS_ADMIN,
    $toldyaId: {
      $uid: {
        ".read": SELF,
        ".write": and(SELF, "!newData.exists() || root.child('toldya').child($toldyaId).exists()"),
        ".validate": "newData.hasChildren(['reason'])",
        reason: { ".validate": "newData.isString() && newData.val().length > 0 && newData.val().length <= 64" },
        createdAt: { ".validate": "newData.isString() && newData.val().length <= 64" },
        $other: { ".validate": false },
      },
    },
  };

  const rules = {
    rules: {
      ".read": false,
      ".write": false,
      toldya,
      profile,
      notification,
      chats,
      chatUsers,
      leagues,
      profilePrivate,
      userFavorites,
      toldyaReports,
      // settings, moderationLogs, followers: yalnızca sunucu (varsayılan ret).
    },
  };

  return rules;
}

module.exports = { buildRules, LEGACY_CLIENTS, PRIVATE_PROFILE_FIELDS };

if (require.main !== module) return;

const out = path.join(__dirname, "..", "..", "database.rules.json");
const json = JSON.stringify(buildRules({ legacyClients: LEGACY_CLIENTS }), null, 2) + "\n";
if (process.argv.includes("--check")) {
  const current = fs.existsSync(out) ? fs.readFileSync(out, "utf8") : "";
  if (current !== json) {
    console.error("database.rules.json güncel değil: `cd rules-tests && npm run build:rules` çalıştırın.");
    process.exit(1);
  }
  console.log("database.rules.json güncel.");
} else {
  fs.writeFileSync(out, json);
  console.log("yazıldı:", out);
}
