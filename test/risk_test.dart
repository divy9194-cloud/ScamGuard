import 'package:flutter_test/flutter_test.dart';
import 'package:scamguard_global/risk.dart';

void main() {
  test('official HTTPS domain is low risk', () {
    expect(analyzeUrl('https://www.trustedbank.com').level, Level.low);
  });
  test('lookalike domain is high risk', () {
    expect(analyzeUrl('http://paypa1-login.xyz').level, Level.high);
  });
  test('@ trick is high risk', () {
    expect(analyzeUrl('https://google.com@evil.example').level, Level.high);
  });
  test('pressure message is high risk', () {
    expect(analyzeMessage('URGENT: account suspended, send OTP').level, Level.high);
  });
  test('card-like numbers are not retained', () {
    expect(validatePayment('4111 1111 1111 1111').subject, 'Redacted number');
  });
}
