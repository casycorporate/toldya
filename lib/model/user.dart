class UserModel {
  String? key;
  String? email;
  String? userId;
  String? displayName;
  String? userName;
  String? webSite;
  String? profilePic;
  String? bannerImage;
  String? contact;
  String? bio;
  String? location;
  String? dob;
  String? createdAt;
  bool? isVerified;
  int? followers;
  int? following;
  int? pegCount;
  /// Kilitli bakiye (kazançtan bir kısmı; drip ile harcanabilir bakiyeye aktarılır)
  int? stashCount;
  /// Rütbe/limit için deneyim puanı (backend ile uyumlu)
  int? xp;
  /// Haftalık XP (her Pazar sıfırlanır; lig sıralaması için)
  int? weeklyXp;
  /// Lig tier: Bronze, Silver, Gold, Diamond (backend runWeeklyLeagueReset ile set edilir)
  String? tier;
  /// Bu haftanın lig grubu (backend yazar; istemci yalnızca okur, toJson'a girmez)
  String? leagueGroupId;
  String? leagueWeekId;
  /// Son günlük bonus alım zamanı (ISO string)
  String? lastDailyClaimAt;
  /// Tahmin katılım skoru: Ne kadar isabetli tahminlere katıldı
  int? rank;
  /// Tahminci skoru: Ne kadar tahmini başarıyla sonuçlandırdı
  int? predictorScore;
  /// Ardışık kazanma serisi (3+ iken alev ikonu ve kazanç çarpanı)
  int? currentStreak;
  int? role;
  String? fcmToken;
  List<String>? followersList;
  List<String>? followingList;
  List<String>? blackList;

  UserModel(
      {this.email,
      this.userId,
      this.displayName,
      this.profilePic,
      this.bannerImage,
      this.key,
      this.contact,
      this.bio,
      this.dob,
      this.location,
      this.createdAt,
      this.userName,
      this.followers,
      this.following,
      this.webSite,
      this.isVerified,
      this.fcmToken,
      this.followersList,
      this.followingList,
      this.blackList,
      this.pegCount,
      this.stashCount,
      this.xp,
      this.weeklyXp,
      this.tier,
      this.lastDailyClaimAt,
      this.rank,
      this.predictorScore,
      this.currentStreak,
      this.role});

  UserModel.fromJson(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return;
    }
    followersList = [];
    followingList = [];
    blackList = [];
    email = map['email'];
    userId = map['userId'];
    displayName = map['displayName'];
    profilePic = map['profilePic'];
    bannerImage = map['bannerImage'];
    key = map['key'];
    dob = map['dob'];
    rank = map['rank'];
    bio = map['bio'];
    location = map['location'];
    contact = map['contact'];
    createdAt = map['createdAt'];
    userName = map['userName'];
    userName = map['userName'];
    pegCount = map["pegCount"];
    stashCount = map["stashCount"];
    xp = map["xp"];
    weeklyXp = map["weeklyXp"];
    tier = map["tier"]?.toString();
    leagueGroupId = map["leagueGroupId"]?.toString();
    leagueWeekId = map["leagueWeekId"]?.toString();
    lastDailyClaimAt = map["lastDailyClaimAt"];
    predictorScore = map['predictorScore'];
    currentStreak = map['currentStreak'];
    role = map['role'];
    webSite = map['webSite'];
    fcmToken = map['fcmToken'];
    isVerified = map['isVerified'] ?? false;
    followersList = [];
    followingList = [];
    followers = 0;
    following = 0;

    if (map['blackList'] != null) {
      blackList = <String>[];
      for (var value in (map['blackList'] as Iterable)) {
        blackList!.add(value.toString());
      }
    }
    else{
      blackList=[];
    }
  }

  Map<String, Object?> toJson() {
    return {
      'key': key,
      "userId": userId,
      "email": email,
      'displayName': displayName,
      'profilePic': profilePic,
      'bannerImage': bannerImage,
      'contact': contact,
      'dob': dob,
      'bio': bio,
      'location': location,
      'createdAt': createdAt,
      'userName': userName,
      'webSite': webSite,
      'isVerified': isVerified ?? false,
      'fcmToken': fcmToken,
      'blackList':blackList,
      'pegCount': pegCount,
      'stashCount': stashCount,
      'xp': xp,
      'weeklyXp': weeklyXp,
      'tier': tier,
      'lastDailyClaimAt': lastDailyClaimAt,
      'rank': rank,
      'predictorScore': predictorScore ?? 0,
      'currentStreak': currentStreak ?? 0,
      'role': role
    };
  }

  UserModel copyWith(
      {String? email,
      String? userId,
      String? displayName,
      String? profilePic,
      String? key,
      String? contact,
      String? bio,
      String? dob,
      String? bannerImage,
      String? location,
      String? createdAt,
      String? userName,
      int? followers,
      int? following,
      int? pegCount,
      int? stashCount,
      int? xp,
      int? weeklyXp,
      String? tier,
      String? lastDailyClaimAt,
      String? webSite,
      bool? isVerified,
      String? fcmToken,
      List<String>? followingList,
      List<String>? followersList,
      List<String>? blackList,
      int? rank,
      int? predictorScore,
      int? role}) {
    return UserModel(
        email: email ?? this.email,
        bio: bio ?? this.bio,
        contact: contact ?? this.contact,
        createdAt: createdAt ?? this.createdAt,
        displayName: displayName ?? this.displayName,
        dob: dob ?? this.dob,
        followers: followers ?? this.followers,
        following: following ?? this.following,
        pegCount: pegCount ?? this.pegCount,
        stashCount: stashCount ?? this.stashCount,
        xp: xp ?? this.xp,
        weeklyXp: weeklyXp ?? this.weeklyXp,
        tier: tier ?? this.tier,
        lastDailyClaimAt: lastDailyClaimAt ?? this.lastDailyClaimAt,
        isVerified: isVerified ?? this.isVerified,
        key: key ?? this.key,
        location: location ?? this.location,
        profilePic: profilePic ?? this.profilePic,
        bannerImage: bannerImage ?? this.bannerImage,
        userId: userId ?? this.userId,
        userName: userName ?? this.userName,
        webSite: webSite ?? this.webSite,
        fcmToken: fcmToken ?? this.fcmToken,
        followersList: followersList ?? this.followersList,
        followingList: followingList ?? this.followingList,
        blackList: blackList ?? this.blackList,
        rank: rank ?? this.rank,
        predictorScore: predictorScore ?? this.predictorScore,
        currentStreak: currentStreak ?? currentStreak,
        role: role ?? this.role);
  }

  String getLevel() {
    return "${((rank ?? 0) / 100).toStringAsFixed(0)} ";
    // if (num > 999 && num < 99999) {
    //   return "${(num / 1000).toStringAsFixed(1)} K";
    // } else if (num > 99999 && num < 999999) {
    //   return "${(num / 1000).toStringAsFixed(0)} K";
    // } else if (num > 999999 && num < 999999999) {
    //   return "${(num / 1000000).toStringAsFixed(1)} M";
    // } else if (num > 999999999) {
    //   return "${(num / 1000000000).toStringAsFixed(1)} B";
    // } else {
    //   return num.toString();
    // }
  }

  String getFollower() {
    return '${followers ?? 0}';
  }

  String getFollowing() {
    return '${following ?? 0}';
  }
}
