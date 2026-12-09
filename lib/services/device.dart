import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/messaging.dart';

/// Camera that is OFF by default: opened for one question, one photo, then closed
/// (design: «الكاميرا مغلقة افتراضيًا… لا تُحفظ الصور»). The photo is kept only in memory.
class CameraService {
  CameraController? controller;

  Future<bool> open() async {
    if (!(await Permission.camera.request()).isGranted) return false;
    final cams = await availableCameras();
    if (cams.isEmpty) return false;
    final back = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
    controller = CameraController(back, ResolutionPreset.high, enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
    await controller!.initialize();
    try {
      await controller!.setFocusMode(FocusMode.auto);
      await controller!.setExposureMode(ExposureMode.auto);
      // Flash only when it's dark: many photos came back «مظلمة».
      await controller!.setFlashMode(FlashMode.auto);
    } catch (_) {}
    return true;
  }

  Future<Uint8List?> capture() async {
    final c = controller;
    if (c == null || !c.value.isInitialized) return null;
    // Hold for a second so focus and exposure settle and the hand steadies
    // (350 ms gave blurry pictures); then focus on the center, where the user points.
    try {
      await c.setFocusPoint(const Offset(0.5, 0.5));
      await c.setExposurePoint(const Offset(0.5, 0.5));
    } catch (_) {}
    await Future.delayed(const Duration(milliseconds: 1100));
    final file = await c.takePicture();
    final bytes = await file.readAsBytes();
    try {
      await File(file.path).delete(); // don't leave the photo on disk
    } catch (_) {}
    return bytes;
  }

  Future<void> close() async {
    final c = controller;
    controller = null;
    await c?.dispose();
  }
}

/// Native bridge: MainActivity.kt on Android, AppDelegate.swift (HadaqNative) on iOS.
///
/// Every call is safe on every platform: it never throws, and on iPhone it falls
/// back to what iOS allows (links and system sheets the user confirms), because iOS
/// has no direct calls, no silent SMS, no list of installed apps, no accessibility
/// service that presses buttons in other apps, and no volume-key events.
class NativeBridge {
  static const _ch = MethodChannel('hadaq/native');

  /// Running as the iPhone app (not web, not Android).
  static bool get isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static void Function()? _volumeUp;
  static void Function(bool ok)? _whatsappSent;

  static void _listen() => _ch.setMethodCallHandler((call) async {
        if (call.method == 'volumeUp') _volumeUp?.call();
        if (call.method == 'whatsappSent') _whatsappSent?.call(call.arguments == true);
        return null;
      });

  /// Android only: iOS gives apps no volume-key events (and App Review forbids
  /// repurposing them), so on iPhone the whole screen stays the «talk» button.
  static void onVolumeUp(void Function() cb) {
    _volumeUp = cb;
    _listen();
  }

  static void onWhatsAppSent(void Function(bool ok) cb) {
    _whatsappSent = cb;
    _listen();
  }

  /// Launchable apps on the phone: (label, package).
  /// iOS can't list installed apps, so it returns the known apps from [iosApps]
  /// that answer to their URL scheme; their «package» is «android-package|scheme».
  static Future<List<(String, String)>> listApps() async {
    if (isIOS) {
      final found = <(String, String)>[];
      for (final (label, pkg, scheme) in iosApps) {
        try {
          if (await canLaunchUrl(Uri.parse(scheme))) found.add((label, '$pkg|$scheme'));
        } catch (_) {}
      }
      return found;
    }
    try {
      final r = await _ch.invokeMethod<List>('listApps') ?? const [];
      return [for (final m in r.cast<Map>()) ('${m['label']}', '${m['package']}')];
    } catch (_) {
      return const [];
    }
  }

  static Future<bool> openApp(String package) async {
    if (isIOS) {
      final scheme = iosSchemeFor(package);
      if (scheme == null) return false;
      try {
        return await launchUrl(Uri.parse(scheme), mode: LaunchMode.externalApplication);
      } catch (_) {
        return false;
      }
    }
    try {
      return await _ch.invokeMethod<bool>('openApp', {'package': package}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Apps Hadaq can open on iPhone: (spoken label, Android package, URL scheme).
  /// The Android package keeps [AppMatcher]'s aliases working unchanged.
  /// Every scheme that isn't Apple's own must also be in Info.plist
  /// LSApplicationQueriesSchemes, or canLaunchUrl says «not installed».
  static const iosApps = <(String, String, String)>[
    ('واتساب', 'com.whatsapp', 'whatsapp://'),
    ('يوتيوب', 'com.google.android.youtube', 'youtube://'),
    ('سناب شات', 'com.snapchat.android', 'snapchat://'),
    ('انستقرام', 'com.instagram.android', 'instagram://'),
    ('تيك توك', 'com.zhiliaoapp.musically', 'tiktok://'),
    ('اكس', 'com.twitter.android', 'twitter://'),
    ('تيليجرام', 'org.telegram', 'tg://'),
    ('فيسبوك', 'com.facebook.katana', 'fb://'),
    ('ماسنجر', 'com.facebook.orca', 'fb-messenger://'),
    ('خرائط قوقل', 'com.google.android.apps.maps', 'comgooglemaps://'),
    ('قوقل', 'com.google.android.googlequicksearchbox', 'google://'),
    ('كروم', 'com.android.chrome', 'googlechrome://'),
    ('جيميل', 'com.google.android.gm', 'googlegmail://'),
    ('سبوتيفاي', 'com.spotify.music', 'spotify://'),
    ('نتفليكس', 'com.netflix', 'nflx://'),
    ('زووم', 'us.zoom', 'zoomus://'),
    ('تيمز', 'com.microsoft.teams', 'msteams://'),
    ('اوبر', 'com.ubercab', 'uber://'),
    ('كريم', 'com.careem.acma', 'careem://'),
    // Apple's own apps.
    ('الرسائل', 'messaging', 'sms:'),
    ('البريد', 'mail', 'message://'),
    ('المتجر', 'com.android.vending', 'itms-apps://'),
    ('الصور', 'gallery', 'photos-redirect://'),
    ('خرائط ابل', 'apple.maps', 'maps://'),
    ('الاعدادات', 'com.android.settings', 'app-settings:'),
  ];

  /// URL scheme for a package from [listApps] («pkg|scheme») or a bare Android
  /// package (ride apps), or null if iOS has no way to open it.
  static String? iosSchemeFor(String package) {
    final bar = package.indexOf('|');
    if (bar >= 0) return package.substring(bar + 1);
    for (final (_, pkg, scheme) in iosApps) {
      if (package == pkg || package.startsWith('$pkg.')) return scheme;
    }
    return null;
  }

  /// Whether the «حَدَق — إرسال واتساب» accessibility service is turned on.
  /// Always false on iOS: no app may press buttons inside another app there.
  static Future<bool> autoSendEnabled() async {
    if (isIOS) return false;
    try {
      return await _ch.invokeMethod<bool>('a11yEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Android: Accessibility settings. iOS: Hadaq's page in the Settings app.
  static Future<void> openAccessibilitySettings() async {
    if (isIOS) return openHadaqSettings();
    try {
      await _ch.invokeMethod('openA11ySettings');
    } catch (_) {}
  }

  /// Opens Hadaq's own switch in Accessibility settings (or the list on older phones).
  static Future<void> openAccessibilityDetails() async {
    if (isIOS) return openHadaqSettings();
    try {
      await _ch.invokeMethod('openA11yDetails');
    } catch (_) {
      await openAccessibilitySettings();
    }
  }

  /// Hadaq's page in the iPhone Settings app (permissions, location).
  static Future<void> openHadaqSettings() async {
    try {
      await _ch.invokeMethod('openSettings');
    } catch (_) {
      try {
        await launchUrl(Uri.parse('app-settings:'));
      } catch (_) {}
    }
  }

  /// Google's one-tap «Turn on location?» prompt. true once location is on.
  /// iOS never lets an app switch Location Services on: it opens Settings and
  /// returns false (the user turns it on there and asks again).
  static Future<bool> enableLocation() async {
    if (isIOS) {
      await openHadaqSettings();
      return false;
    }
    try {
      return await _ch.invokeMethod<bool>('enableLocation') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// The contact's exact WhatsApp number (international digits) as WhatsApp
  /// registered it in the phonebook, or null if they have no WhatsApp.
  /// iOS keeps WhatsApp's data private to WhatsApp: always null there.
  static Future<String?> whatsappNumberFor(String name, String number) async {
    if (isIOS) return null;
    try {
      return await _ch.invokeMethod<String>('waNumber', {'name': name, 'number': number});
    } catch (_) {
      return null;
    }
  }

  /// 'armed' (auto-send on) | 'opened' (user presses send) | 'not_installed' | 'failed'
  /// iOS: always 'opened' (the chat opens with the text typed; the user presses send).
  static Future<String> sendWhatsApp(String phone, String text, {bool auto = true, String mode = 'link'}) async {
    if (isIOS) return _whatsAppLink(phone, text);
    try {
      return await _ch.invokeMethod<String>('sendWhatsApp', {'phone': phone, 'text': text, 'auto': auto, 'mode': mode}) ??
          'failed';
    } catch (_) {
      return 'failed';
    }
  }

  static Future<String> _whatsAppLink(String phone, String text) async {
    try {
      if (!await canLaunchUrl(Uri.parse('whatsapp://send'))) return 'not_installed';
      final digits = Messaging.whatsappNumber(phone).replaceAll(RegExp(r'\D'), '');
      final url = 'whatsapp://send?phone=$digits&text=${Uri.encodeComponent(text)}';
      return await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication) ? 'opened' : 'failed';
    } catch (_) {
      return 'failed';
    }
  }

  /// iOS sends SMS only through the system sheet the user confirms: no permission needed.
  static Future<bool> ensureSmsPermission() async {
    if (isIOS || kIsWeb) return true;
    try {
      return (await Permission.sms.request()).isGranted;
    } catch (_) {
      return false;
    }
  }

  /// Returns the number of messages sent, or -1 on failure.
  /// iOS: shows the Messages sheet with the numbers and text filled in; counts as
  /// sent only when the user presses send there (0 if they cancel).
  static Future<int> sendSms(List<String> numbers, String text) async {
    try {
      if (!await ensureSmsPermission()) return -1;
      return await _ch.invokeMethod<int>('sendSms', {'numbers': numbers, 'text': text}) ?? 0;
    } catch (_) {
      return -1;
    }
  }
}

/// «هز الهاتف 3 مرات» -> SOS.
class ShakeDetector {
  StreamSubscription<UserAccelerometerEvent>? _sub;
  final List<DateTime> _peaks = [];
  DateTime _lastPeak = DateTime(2000);

  void start(void Function() onTripleShake) {
    _sub = userAccelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
      final g = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
      final now = DateTime.now();
      if (g > 18 && now.difference(_lastPeak).inMilliseconds > 250) {
        _lastPeak = now;
        _peaks.add(now);
        _peaks.removeWhere((t) => now.difference(t).inMilliseconds > 1500);
        if (_peaks.length >= 3) {
          _peaks.clear();
          onTripleShake();
        }
      }
    });
  }

  void stop() => _sub?.cancel();
}
