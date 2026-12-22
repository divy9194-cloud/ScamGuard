/// Local, offline heuristics. "Low risk" never means guaranteed safe.
enum Level { low, review, high }

class Result {
  Result(this.subject, this.score, this.reasons);
  final String subject;
  final int score;
  final List<String> reasons;
  Level get level =>
      score >= 60 ? Level.high : score >= 30 ? Level.review : Level.low;
}

const _brands = ['paypal', 'apple', 'google', 'amazon', 'microsoft', 'hsbc', 'trustedbank'];
const _badTlds = ['xyz', 'top', 'tk', 'zip', 'click', 'icu', 'cam', 'gq'];
const _shorteners = ['bit.ly', 'tinyurl.com', 't.co', 'is.gd', 'cutt.ly'];
final _url = RegExp(r'(https?://|www\.)\S+', caseSensitive: false);

Result _result(String s, int score, List<String> why) => Result(
    s, score.clamp(0, 100).toInt(), why.isEmpty ? ['No local warning signs found'] : why);

/// True when two strings differ by exactly one edit.
bool _oneEdit(String a, String b) {
  if (a == b || (a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  final x = a.length >= b.length ? i + 1 : i;
  final y = b.length >= a.length ? i + 1 : i;
  return a.substring(x.clamp(0, a.length).toInt()) ==
      b.substring(y.clamp(0, b.length).toInt());
}

Result analyzeUrl(String input) {
  final raw = input.trim();
  final uri = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
  if (uri == null || !uri.host.contains('.') || raw.contains(' ')) {
    return _result(raw, 40, ['Not a recognisable web address']);
  }
  final host = uri.host.toLowerCase();
  final parts = host.split('.');
  var score = 0;
  final why = <String>[];
  void flag(int points, String reason) {
    score += points;
    why.add(reason);
  }

  if (uri.scheme != 'https') flag(30, 'Connection is not HTTPS');
  if (uri.userInfo.isNotEmpty) flag(60, 'Text before @ hides the real destination');
  if (RegExp(r'^\d+(\.\d+){3}$').hasMatch(host)) flag(45, 'Raw IP address instead of a domain');
  if (host.contains('xn--') || host.contains('%') || host.runes.any((c) => c > 127)) {
    flag(45, 'International characters can imitate other letters');
  }
  if (_badTlds.contains(parts.last)) flag(30, 'Frequently abused ending .${parts.last}');
  if (parts.length >= 4) flag(20, 'Unusually many subdomains');
  if (_shorteners.contains(host)) flag(35, 'Shortened link hides the destination');

  // Simplified registrable-domain check (handles e.g. .co.uk, .com.sg).
  final two = parts.length > 2 &&
      parts.last.length == 2 &&
      ['com', 'co', 'org', 'net', 'gov'].contains(parts[parts.length - 2]);
  final owner = parts[(parts.length - (two ? 3 : 2)).clamp(0, parts.length - 1).toInt()];
  for (final brand in _brands) {
    if (owner == brand) continue;
    final tokens = host.split(RegExp(r'[.\-]')).map(
        (t) => t.replaceAll('0', 'o').replaceAll('1', 'l').replaceAll('3', 'e'));
    if (tokens.any((t) => t == brand || (brand.length >= 5 && _oneEdit(t, brand)))) {
      flag(45, 'Looks like an imitation of "$brand"');
      break;
    }
  }
  if (RegExp(r'login|verify|secure|update|wallet').hasMatch('$host${uri.path}'.toLowerCase())) {
    flag(15, 'Uses account or security bait words');
  }
  return _result(raw, score, why);
}

Result analyzeQr(String payload) {
  final p = payload.trim();
  if (RegExp(r'^(https?://|www\.)', caseSensitive: false).hasMatch(p)) return analyzeUrl(p);
  if (RegExp(r'^(upi|bitcoin|ethereum|wifi|sms|smsto|tel):', caseSensitive: false).hasMatch(p)) {
    return _result(p.split(':').first.toUpperCase(), 45,
        ['QR triggers a payment, call, message or network action. Confirm it first']);
  }
  return _result('QR text', 30, ['Unknown QR content. Do not act on it blindly']);
}

Result analyzeMessage(String text) {
  final t = text.toLowerCase();
  const rules = {
    r'urgent|immediately|within \d+ ?(hours?|minutes?)|expires|act now': (25, 'Creates urgency'),
    r'suspended|locked|legal action|arrest|penalty': (25, 'Threatens a consequence'),
    r'\botp\b|password|\bpin\b|cvv|verification code': (35, 'Asks about secret codes'),
    r'gift card|crypto|bitcoin|wire transfer|processing fee': (35, 'Pushes a hard-to-reverse payment'),
    r"you (have )?won|prize|lottery|refund|don't tell|keep this secret": (25, 'Lure or secrecy'),
  };
  var score = 0;
  final why = <String>[];
  rules.forEach((pattern, rule) {
    if (RegExp(pattern).hasMatch(t)) {
      score += rule.$1;
      why.add(rule.$2);
    }
  });
  for (final m in _url.allMatches(text)) {
    final link = analyzeUrl(m.group(0)!);
    if (link.level != Level.low) {
      score += link.score;
      why.addAll(link.reasons);
    }
  }
  return _result('Message', score, why);
}

/// Sandbox only: looks up fictional references, refuses real-looking numbers.
Result validatePayment(String ref) {
  final r = ref.trim().toUpperCase();
  if (RegExp(r'\d{8,}').hasMatch(r.replaceAll(RegExp(r'[\s\-]'), ''))) {
    return _result('Redacted number', 70,
        ['Looks like a real card or account number. Never enter one here']);
  }
  return switch (r) {
    'SBX-MERCHANT-001' => _result(r, 5, ['Sandbox merchant marked verified']),
    'SBX-MERCHANT-666' => _result(r, 90, ['Sandbox merchant marked as reported']),
    _ => _result('Unlisted reference', 45, ['Not in the sandbox sample list']),
  };
}
