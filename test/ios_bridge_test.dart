import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hadaq/core/apps.dart';
import 'package:hadaq/services/device.dart';

/// iPhone: apps are opened by URL scheme from NativeBridge.iosApps, and their
/// «package» is «android-package|scheme» so AppMatcher's aliases still work.
void main() {
  final ios = [for (final (l, p, s) in NativeBridge.iosApps) AppEntry(l, '$p|$s')];

  test('spoken names find the iPhone app', () {
    expect(AppMatcher.find('يوتيوب', ios).first.label, 'يوتيوب');
    expect(AppMatcher.find('واتس', ios).first.label, 'واتساب');
    expect(AppMatcher.find('انستا', ios).first.label, 'انستقرام');
    expect(AppMatcher.find('تطبيق سناب', ios).first.label, 'سناب شات');
  });

  test('schemes for listed entries and for bare Android packages', () {
    expect(NativeBridge.iosSchemeFor('com.google.android.youtube|youtube://'), 'youtube://');
    expect(NativeBridge.iosSchemeFor('com.careem.acma'), 'careem://');
    expect(NativeBridge.iosSchemeFor('com.ubercab'), 'uber://');
    expect(NativeBridge.iosSchemeFor('ee.mtakso.client'), isNull);
  });

  test('every third-party scheme is declared in Info.plist', () {
    // canLaunchUrl only answers for schemes listed in LSApplicationQueriesSchemes.
    final plist = _read('ios/Runner/Info.plist');
    for (final (_, _, scheme) in NativeBridge.iosApps) {
      final name = scheme.split(':').first;
      expect(plist.contains('<string>$name</string>'), isTrue, reason: name);
    }
  });
}

String _read(String path) => File(path).readAsStringSync();
