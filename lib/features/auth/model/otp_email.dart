/// What VTOP's login email looks like, and how to read the code out of it.
///
/// The mail comes from `noreply.sdc@vitap.ac.in`, subject "VTOP Login ...", as
/// an HTML page ("Your one-time password", the code in a box, "Expires in 3
/// minutes"). The code used to be six digits; it can now be any mix of letters,
/// digits and symbols, so it is found by its label and position.
abstract final class VtopOtpEmail {
  /// The only sender whose mail is ever read.
  static const sender = 'noreply.sdc@vitap.ac.in';

  /// Whether [address] is VTOP's sender, however it is capitalised.
  static bool isFromVtop(String? address) =>
      (address ?? '').trim().toLowerCase() == sender;

  /// The code in [body] (HTML or plain text), or null when there is none.
  ///
  /// It used to be six digits; VTOP now also sends mixed letters, digits and
  /// symbols of any length (`wUrWE4uR*`). So the code is found by where it sits,
  /// not by what it looks like:
  ///  1. the word right after a label ("YOUR ONE-TIME PASSWORD", "OTP is",
  ///     "Code:"), if it is not an ordinary word;
  ///  2. a standalone run of six digits (the old email), or six digits spaced
  ///     apart;
  ///  3. failing both, the one token that looks machine-made (mixed case with a
  ///     digit or symbol).
  static String? extractCode(String body) {
    final text = toText(body);

    final labelled = _afterLabel(text);
    if (labelled != null) return labelled;

    // Six digits standing alone. Longer runs of digits (a reference or phone
    // number) are not a code.
    final plain = RegExp(r'(?<!\d)\d{6}(?!\d)').firstMatch(text);
    if (plain != null) return plain.group(0);

    // The digits spaced out one by one: "4 8 8 2 4 5".
    final spaced = RegExp(
      r'(?<!\d)(\d)(?:[ \t ]+(\d)){5}(?!\d)',
    ).firstMatch(text);
    if (spaced != null) {
      return spaced.group(0)!.replaceAll(RegExp(r'[^\d]'), '');
    }

    for (final token in text.split(RegExp(r'\s+'))) {
      if (_machineMade(token)) return token;
    }
    return null;
  }

  static final _label = RegExp(
    r'(one[\s-]*time[\s-]*(?:password|pin|code)|otp|verification\s+code|login\s+code|security\s+code|passcode|password|code)\s*(?:is|:|-|=|–)*\s*',
    caseSensitive: false,
  );

  /// The first token after any label that is the code and not a word of the
  /// sentence.
  static String? _afterLabel(String text) {
    for (final m in _label.allMatches(text)) {
      final rest = text.substring(m.end).trimLeft();
      final tokens = rest.split(RegExp(r'\s+')).take(14).toList();
      if (tokens.isEmpty || tokens.first.isEmpty) continue;

      // A code printed with a space between every character: "w U r W E 4 u R *".
      final singles = tokens.takeWhile((t) => t.length == 1).toList();
      if (singles.length >= 5) return singles.join();

      var first = tokens.first;
      while (first.isNotEmpty && '.,;'.contains(first[first.length - 1])) {
        first = first.substring(0, first.length - 1);
      }
      if (first.isEmpty) continue;
      if (_plausible(first)) return first;
    }
    return null;
  }

  /// Something that could be a code: 4 to 16 characters, no address or link,
  /// and not a plain word.
  static bool _plausible(String t) {
    if (t.length < 4 ||
        t.length > 16 ||
        t.contains('@') ||
        t.contains('://') ||
        t.startsWith('www.')) {
      return false;
    }
    if (RegExp(r'\s').hasMatch(t)) return false;
    if (RegExp(r'^\d+$').hasMatch(t)) return true;
    return !_plainWord(t);
  }

  /// `below`, `Expires`, `OTP`, `VITian`: letters only, in one case, or with a
  /// capital at the front (or two for a name like VITian).
  static bool _plainWord(String t) {
    final w = t.replaceAll(RegExp(r"""^[.,;:!?()"']+|[.,;:!?()"']+$"""), '');
    if (w.isEmpty || !RegExp(r'^\p{L}+$', unicode: true).hasMatch(w)) {
      return false;
    }
    final tail = w.substring(1);
    final upperInTail = tail.runes.where((r) {
      final c = String.fromCharCode(r);
      return c != c.toLowerCase();
    }).length;
    final head = w.length >= 3 ? w.substring(0, 3) : w;
    return w == w.toLowerCase() ||
        w == w.toUpperCase() ||
        tail == tail.toLowerCase() ||
        (w.length <= 8 && upperInTail <= 1 && head == head.toUpperCase());
  }

  /// A token no person would type as a word: it mixes upper and lower case
  /// with a digit or a symbol.
  static bool _machineMade(String t) {
    if (t.length < 6 ||
        t.length > 16 ||
        t.contains('@') ||
        t.contains('://') ||
        t.contains(':') ||
        t.contains('.')) {
      return false;
    }
    final upper = RegExp(r'[A-Z]').hasMatch(t);
    final lower = RegExp(r'[a-z]').hasMatch(t);
    final other = RegExp(r'[0-9]|[^A-Za-z0-9]').hasMatch(t);
    return upper && lower && other;
  }

  /// [html] as the text a person would read: no tags, styles, scripts or
  /// comments, and the common entities decoded.
  static String toText(String html) {
    var text = html;
    text = text.replaceAll(
      RegExp(
        r'<(style|script)\b[^>]*>.*?</\1\s*>',
        caseSensitive: false,
        dotAll: true,
      ),
      ' ',
    );
    text = text.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), ' ');
    // Inline tags do not break a word: a code styled character by character
    // stays one piece.
    text = text.replaceAll(
      RegExp(
        r'</?(?:span|b|strong|i|em|u|font|a|code|tt|mark|small|big|sub|sup)\b[^>]*>',
        caseSensitive: false,
      ),
      '',
    );
    text = text.replaceAll(RegExp(r'<[^>]*>'), ' ');
    text = text
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#160;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
    return text;
  }
}
