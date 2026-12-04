import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Store {
  static SharedPreferences? _p;
  static final ValueNotifier<int> coins = ValueNotifier<int>(30);

  static Future<void> init() async {
    try {
      _p = await SharedPreferences.getInstance();
    } catch (_) {}
    coins.value = getInt('coins', 30);
  }

  static int getInt(String k, int d) {
    try {
      return _p?.getInt(k) ?? d;
    } catch (_) {
      return d;
    }
  }

  static void setInt(String k, int v) {
    try {
      _p?.setInt(k, v);
    } catch (_) {}
  }

  static String? getString(String k) {
    try {
      return _p?.getString(k);
    } catch (_) {
      return null;
    }
  }

  static void setString(String k, String v) {
    try {
      _p?.setString(k, v);
    } catch (_) {}
  }

  static void addCoins(int n) {
    coins.value += n;
    setInt('coins', coins.value);
  }

  static String today() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }
}

