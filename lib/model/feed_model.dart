import 'package:flutter/foundation.dart';
import 'package:toldya/model/user.dart';
import 'package:toldya/model/user_peg_model.dart';

class FeedModel {
  String? key;
  String? parentkey;
  String? childRetoldyaKey;
  String? description;
  String? userId;
  int? likeCount;
  int? statu;
  int? feedResult;
  List<UserPegModel>? likeList;
  int? unlikeCount;
  List<UserPegModel>? unlikeList;
  int? commentCount;
  int? retoldyaCount;
  String? createdAt;
  /// Tahmin bitişi: bu ana kadar katılım açık; sonra kilitlenir (statu 5). Sonrasında yönetici kazanan tarafı belirler.
  String? endDate;
  String? imagePath;
  String? topic;
  List<String>? tags;
  List<String>? replyToldyaKeyList;
  UserModel? user;
  List<String>? reportList;
  /// Report reasons by userId (e.g. "spam", "harassment") for moderation
  Map<String, String>? reportReasons;
  List<String>? favList;
  /// Yönetici moderasyon gerekçesi (sunucu: manualModerationReason)
  String? manualModerationReason;
  /// Tahminci teminatı (sembolik token)
  int? collateralAmount;
  /// İtiraz eden kullanıcı ID'leri
  List<String>? disputeUserIds;
  /// Dağıtım yapıldı mı (Pari-Mutuel ödeme tamamlandı mı)
  bool? distributionDone;
  /// Tahmin sahibinin açarken yazdığı sonuçlandırma kriteri ve kaynağı (isteğe bağlı)
  String? resolutionCriteria;
  String? resolutionCriteriaSourceUrl;
  /// Sunucu (adminResolveToldya) yazar: sonuç gerekçesi, kaynağı ve zamanı
  String? resolutionNote;
  String? resolutionSourceUrl;
  String? resolvedAt;
  /// "manual_admin" ya da "ai_agent" (sunucu yazar).
  String? resolutionSource;
  /// Süre aşımı iptali (sunucu, statu 8): ne zaman, neden ve iade yazıldı mı
  String? cancelledAt;
  String? cancelReason;
  bool? refundDone;
  /// İtiraz penceresinin bittiği an; bu ana kadar puan dağıtılmaz
  String? disputeWindowEndsAt;
  /// null | review | upheld | overturned
  String? disputeStatus;
  String? disputeReviewNote;
  int? disputeCount;
  /// disputes/{userId} anahtarları: itiraz edenler
  List<String>? disputedByUserIds;
  /// Yorum oylama: Katılıyorum sayısı (sadece reply için)
  int? upvoteCount;
  /// Yorum oylama: Katılmıyorum sayısı (sadece reply için)
  int? downvoteCount;
  /// Yorum oylama: Katılıyorum veren kullanıcı ID'leri
  List<String>? upvoteUserIds;
  /// Yorum oylama: Katılmıyorum veren kullanıcı ID'leri
  List<String>? downvoteUserIds;

  FeedModel({
    this.key,
    this.description,
    this.userId,
    this.likeCount,
    this.unlikeCount,
    this.unlikeList,
    this.commentCount,
    this.retoldyaCount,
    this.createdAt,
    this.endDate,
    this.imagePath,
    this.likeList,
    this.tags,
    this.reportList,
    this.reportReasons,
    this.favList,
    this.user,
    this.topic,
    this.replyToldyaKeyList,
    this.parentkey,
    this.statu,
    this.feedResult,
    this.childRetoldyaKey,
    this.manualModerationReason,
    this.collateralAmount,
    this.disputeUserIds,
    this.distributionDone,
    this.resolutionCriteria,
    this.resolutionCriteriaSourceUrl,
    this.upvoteCount,
    this.downvoteCount,
    this.upvoteUserIds,
    this.downvoteUserIds,
  });

  static int? _parseStatuMap(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  FeedModel.fromJson(Map<dynamic, dynamic> map) {
    key = map['key'];
    description = map['description'];
    userId = map['userId']?.toString();
    //  name = map['name'];
    //  profilePic = map['profilePic'];
    likeCount = map['likeCount'] ?? 0;
    unlikeCount = map['unlikeCount'] ?? 0;
    commentCount = map['commentCount'];
    retoldyaCount = map["retoldyaCount"] ?? map["retweetCount"] ?? 0;
    imagePath = map['imagePath'];
    createdAt = map['createdAt'];
    endDate = map['endDate'];
    imagePath = map['imagePath'];
    topic = map['topic'];
    statu = _parseStatuMap(map['statu']);
    feedResult = map['feedResult'];
    // Eski RTDB kayıtları: deprecated alan adı (yalnızca okuma).
    manualModerationReason =
        map['manualModerationReason'] ?? map['aiModerationReason'];
    collateralAmount = map['collateralAmount'];
    distributionDone = map['distributionDone'] ?? false;
    resolutionCriteria = map['resolutionCriteria']?.toString();
    resolutionCriteriaSourceUrl = map['resolutionCriteriaSourceUrl']?.toString();
    resolutionNote = map['resolutionNote']?.toString();
    resolutionSourceUrl = map['resolutionSourceUrl']?.toString();
    resolvedAt = map['resolvedAt']?.toString();
    resolutionSource = map['resolutionSource']?.toString();
    cancelledAt = map['cancelledAt']?.toString();
    cancelReason = map['cancelReason']?.toString();
    refundDone = map['refundDone'] == true;
    disputeWindowEndsAt = map['disputeWindowEndsAt']?.toString();
    disputeStatus = map['disputeStatus']?.toString();
    disputeReviewNote = map['disputeReviewNote']?.toString();
    disputeCount = map['disputeCount'] is num ? (map['disputeCount'] as num).toInt() : null;
    disputedByUserIds = map['disputes'] is Map
        ? (map['disputes'] as Map).keys.map((k) => k.toString()).toList()
        : <String>[];
    upvoteCount = map['upvoteCount'] ?? 0;
    downvoteCount = map['downvoteCount'] ?? 0;
    if (map['upvoteUserIds'] != null) {
      upvoteUserIds = <String>[];
      for (final value in map['upvoteUserIds'] as Iterable) {
        upvoteUserIds!.add(value.toString());
      }
    } else {
      upvoteUserIds = [];
    }
    if (map['downvoteUserIds'] != null) {
      downvoteUserIds = <String>[];
      for (final value in map['downvoteUserIds'] as Iterable) {
        downvoteUserIds!.add(value.toString());
      }
    } else {
      downvoteUserIds = [];
    }
    if (map['disputeUserIds'] != null) {
      disputeUserIds = <String>[];
      for (final value in map['disputeUserIds'] as Iterable) {
        disputeUserIds!.add(value.toString());
      }
    } else {
      disputeUserIds = [];
    }
    //  username = map['username'];
    user = map['user'] != null ? UserModel.fromJson(map['user'] as Map<dynamic, dynamic>) : null;
    _normalizeOwnerFields();
    parentkey = map['parentkey'];
    childRetoldyaKey = map['childRetoldyaKey'] ?? map['childRetwetkey'];
    if (map['tags'] != null) {
      tags = <String>[];
      for (var value in (map['tags'] as Iterable)) {
        tags!.add(value.toString());
      }
    }
    //reportlist
    if (map['reportList'] != null) {
      reportList = <String>[];
      for (final value in map['reportList'] as Iterable) {
        reportList!.add(value.toString());
      }
    } else {
      reportList = [];
    }
    if (map['reportReasons'] != null && map['reportReasons'] is Map) {
      reportReasons = Map<String, String>.from(
        (map['reportReasons'] as Map).map((k, v) => MapEntry(k.toString(), v.toString())),
      );
    } else {
      reportReasons = null;
    }
    //favList
    if (map['favList'] != null) {
      favList = <String>[];
      for (final value in map['favList'] as Iterable) {
        favList!.add(value.toString());
      }
    } else {
      favList = [];
    }
    if (map["likeList"] != null) {
      likeList = <UserPegModel>[];
      final list = map['likeList'];

      if (list is List) {
        for (final value in list) {
          if (value is Map) {
            likeList!.add(UserPegModel.fromJson(value));
          }
        }
      } else if (list is Map) {
        list.forEach((key, value) {
          if (value is Map) {
            likeList!.add(UserPegModel.fromJson(value));
          }
        });
      }
    } else {
      likeList = [];
      likeCount = 0;
    }
    if (map["unlikeList"] != null) {
      unlikeList = <UserPegModel>[];
      final list = map['unlikeList'];

      if (list is List) {
        for (final value in list) {
          if (value is Map) {
            unlikeList!.add(UserPegModel.fromJson(value));
          }
        }
      } else if (list is Map) {
        list.forEach((key, value) {
          if (value is Map) {
            unlikeList!.add(UserPegModel.fromJson(value));
          }
        });
      }
    } else {
      unlikeList = [];
      unlikeCount = 0;
    }

    if (map['replyToldyaKeyList'] != null || map['replyTweetKeyList'] != null) {
      final list = map['replyToldyaKeyList'] ?? map['replyTweetKeyList'];
      replyToldyaKeyList = <String>[];
      for (final value in list as Iterable) {
        replyToldyaKeyList!.add(value.toString());
      }
      commentCount = replyToldyaKeyList!.length;
    } else {
      replyToldyaKeyList = [];
      commentCount = 0;
    }
  }

  static String _firstNonEmpty(List<String?> values) {
    for (final value in values) {
      final trimmed = value?.trim();
      if (trimmed != null && trimmed.isNotEmpty) {
        return trimmed;
      }
    }
    return '';
  }

  String get ownerId => _firstNonEmpty([
        userId,
        user?.userId,
      ]);

  String get authorLabel => _firstNonEmpty([
        user?.userName,
        user?.displayName,
        ownerId,
      ]);

  void _normalizeOwnerFields() {
    final normalizedOwnerId = ownerId;
    if (normalizedOwnerId.isEmpty) return;
    userId = normalizedOwnerId;
    if (user != null) {
      user!.userId = normalizedOwnerId;
    }
  }

  void normalizeOwnershipForWrite() {
    _normalizeOwnerFields();
  }

  bool get isValidToldya {
    // Minimum valid post:
    // - an owner must exist (userId or user.userId)
    // - and either text content or an image should exist
    final hasOwner = ownerId.isNotEmpty;
    final hasContent = (description?.trim().isNotEmpty ?? false) || (imagePath?.trim().isNotEmpty ?? false);
    if (hasOwner && hasContent) return true;
    debugPrint("Invalid Toldya found. Id:- $key ownerId=$ownerId hasContent=$hasContent");
    return false;
  }

  /// Sonuç girilmiş ve itiraz penceresi hâlâ açık mı?
  bool isDisputeWindowOpen([DateTime? now]) {
    if (distributionDone == true || disputeWindowEndsAt == null) return false;
    if (disputeStatus == 'upheld' || disputeStatus == 'overturned') return false;
    final end = DateTime.tryParse(disputeWindowEndsAt!);
    if (end == null) return false;
    return (now ?? DateTime.now()).toUtc().isBefore(end.toUtc());
  }

  bool isParticipant(String userId) =>
      userId.isNotEmpty &&
      ((likeList ?? []).any((e) => e.userId == userId) ||
          (unlikeList ?? []).any((e) => e.userId == userId));

  /// Kullanıcı bu tahmine itiraz edebilir mi? (Sunucu da aynı kuralları uygular.)
  bool canDispute(String userId, [DateTime? now]) =>
      isDisputeWindowOpen(now) &&
      ownerId != userId &&
      isParticipant(userId) &&
      !(disputedByUserIds ?? const []).contains(userId);

  Map<String, dynamic> toJson() {
    _normalizeOwnerFields();
    return {
      "userId": userId,
      "description": description,
      "likeCount": likeCount,
      "unlikeCount": unlikeCount,
      "commentCount": commentCount ?? 0,
      "retoldyaCount": retoldyaCount ?? 0,
      "createdAt": createdAt,
      "endDate": endDate,
      "imagePath": imagePath,
      "likeList": likeList?.map((e) => e.toJson()).toList() ?? [],
      "unlikeList": unlikeList?.map((e) => e.toJson()).toList() ?? [],
      "tags": tags,
      // reportList, reportReasons, favList: yalnızca eski kayıtlardan okunur; yeni
      // uygulama toldyaReports ve userFavorites'e yazar.
      "topic": topic,
      "replyToldyaKeyList": replyToldyaKeyList,
      "user": user?.toJson(),
      "parentkey": parentkey,
      "childRetoldyaKey": childRetoldyaKey,
      "statu": statu,
      "feedResult": feedResult,
      "manualModerationReason": manualModerationReason,
      "collateralAmount": collateralAmount,
      "disputeUserIds": disputeUserIds,
      "distributionDone": distributionDone ?? false,
      "resolutionCriteria": resolutionCriteria,
      "resolutionCriteriaSourceUrl": resolutionCriteriaSourceUrl,
      "upvoteCount": upvoteCount ?? 0,
      "downvoteCount": downvoteCount ?? 0,
      "upvoteUserIds": upvoteUserIds ?? [],
      "downvoteUserIds": downvoteUserIds ?? []
    };
  }
}
