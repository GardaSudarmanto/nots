import 'package:flutter_test/flutter_test.dart';
import 'package:nots/core/env/firebase_options.dart';

void main() {
  test('apiKey emulator berformat kunci Google agar diterima SDK Android', () {
    expect(
      RegExp(r'^A[\w-]{38}$').hasMatch(emulatorFirebaseOptions.apiKey),
      isTrue,
    );
    expect(emulatorFirebaseOptions.projectId, startsWith('demo-'));
  });
}
