/// Creates the admin login. Prints the password and the authenticator link
/// once; only the two ADMIN_ lines belong on the server.
library;

import 'package:backend/backend.dart';

void main() {
  final password = newAdminSecret();
  final totp = newAdminSecret();
  print('Password (keep it in a password manager):\n  $password\n');
  print('Authenticator app (add by link or enter the secret by hand):');
  print('  otpauth://totp/PCKaiser%20Admin?secret=$totp&issuer=PCKaiser\n');
  print('backend/deploy/.env:');
  print('ADMIN_PASSWORD_HASH=${hashAdminPassword(password)}');
  print('ADMIN_TOTP_SECRET=$totp');
}
