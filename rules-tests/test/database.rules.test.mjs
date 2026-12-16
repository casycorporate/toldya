// RTDB güvenlik kuralları testleri. Çalıştırma: `npm test` (emulator'ü firebase-tools başlatır).
import { before, after, beforeEach, describe, it } from "node:test";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { initializeTestEnvironment, assertFails, assertSucceeds } from "@firebase/rules-unit-testing";
import { ref, set, update, get, remove, push } from "firebase/database";

const here = path.dirname(fileURLToPath(import.meta.url));
const RULES = fs.readFileSync(path.join(here, "..", "..", "database.rules.json"), "utf8");

let env;
const db = (uid) => (uid ? env.authenticatedContext(uid).database() : env.unauthenticatedContext().database());
const seed = (p, v) => env.withSecurityRulesDisabled((c) => set(ref(c.database(), p), v));

/** Uygulamanın yeni tahmin için gönderdiği gövde (FeedModel.toJson'a yakın). */
const newPrediction = (uid, extra = {}) => ({
  userId: uid,
  description: "Yarın yağmur yağacak mı?",
  commentCount: 0,
  retoldyaCount: 0,
  createdAt: "2026-12-16T08:00:00.000Z",
  endDate: "2026-12-20T08:00:00.000Z",
  tags: ["hava"],
  user: { userId: uid, displayName: "Ali", userName: "@ali", isVerified: false, predictorScore: 0, currentStreak: 0 },
  statu: 6,
  distributionDone: false,
  resolutionCriteria: "MGM verisi",
  upvoteCount: 0,
  downvoteCount: 0,
  ...extra,
});

const livePrediction = (uid) =>
  newPrediction(uid, {
    statu: 0,
    likeList: [{ userId: "bob", pegCount: 100 }],
    likeCount: 1,
    feedResult: null,
  });

before(async () => {
  const [host, port] = (process.env.FIREBASE_DATABASE_EMULATOR_HOST || "127.0.0.1:9000").split(":");
  env = await initializeTestEnvironment({
    projectId: "demo-toldya",
    database: { rules: RULES, host, port: Number(port) },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearDatabase();
  await seed("profile/admin", { userId: "admin", isAdmin: true });
});

describe("toldya okuma", () => {
  it("giriş yapmamış kullanıcı okuyamaz", async () => {
    await assertFails(get(ref(db(null), "toldya")));
  });
  it("giriş yapmış kullanıcı akışı okuyabilir", async () => {
    await assertSucceeds(get(ref(db("alice"), "toldya")));
  });
});

describe("toldya oluşturma", () => {
  it("kendi adına, onay bekleyen tahmin oluşturabilir", async () => {
    await assertSucceeds(push(ref(db("alice"), "toldya"), newPrediction("alice")));
  });
  it("başkası adına oluşturamaz", async () => {
    await assertFails(set(ref(db("alice"), "toldya/x"), newPrediction("bob")));
  });
  it("gömülü user.userId sahibiyle aynı olmalı", async () => {
    const p = newPrediction("alice");
    p.user.userId = "bob";
    await assertFails(set(ref(db("alice"), "toldya/x"), p));
  });
  it("bitiş tarihli tahmini doğrudan yayına (statu 0) alamaz", async () => {
    await assertFails(set(ref(db("alice"), "toldya/x"), newPrediction("alice", { statu: 0 })));
  });
  it("bitiş tarihi olmasa da paylaşım olmayan içerik yayında oluşturulamaz", async () => {
    const p = newPrediction("alice", { statu: 0 });
    delete p.endDate;
    await assertFails(set(ref(db("alice"), "toldya/x"), p));
  });
  it("bitiş tarihi olmayan paylaşım (retoldya) yayında oluşturulabilir", async () => {
    const p = newPrediction("alice", { statu: 0, childRetoldyaKey: "src" });
    delete p.endDate;
    delete p.resolutionCriteria;
    await assertSucceeds(set(ref(db("alice"), "toldya/x"), p));
  });
  for (const [field, value] of [
    ["likeList", [{ userId: "alice", pegCount: 999999 }]],
    ["likeCount", 5],
    ["feedResult", 1],
    ["collateralAmount", 100],
    ["disputeUserIds", ["alice"]],
    ["aiResolution", { status: "done" }],
    ["distributionDone", true],
    ["upvoteCount", 50],
    ["manualModerationReason", "x"],
  ]) {
    it(`oluştururken sunucu alanı yazamaz: ${field}`, async () => {
      await assertFails(set(ref(db("alice"), "toldya/x"), newPrediction("alice", { [field]: value })));
    });
  }
});

describe("toldya güncelleme", () => {
  beforeEach(() => seed("toldya/p1", livePrediction("alice")));

  it("sahibi metni düzenleyebilir (uygulamanın updateToldya gövdesi)", async () => {
    await assertSucceeds(
      update(ref(db("alice"), "toldya/p1"), {
        description: "Yeni metin",
        commentCount: 0,
        retoldyaCount: 0,
        tags: ["hava"],
        user: { userId: "alice", displayName: "Ali 2" },
        upvoteCount: 0,
        downvoteCount: 0,
        upvoteUserIds: [],
        downvoteUserIds: [],
      }),
    );
  });
  it("başkası metni düzenleyemez", async () => {
    await assertFails(update(ref(db("bob"), "toldya/p1"), { description: "hack" }));
  });
  it("sahibi bile sunucu alanlarını değiştiremez", async () => {
    for (const [k, v] of [
      ["statu", 4],
      ["feedResult", 1],
      ["endDate", "2030-01-01T00:00:00Z"],
      ["likeList", []],
      ["likeCount", 99],
      ["distributionDone", true],
      ["aiResolution", { verdict: "yes" }],
      ["resolutionCriteria", "değişti"],
      ["userId", "bob"],
      ["collateralAmount", 0],
    ]) {
      await assertFails(update(ref(db("alice"), "toldya/p1"), { [k]: v }), k);
    }
  });
  it("sahibi oy sayacını değiştiremez", async () => {
    await assertFails(update(ref(db("alice"), "toldya/p1"), { upvoteCount: 10 }));
  });
  it("herkes şikâyet/favori listesine ve paylaşım sayacına yazabilir", async () => {
    await assertSucceeds(set(ref(db("bob"), "toldya/p1/reportList"), ["bob"]));
    await assertSucceeds(set(ref(db("bob"), "toldya/p1/reportReasons"), { bob: "spam" }));
    await assertSucceeds(set(ref(db("bob"), "toldya/p1/favList"), ["bob"]));
    await assertSucceeds(update(ref(db("bob"), "toldya/p1"), { retoldyaCount: 1, commentCount: 0 }));
  });
  it("sayaç negatif olamaz", async () => {
    await assertFails(set(ref(db("bob"), "toldya/p1/retoldyaCount"), -5));
  });
  it("var olmayan tahmine şikâyet/favori yazılamaz", async () => {
    await assertFails(set(ref(db("bob"), "toldya/nope/favList"), ["bob"]));
  });
  it("yönetici hızlı düzeltme yapabilir (endDate + statu + null alanlar)", async () => {
    await assertSucceeds(
      update(ref(db("admin"), "toldya/p1"), {
        endDate: "2027-01-01T00:00:00.000Z",
        statu: 0,
        resolutionDate: null,
        oracleSource: null,
        oracleApiUrl: null,
      }),
    );
  });
});

describe("toldya silme", () => {
  it("sahibi katılımı olmayan tahmini silebilir", async () => {
    await seed("toldya/p2", newPrediction("alice"));
    await assertSucceeds(remove(ref(db("alice"), "toldya/p2")));
  });
  it("sahibi katılım olan tahmini silemez", async () => {
    await seed("toldya/p1", livePrediction("alice"));
    await assertFails(remove(ref(db("alice"), "toldya/p1")));
  });
  it("başkası silemez", async () => {
    await seed("toldya/p2", newPrediction("alice"));
    await assertFails(remove(ref(db("bob"), "toldya/p2")));
  });
});

describe("profile", () => {
  const newProfile = (uid) => ({
    key: uid,
    userId: uid,
    email: "a@b.c",
    displayName: "Ali",
    profilePic: "https://x/y.png",
    bio: "Edit profile to update bio",
    userName: "@ali",
    createdAt: "2026-12-16 08:00:00.000Z",
    fcmToken: null,
    blackList: [],
  });
  const defaults = { pegCount: 50000, stashCount: 0, xp: 0, rank: 1, predictorScore: 0, currentStreak: 0, role: 1, isVerified: false };

  it("giriş yapmış kullanıcı profilleri okuyabilir; giriş yapmamış okuyamaz", async () => {
    await assertSucceeds(get(ref(db("bob"), "profile")));
    await assertFails(get(ref(db(null), "profile")));
  });
  it("yeni kullanıcı profilini ve başlangıç değerlerini yazabilir", async () => {
    await assertSucceeds(update(ref(db("alice"), "profile/alice"), newProfile("alice")));
    await assertSucceeds(update(ref(db("alice"), "profile/alice"), { ...defaults, weeklyXp: null, tier: null }));
  });
  it("başlangıç bakiyesi varsayılandan farklı olamaz", async () => {
    await assertFails(update(ref(db("alice"), "profile/alice"), { pegCount: 9999999 }));
  });
  it("var olan bakiye, XP, rol değiştirilemez; aynı değer yazmak etkisizdir", async () => {
    await seed("profile/alice", { ...newProfile("alice"), ...defaults, pegCount: 120 });
    for (const [k, v] of [["pegCount", 50000], ["xp", 1000], ["role", 99], ["isVerified", true], ["stashCount", 10]]) {
      await assertFails(update(ref(db("alice"), "profile/alice"), { [k]: v }), k);
    }
    await assertSucceeds(update(ref(db("alice"), "profile/alice"), { pegCount: 120, xp: 0 }));
  });
  it("kullanıcı kendini yönetici yapamaz", async () => {
    await assertFails(set(ref(db("alice"), "profile/alice/isAdmin"), true));
  });
  it("sunucu alanlarını (weeklyXp, lastDailyClaimAt, tier) yazamaz", async () => {
    for (const k of ["weeklyXp", "lastDailyClaimAt", "tier", "leagueGroupId"]) {
      await assertFails(set(ref(db("alice"), `profile/alice/${k}`), k === "lastDailyClaimAt" ? "2000-01-01" : 5), k);
    }
  });
  it("başkasının profiline yazamaz (fcmFid dahil)", async () => {
    await seed("profile/bob", newProfile("bob"));
    await assertFails(update(ref(db("alice"), "profile/bob"), { displayName: "hack" }));
    await assertFails(update(ref(db("alice"), "profile/bob"), { fcmFid: "alice-device" }));
  });
  it("kendi fcmFid, sessize alınanlar ve engel listesini yazabilir", async () => {
    await assertSucceeds(update(ref(db("alice"), "profile/alice"), { fcmFid: "fid-123" }));
    await assertSucceeds(set(ref(db("alice"), "profile/alice/mutedPostIds"), ["p1"]));
    await assertSucceeds(set(ref(db("alice"), "profile/alice/blackList"), ["bob"]));
    // Çıkışta bu cihazın FID'si silinir.
    await assertSucceeds(remove(ref(db("alice"), "profile/alice/fcmFid")));
  });
  it("userId başka bir uid olamaz", async () => {
    await assertFails(update(ref(db("alice"), "profile/alice"), { userId: "bob" }));
  });
  it("profil düzenleme (sunucu alanları çıkarılmış createUser gövdesi) geçer", async () => {
    await seed("profile/alice", { ...newProfile("alice"), ...defaults, isAdmin: true });
    await assertSucceeds(
      update(ref(db("alice"), "profile/alice"), { ...newProfile("alice"), displayName: "Yeni", webSite: "https://x" }),
    );
  });
});

describe("notification", () => {
  beforeEach(() => seed("notification/alice/p1", { type: "Like", updatedAt: "x" }));
  it("yalnızca sahibi okur ve siler", async () => {
    await assertSucceeds(get(ref(db("alice"), "notification/alice")));
    await assertFails(get(ref(db("bob"), "notification/alice")));
    await assertFails(remove(ref(db("bob"), "notification/alice/p1")));
    await assertSucceeds(remove(ref(db("alice"), "notification/alice/p1")));
  });
  it("istemci bildirim oluşturamaz", async () => {
    await assertFails(set(ref(db("bob"), "notification/alice/p2"), { type: "Like" }));
    await assertFails(set(ref(db("alice"), "notification/alice/p2"), { type: "Like" }));
  });
});

describe("chats", () => {
  const msg = (from, to) => ({ sender_id: from, receiverId: to, message: "selam", seen: false });
  it("katılımcı mesaj gönderir ve okur", async () => {
    await assertSucceeds(push(ref(db("alice"), "chats/alice-bob"), msg("alice", "bob")));
    await assertSucceeds(get(ref(db("bob"), "chats/alice-bob")));
  });
  it("katılımcı olmayan okuyamaz / yazamaz", async () => {
    await assertFails(get(ref(db("eve"), "chats/alice-bob")));
    await assertFails(push(ref(db("eve"), "chats/alice-bob"), msg("eve", "bob")));
  });
  it("başkası adına mesaj gönderemez, var olan mesajı değiştiremez", async () => {
    await assertFails(push(ref(db("alice"), "chats/alice-bob"), msg("bob", "alice")));
    await seed("chats/alice-bob/m1", msg("bob", "alice"));
    await assertFails(set(ref(db("alice"), "chats/alice-bob/m1"), msg("alice", "bob")));
  });
  it("chatUsers: gönderen her iki listeye yazar, yalnızca sahibi okur", async () => {
    await assertSucceeds(set(ref(db("alice"), "chatUsers/alice/bob"), msg("alice", "bob")));
    await assertSucceeds(set(ref(db("alice"), "chatUsers/bob/alice"), msg("alice", "bob")));
    await assertFails(set(ref(db("eve"), "chatUsers/bob/alice"), msg("eve", "bob")));
    await assertFails(get(ref(db("alice"), "chatUsers/bob")));
  });
});

describe("sunucuya ait düğümler", () => {
  it("leagues okunur ama yazılamaz", async () => {
    await assertSucceeds(get(ref(db("alice"), "leagues/config")));
    await assertFails(set(ref(db("alice"), "leagues/config/currentWeekId"), "w"));
  });
  for (const p of ["settings/aiResolver", "moderationLogs/p1", "followers/alice", "somethingNew"]) {
    it(`${p} istemciye kapalı`, async () => {
      await assertFails(get(ref(db("admin"), p)));
      await assertFails(set(ref(db("alice"), p), { x: 1 }));
    });
  }
});
