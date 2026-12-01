// One-time Android setup. Works on Windows, macOS and Linux:
//
//   dart run tool/setup_android.dart
//
// 1. Generates the android/ folder with `flutter create` (existing lib/ files are kept).
// 2. Adds the permissions the app needs (internet, location, notifications) + app name.
// 3. Adds the ProGuard rules Razorpay needs for release builds.
import 'dart:io';

Future<void> main() async {
  if (!Directory('android').existsSync()) {
    stdout.writeln('→ flutter create (android only)…');
    final r = await Process.run('flutter', [
      'create',
      '.',
      '--platforms=android',
      '--org',
      'com.aquapure',
      '--project-name',
      'aquapure',
    ], runInShell: true);
    stdout.write(r.stdout);
    stderr.write(r.stderr);
    if (r.exitCode != 0) exit(r.exitCode);
  }

  // --- AndroidManifest.xml -------------------------------------------------
  final manifest = File('android/app/src/main/AndroidManifest.xml');
  var m = manifest.readAsStringSync();
  const perms = [
    'android.permission.INTERNET',
    'android.permission.ACCESS_COARSE_LOCATION',
    'android.permission.ACCESS_FINE_LOCATION',
    'android.permission.POST_NOTIFICATIONS',
  ];
  final missing = perms.where((p) => !m.contains(p)).map((p) => '    <uses-permission android:name="$p"/>\n').join();
  if (missing.isNotEmpty) m = m.replaceFirst(RegExp(r'\n\s*<application'), '\n$missing    <application');
  m = m.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="AquaPure"');
  if (!m.contains('default_notification_channel_id')) {
    m = m.replaceFirst(
      RegExp(r'\s*</application>'),
      '\n'
          '        <meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="orders"/>\n'
          '        <meta-data android:name="com.google.firebase.messaging.default_notification_color" android:resource="@android:color/holo_orange_light"/>\n'
          '    </application>',
    );
  }
  manifest.writeAsStringSync(m);
  stdout.writeln('✔ AndroidManifest.xml: permissions, app name, FCM channel');

  // --- ProGuard rules for Razorpay (release builds) ------------------------
  File('android/app/proguard-rules.pro').writeAsStringSync('''
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/
-keepclasseswithmembers class * {
  public void onPayment*(...);
}
-dontwarn proguard.annotation.Keep
-dontwarn proguard.annotation.KeepClassMembers
''');
  final kts = File('android/app/build.gradle.kts');
  final groovy = File('android/app/build.gradle');
  if (kts.existsSync()) {
    var g = kts.readAsStringSync().replaceFirst(RegExp(r'applicationId = "[^"]*"'), 'applicationId = "com.aquapure.store"');
    if (!g.contains('proguard-rules.pro')) {
      g = g.replaceFirst(
        'signingConfig = signingConfigs.getByName("debug")',
        'signingConfig = signingConfigs.getByName("debug")\n'
            '            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")',
      );
    }
    kts.writeAsStringSync(g);
  } else if (groovy.existsSync()) {
    var g = groovy.readAsStringSync().replaceFirst(RegExp(r'applicationId = "[^"]*"'), 'applicationId = "com.aquapure.store"');
    if (!g.contains('proguard-rules.pro')) {
      g = g.replaceFirst(
        'signingConfig = signingConfigs.debug',
        "signingConfig = signingConfigs.debug\n            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'",
      );
    }
    groovy.writeAsStringSync(g);
  }
  stdout.writeln('✔ applicationId com.aquapure.store + Razorpay ProGuard rules');

  stdout.writeln(
    '\nNext:\n'
    '  dart pub global activate flutterfire_cli\n'
    '  flutterfire configure --platforms=android --android-package-name=com.aquapure.store\n'
    '  flutter run --dart-define-from-file=tool/dart_defines.json',
  );
}
