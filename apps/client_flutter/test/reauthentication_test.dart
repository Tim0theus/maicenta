import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/mail/reauthentication.dart';

void main() {
  test('finds the account that needs a new sign-in', () {
    expect(
      reauthenticationAccountId(
        'Gmail: maicenta:reauthentication-required:account.gmail-1:'
        'mail server authentication failed: Invalid credentials',
      ),
      'account.gmail-1',
    );
    expect(
      reauthenticationAccountId(
        'mail server authentication failed: Invalid credentials',
      ),
      isNull,
    );
  });
}
