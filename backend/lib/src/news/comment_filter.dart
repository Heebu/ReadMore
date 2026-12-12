/// Rejects obvious spam and abuse before a comment is stored. Anything it
/// misses can still be reported by readers and hidden by moderators.
class CommentFilter {
  CommentFilter({Iterable<String> blocklist = const []})
      : _blocklist = {..._defaultBlocklist, ...blocklist.map((w) => w.toLowerCase())};

  static const maxLinks = 2;

  /// Common spam phrases. Site-specific words are added with
  /// `READMORE_COMMENT_BLOCKLIST`.
  static const _defaultBlocklist = {
    'buy followers',
    'crypto giveaway',
    'double your bitcoin',
    'work from home and earn',
    'click here to claim',
    'whatsapp me on',
    'telegram me on',
    'casino bonus',
    'free followers',
    'make money fast',
  };

  final Set<String> _blocklist;

  static final _link = RegExp(r'(https?://|www\.)\S+', caseSensitive: false);
  static final _repeated = RegExp(r'(.)\1{9,}');
  static final _letters = RegExp('[A-Za-z]');
  static final _upper = RegExp('[A-Z]');

  /// Returns why [text] is rejected, or null when it may be posted.
  /// [previousText] is the author's last comment, to stop repeats.
  String? check(String text, {String? previousText}) {
    final lower = text.toLowerCase();
    if (_link.allMatches(text).length > maxLinks) {
      return 'Comments can include at most $maxLinks links.';
    }
    for (final phrase in _blocklist) {
      if (_containsWord(lower, phrase)) {
        return 'This comment looks like spam or breaks our community guidelines.';
      }
    }
    if (_repeated.hasMatch(text)) return 'Please avoid long runs of repeated characters.';
    final letters = _letters.allMatches(text).length;
    if (letters >= 20 && _upper.allMatches(text).length / letters > 0.8) {
      return 'Please don’t write the whole comment in capital letters.';
    }
    if (previousText != null && previousText.trim().toLowerCase() == lower.trim()) {
      return 'You already posted this comment.';
    }
    return null;
  }

  static bool _containsWord(String haystack, String phrase) {
    var from = 0;
    while (true) {
      final i = haystack.indexOf(phrase, from);
      if (i < 0) return false;
      final before = i == 0 ? '' : haystack[i - 1];
      final end = i + phrase.length;
      final after = end >= haystack.length ? '' : haystack[end];
      bool isWordChar(String c) => c.isNotEmpty && RegExp('[a-z0-9]').hasMatch(c);
      if (!isWordChar(before) && !isWordChar(after)) return true;
      from = i + 1;
    }
  }
}
