// Profil gizliliği, favoriler ve şikâyetler. Kurallar iki aşama için de test edilir:
//  - legacy: mağazadaki eski sürüm hâlâ kullanımda (database.rules.json bu hâliyle üretilir)
//  - strict: eski sürüm zorunlu güncellemeye alındıktan sonra (LEGACY_CLIENTS = false)
// Her aşama emulator'de ayrı bir veritabanı (projectId) kullanır.
import { before, after, beforeEach, describe, it } from "node:test";
import { createRequire } from "node:module";
import { initializeTestEnvironment, assertFails, assertSucceeds } from "@firebase/rules-unit-testing";
import { ref, set, update, get, remove } from "firebase/database";

const require = createRequire(import.meta.url);
const { buildRules, LEGACY_CLIENTS } = require("../scripts/build-rules.js");

const [host, port] = (process.env.FIREBASE_DATABASE_EMULATOR_HOST || "127.0.0.1:9000").split(":");

const prediction = (uid, extra = {}) => ({
  userId: uid,
  description: "Yarın yağmur yağacak mı?",
  createdAt: "2026-12-16T08:00:00.000Z",
  endDate: "2026-12-20T08:00:00.000Z",
  statu: 0,
  ...extra,
});

it("database.rules.json eski sürüm uyumlu aşamada üretilmiş", () => {
  // 2. aşamaya geçerken bu test de güncellenmeli (docs/PROFIL_GIZLILIGI.md).
  if (LEGACY_CLIENTS !== true) throw new Error("LEGACY_CLIENTS beklenmedik şekilde false");
});

for (const legacy of [true, false]) {
  const phase = legacy ? "legacy" : "strict";

  describe(`gizlilik kuralları (${phase})`, () => {
    let env;
    const db = (uid) => (uid ? env.authenticatedContext(uid).database() : env.unauthenticatedContext().database());
    const seed = (p, v) => env.withSecurityRulesDisabled((c) => set(ref(c.database(), p), v));

    before(async () => {
      env = await initializeTestEnvironment({
        projectId: `demo-privacy-${phase}`,
        database: { rules: JSON.stringify(buildRules({ legacyClients: legacy })), host, port: Number(port) },
      });
    });
    after(() => env.cleanup());
    beforeEach(async () => {
      await env.clearDatabase();
      await seed("profile/admin", { userId: "admin", isAdmin: true });
      await seed("toldya/p1", prediction("bob"));
    });

    describe("profilePrivate", () => {
      it("sahibi kişisel alanlarını yazar ve okur", async () => {
        await assertSucceeds(
          update(ref(db("alice"), "profilePrivate/alice"), {
            email: "alice@example.com",
            contact: "+905551112233",
            dob: "1990-01-01 00:00:00.000",
            fcmFid: "fid-1",
          }),
        );
        await assertSucceeds(get(ref(db("alice"), "profilePrivate/alice")));
        await assertSucceeds(remove(ref(db("alice"), "profilePrivate/alice/fcmFid")));
      });
      it("başkası okuyamaz, yazamaz; liste hâlinde okunamaz", async () => {
        await seed("profilePrivate/alice", { email: "alice@example.com", fcmFid: "fid-1" });
        await assertFails(get(ref(db("bob"), "profilePrivate/alice")));
        await assertFails(get(ref(db("bob"), "profilePrivate/alice/email")));
        await assertFails(get(ref(db("bob"), "profilePrivate")));
        await assertFails(get(ref(db("admin"), "profilePrivate")));
        await assertFails(get(ref(db(null), "profilePrivate/alice")));
        await assertFails(set(ref(db("bob"), "profilePrivate/alice/fcmFid"), "bob-device"));
      });
      it("tanımsız alan ve uzunluk sınırı", async () => {
        await assertFails(set(ref(db("alice"), "profilePrivate/alice/isAdmin"), true));
        await assertFails(set(ref(db("alice"), "profilePrivate/alice/email"), "x".repeat(321)));
        await assertFails(set(ref(db("alice"), "profilePrivate/alice/email"), 5));
      });
    });

    describe("profile kişisel alanları", () => {
      it("sahibi eski kişisel alanları silebilir (yeni uygulama temizliği)", async () => {
        await seed("profile/alice", { userId: "alice", email: "a@b.c", contact: "1", dob: "d", fcmToken: "t", fcmFid: "f" });
        await assertSucceeds(
          update(ref(db("alice"), "profile/alice"), { email: null, contact: null, dob: null, fcmToken: null, fcmFid: null }),
        );
      });
      it("başkası silemez", async () => {
        await seed("profile/alice", { userId: "alice", email: "a@b.c" });
        await assertFails(remove(ref(db("bob"), "profile/alice/email")));
      });
      it(
        legacy ? "eski sürüm e-posta ve FCM token yazabilir" : "e-posta ve FCM token artık herkese açık profile yazılamaz",
        async () => {
          const ops = [
            update(ref(db("alice"), "profile/alice"), { email: "a@b.c", displayName: "Ali" }),
            update(ref(db("alice"), "profile/alice"), { fcmToken: "tok" }),
            set(ref(db("alice"), "profile/alice/dob"), "1990"),
          ];
          for (const op of ops) await (legacy ? assertSucceeds(op) : assertFails(op));
        },
      );
      it("kişisel alanlar olmadan profil kaydı her iki aşamada geçer", async () => {
        await assertSucceeds(
          update(ref(db("alice"), "profile/alice"), {
            key: "alice",
            userId: "alice",
            displayName: "Ali",
            userName: "ali",
            bio: "b",
            createdAt: "2026-12-16 08:00:00.000Z",
            email: null,
            contact: null,
            dob: null,
            fcmToken: null,
          }),
        );
      });
    });

    describe("userFavorites", () => {
      it("sahibi favori ekler, okur, kaldırır", async () => {
        await assertSucceeds(set(ref(db("alice"), "userFavorites/alice/p1"), true));
        await assertSucceeds(get(ref(db("alice"), "userFavorites/alice")));
        await assertSucceeds(remove(ref(db("alice"), "userFavorites/alice/p1")));
      });
      it("başkasının favorilerini okuyamaz, yazamaz", async () => {
        await seed("userFavorites/alice/p1", true);
        await assertFails(get(ref(db("bob"), "userFavorites/alice")));
        await assertFails(get(ref(db("bob"), "userFavorites")));
        await assertFails(set(ref(db("bob"), "userFavorites/alice/p2"), true));
        await assertFails(remove(ref(db("bob"), "userFavorites/alice/p1")));
      });
      it("değer yalnızca true olabilir", async () => {
        await assertFails(set(ref(db("alice"), "userFavorites/alice/p1"), "x"));
        await assertFails(set(ref(db("alice"), "userFavorites/alice/p1"), { a: 1 }));
      });
    });

    describe("toldyaReports", () => {
      const report = { reason: "spam", createdAt: "2026-12-16T08:00:00.000Z" };
      it("kullanıcı kendi şikâyetini yazar, okur, geri alır", async () => {
        await assertSucceeds(set(ref(db("alice"), "toldyaReports/p1/alice"), report));
        await assertSucceeds(get(ref(db("alice"), "toldyaReports/p1/alice")));
        await assertSucceeds(remove(ref(db("alice"), "toldyaReports/p1/alice")));
      });
      it("başkası adına şikâyet edemez, başkasının şikâyetini silemez", async () => {
        await assertFails(set(ref(db("alice"), "toldyaReports/p1/bob"), report));
        await seed("toldyaReports/p1/bob", report);
        await assertFails(remove(ref(db("alice"), "toldyaReports/p1/bob")));
      });
      it("kimin şikâyet ettiğini yalnızca yönetici görür", async () => {
        await seed("toldyaReports/p1/carol", report);
        await assertFails(get(ref(db("bob"), "toldyaReports/p1")));
        await assertFails(get(ref(db("alice"), "toldyaReports/p1/carol")));
        await assertFails(get(ref(db("alice"), "toldyaReports")));
        await assertSucceeds(get(ref(db("admin"), "toldyaReports")));
      });
      it("olmayan tahmine şikâyet yazılamaz; geçersiz gövde reddedilir", async () => {
        await assertFails(set(ref(db("alice"), "toldyaReports/yok/alice"), report));
        await assertFails(set(ref(db("alice"), "toldyaReports/p1/alice"), { createdAt: "x" }));
        await assertFails(set(ref(db("alice"), "toldyaReports/p1/alice"), { reason: "" }));
        await assertFails(set(ref(db("alice"), "toldyaReports/p1/alice"), { ...report, extra: 1 }));
      });
    });

    describe("tahmin içindeki eski favori/şikâyet dizileri", () => {
      it(
        legacy ? "eski sürüm dizileri yazabilir" : "yalnızca yönetici yazabilir",
        async () => {
          const ops = [
            set(ref(db("alice"), "toldya/p1/favList"), ["alice"]),
            set(ref(db("alice"), "toldya/p1/reportList"), ["alice"]),
            set(ref(db("alice"), "toldya/p1/reportReasons"), { alice: "spam" }),
          ];
          for (const op of ops) await (legacy ? assertSucceeds(op) : assertFails(op));
          await assertSucceeds(set(ref(db("admin"), "toldya/p1/favList"), null));
        },
      );
      it("sayaçlar ve yanıt listesi her iki aşamada yazılabilir", async () => {
        await assertSucceeds(set(ref(db("alice"), "toldya/p1/commentCount"), 1));
        await assertSucceeds(set(ref(db("alice"), "toldya/p1/replyToldyaKeyList"), ["r1"]));
      });
    });
  });
}
