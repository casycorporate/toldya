
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../model/user.dart';

class SharedPreferenceHelper {
  SharedPreferenceHelper._internal();
  static final SharedPreferenceHelper _singleton =
  SharedPreferenceHelper._internal();

  factory SharedPreferenceHelper() {
    return _singleton;
  }

  Future<String> getUserName() async {
    return (await SharedPreferences.getInstance())
        .getString(UserPreferenceKey.UserName.toString()) ?? '';
  }

  Future clearPreferenceValues() async {
    (await SharedPreferences.getInstance()).clear();
  }

  Future<bool> saveUserProfile(UserModel user) async {
    return (await SharedPreferences.getInstance()).setString(
        UserPreferenceKey.UserProfile.toString(), json.encode(user.toJson()));
  }

  Future<UserModel?> getUserProfile() async {
    final String? jsonString = (await SharedPreferences.getInstance())
        .getString(UserPreferenceKey.UserProfile.toString());
    if (jsonString == null) return null;
    return UserModel.fromJson(json.decode(jsonString));
  }

  // Future<bool> saveLinkMediaInfo(String key, LinkMediaInfo model) async {
  //   return (await SharedPreferences.getInstance())
  //       .setString(key, json.encode(model.toJson()));
  // }
  //
  // Future<LinkMediaInfo?> getLinkMediaInfo(String key) async {
  //   final String? jsonString =
  //   (await SharedPreferences.getInstance()).getString(key);
  //   if (jsonString == null) {
  //     return null;
  //   }
  //   return LinkMediaInfo.fromJson(json.decode(jsonString));
  // }
}

// Anahtarlar cihazda toString() ("UserPreferenceKey.UserProfile") olarak
// saklanıyor; yeniden adlandırmak kayıtlı oturum verisini kaybettirir.
// ignore: constant_identifier_names
enum UserPreferenceKey { AccessToken, UserProfile, UserName, IsFirstTimeApp }