import 'dart:io';

void main() {
  final firebase = File('lib/firebase_options.dart').readAsStringSync();
  final problems = <String>[];
  final apiKey = Platform.environment['API_FOOTBALL_KEY'] ?? '';

  if (apiKey.trim().isEmpty) {
    problems.add('أضف API_FOOTBALL_KEY إلى GitHub Secrets.');
  }
  for (final placeholder in [
    'YOUR_FIREBASE_API_KEY',
    'YOUR_FIREBASE_ANDROID_APP_ID',
    'YOUR_FIREBASE_MESSAGING_SENDER_ID',
    'YOUR_FIREBASE_PROJECT_ID',
  ]) {
    if (firebase.contains(placeholder)) {
      problems.add('أكمل إعداد Firebase في lib/firebase_options.dart');
      break;
    }
  }
  if (problems.isNotEmpty) {
    stderr.writeln('لم يبدأ البناء لأن إعدادات المشروع ناقصة:');
    for (final problem in problems.toSet()) {
      stderr.writeln('- $problem');
    }
    exitCode = 1;
    return;
  }
  final cinemaProxyUrl = Platform.environment['CLOUDWAVE_PROXY_URL'] ?? '';
  if (cinemaProxyUrl.trim().isEmpty) {
    stdout.writeln('ملاحظة: مكتبة الأفلام والمسلسلات ستعرض رسالة إعداد حتى نشر PHP proxy وضبط CLOUDWAVE_PROXY_URL.');
  } else if (!cinemaProxyUrl.startsWith('https://')) {
    problems.add('يجب أن تكون قيمة CLOUDWAVE_PROXY_URL رابط HTTPS لخادم PHP الوسيط.');
  }
  final highlightlyKey = Platform.environment['HIGHLIGHTLY_API_KEY'] ?? '';
  if (highlightlyKey.trim().isEmpty) {
    stdout.writeln('ملاحظة: Highlightly غير مفعّل؛ سيستمر التطبيق باستخدام API-Football فقط.');
  } else {
    stdout.writeln('تم العثور على مفتاح Highlightly الاختياري.');
  }
  stdout.writeln('تم التحقق من إعدادات Firebase ووجود مفتاح API-Football.');
}
