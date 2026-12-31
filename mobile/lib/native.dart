import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'core.dart';

/// Phone side (Kotlin): call log sync and caller ID. Does nothing outside Android.
class Native {
  static const _c = MethodChannel('easydeals/phone');
  static bool get available => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Are call log, phone and notification permissions given?
  static final ready = ValueNotifier<bool>(true);
  static DateTime? _last;

  static Future<void> check() async {
    if (available) ready.value = await _c.invokeMethod<bool>('hasPermission') ?? false;
  }

  static Future<bool> request() async {
    if (!available) return false;
    ready.value = await _c.invokeMethod<bool>('requestPermission') ?? false;
    if (ready.value) await sync(force: true);
    return ready.value;
  }

  /// Sends new calls with CRM leads to the CRM. Calls with other numbers never leave the phone.
  static Future<void> sync({bool force = false}) async {
    if (!available || me.id.isEmpty) return;
    if (!force && _last != null && DateTime.now().difference(_last!).inSeconds < 60) return;
    final at = sb.auth.currentSession;
    if (at == null || at.isExpired) return;
    _last = DateTime.now();
    try {
      await _c.invokeMethod('sync', {'token': at.accessToken, 'uid': me.id, 'url': sbUrl, 'key': sbKey});
    } catch (_) {
      _last = null;
    }
  }

  /// Saves a file made by the web CRM (Excel, backup) into the phone's Downloads.
  static Future<bool> saveFile(String name, String mime, Uint8List data) async =>
      available && (await _c.invokeMethod<bool>('saveFile', {'name': name, 'mime': mime, 'data': data}) ?? false);

  static Future<List<String>> pickFiles(bool many) async => available ? await _c.invokeListMethod<String>('pickFiles', {'many': many}) ?? [] : [];

  static Future<void> logout() async {
    if (available) await _c.invokeMethod('logout').catchError((_) => null);
  }
}
