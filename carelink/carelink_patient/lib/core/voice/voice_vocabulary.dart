/// Improves speech-recognition accuracy with words CareLink knows: doctor
/// names, specialties, lab tests, medicines and chat commands.
///
/// Speech engines return several guesses for each phrase. [best] picks the
/// guess that matches the app's vocabulary best, and [correct] fixes words
/// that were heard almost right ("Anita Mariam" -> "Anita Marium").
abstract final class VoiceVocabulary {
  static final Map<String, String> _words = {}; // lowercase -> preferred spelling

  static const _commands = [
    'doctor', 'doctors', 'slot', 'schedule', 'book', 'confirm', 'appointment',
    'cancel', 'change', 'time', 'first', 'second', 'third', 'fourth', 'fifth',
    'saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday',
    'morning', 'afternoon', 'evening', 'video', 'clinic', 'prescription',
    'report', 'medicine', 'fever', 'headache', 'cough', 'pressure', 'diabetes',
  ];

  // Common short words are never "corrected" into names.
  static const _protected = {
    'about', 'after', 'again', 'also', 'and', 'any', 'anything', 'are', 'back',
    'been', 'before', 'call', 'can', 'could', 'does', 'done', 'down', 'each',
    'feel', 'feeling', 'from', 'have', 'help', 'here', 'into', 'just', 'know',
    'like', 'make', 'many', 'more', 'most', 'much', 'need', 'next', 'only',
    'other', 'over', 'please', 'same', 'show', 'some', 'take', 'than', 'that',
    'them', 'then', 'there', 'they', 'this', 'very', 'want', 'what', 'when',
    'where', 'which', 'with', 'would', 'your', 'today', 'tomorrow', 'night',
    'pain', 'week', 'weeks', 'days', 'hours', 'since', 'still', 'mother',
    'father', 'brother', 'sister', 'family', 'emergency', 'ambulance',
  };

  static void setTerms(Iterable<String> phrases) {
    _words.clear();
    for (final word in _commands) {
      _words[word] = word;
    }
    for (final phrase in phrases) {
      for (final raw in phrase.split(RegExp(r'[\s,()/.\-]+'))) {
        final word = raw.trim();
        if (word.length < 3 || RegExp(r'^\d+$').hasMatch(word)) continue;
        _words.putIfAbsent(word.toLowerCase(), () => word);
      }
    }
  }

  static bool get isEmpty => _words.isEmpty;

  /// How many words of [text] the app recognises (higher = more likely right).
  static int matches(String text) {
    var score = 0;
    for (final token in text.toLowerCase().split(RegExp(r'\s+'))) {
      if (_words.containsKey(token)) score++;
    }
    return score;
  }

  /// Picks the most plausible of the recogniser's guesses.
  static String best(List<({String words, double confidence})> guesses) {
    if (guesses.isEmpty) return '';
    var best = guesses.first;
    var bestScore = -1.0;
    for (var i = 0; i < guesses.length; i++) {
      final g = guesses[i];
      if (g.words.trim().isEmpty) continue;
      final confidence = g.confidence > 0 ? g.confidence : (i == 0 ? .6 : .4);
      // The engine's first guess gets a small head start; app words decide ties.
      final score = confidence + matches(g.words) * .12 + (i == 0 ? .05 : 0);
      if (score > bestScore) {
        bestScore = score;
        best = g;
      }
    }
    return best.words;
  }

  /// Replaces words heard almost right with the app's spelling.
  static String correct(String text) {
    if (_words.isEmpty || text.isEmpty) return text;
    return text.splitMapJoin(
      RegExp(r'[A-Za-z]{4,}'),
      onMatch: (m) {
        final word = m[0]!;
        final lower = word.toLowerCase();
        if (_words.containsKey(lower) || _protected.contains(lower)) return word;
        String? fix;
        var bestRatio = 0.0;
        for (final entry in _words.entries) {
          final candidate = entry.key;
          if (candidate[0] != lower[0]) continue;
          if ((candidate.length - lower.length).abs() > 2) continue;
          final r = _ratio(lower, candidate);
          if (r > bestRatio) {
            bestRatio = r;
            fix = entry.value;
          }
        }
        return bestRatio >= .8 && fix != null ? fix : word;
      },
    );
  }

  static double _ratio(String a, String b) {
    final d = _levenshtein(a, b);
    final longest = a.length > b.length ? a.length : b.length;
    return longest == 0 ? 1 : 1 - d / longest;
  }

  static int _levenshtein(String a, String b) {
    var previous = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final current = List<int>.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        final insert = current[j - 1] + 1;
        final delete = previous[j] + 1;
        final replace = previous[j - 1] + cost;
        current[j] = insert < delete
            ? (insert < replace ? insert : replace)
            : (delete < replace ? delete : replace);
      }
      previous = current;
    }
    return previous[b.length];
  }
}
