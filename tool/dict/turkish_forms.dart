// The inflected forms a Turkish dictionary entry takes with a fixed set of
// common suffixes. tool/dict/build_dict.dart keeps the forms that are also
// attested in the frequency list, so a slip here costs a word, it does not
// invent one. The rule is written down for players in docs/sozluk.md.
//
// Suffix templates use the usual notation: `A` is a/e and `I` is ı/i/u/ü by
// vowel harmony, `D` is d/t, `C` is c/ç, and a leading `(x)` is a buffer
// letter that is only written between two vowels (a consonant) or two
// consonants (a vowel).

const _vowels = 'aeıioöuü';
const _voiceless = 'fstkçşhp';

bool _isVowel(String letter) => _vowels.contains(letter);

String? _lastVowel(String text) {
  for (var i = text.length - 1; i >= 0; i--) {
    if (_isVowel(text[i])) return text[i];
  }
  return null;
}

int _vowelCount(String text) => text.split('').where(_isVowel).length;

/// Something a suffix can be attached to.
class _Stem {
  _Stem(this.text, {String? beforeVowel, String? harmony})
    : beforeVowel = beforeVowel ?? text,
      harmony = harmony ?? _lastVowel(text) ?? 'e';

  final String text;

  /// The shape before a suffix that starts with a vowel (KİTAP, KİTAB-).
  final String beforeVowel;

  /// The vowel the next suffix harmonises with.
  final String harmony;

  bool get endsInVowel => _isVowel(text[text.length - 1]);

  /// This stem with [template] attached. With [softens], a final K of the
  /// result turns into Ğ before a vowel (GELECEK, GELECEĞİ).
  _Stem add(String template, {bool softens = false}) {
    var suffix = template;
    if (template.startsWith('(')) {
      final buffer = template[1];
      final isVowelBuffer = buffer == 'I' || buffer == 'A';
      suffix = template.substring(3);
      if (isVowelBuffer != endsInVowel) suffix = '$buffer$suffix';
    }
    final startsWithVowel = 'AI'.contains(suffix[0]) || _isVowel(suffix[0]);
    final base = startsWithVowel ? beforeVowel : text;
    final out = StringBuffer(base);
    var vowel = harmony;
    var last = base[base.length - 1];
    for (final mark in suffix.split('')) {
      final letter = switch (mark) {
        'A' => 'aıou'.contains(vowel) ? 'a' : 'e',
        'I' => switch (vowel) {
          'a' || 'ı' => 'ı',
          'e' || 'i' => 'i',
          'o' || 'u' => 'u',
          _ => 'ü',
        },
        'D' => _voiceless.contains(last) ? 't' : 'd',
        'C' => _voiceless.contains(last) ? 'ç' : 'c',
        _ => mark,
      };
      if (_isVowel(letter)) vowel = letter;
      out.write(letter);
      last = letter;
    }
    final result = out.toString();
    return _Stem(
      result,
      harmony: vowel,
      beforeVowel: softens && result.endsWith('k')
          ? '${result.substring(0, result.length - 1)}ğ'
          : result,
    );
  }
}

const _fronted = {'a': 'e', 'ı': 'i', 'o': 'ö', 'u': 'ü'};
const _voiced = {'p': 'b', 'ç': 'c', 't': 'd', 'k': 'ğ', 'g': 'ğ'};

/// The stem of a dictionary entry, with the sound changes Zemberek's
/// [attributes] ask for (`Voicing`, `Doubling`, `LastVowelDrop`,
/// `InverseHarmony`). Null for an entry that takes no suffix here.
_Stem? _root(String text, Set<String> attributes, {required bool isVerb}) {
  final vowel = _lastVowel(text);
  if (vowel == null) return null;
  var beforeVowel = text;
  if (attributes.contains('LastVowelDrop') && !isVerb) {
    final at = text.lastIndexOf(vowel);
    beforeVowel = text.substring(0, at) + text.substring(at + 1);
  }
  if (attributes.contains('Doubling')) {
    beforeVowel += beforeVowel[beforeVowel.length - 1];
  }
  final last = text[text.length - 1];
  final softensByDefault =
      !isVerb &&
      !attributes.contains('NoVoicing') &&
      ((_vowelCount(text) > 1 &&
              'pçtk'.contains(last) &&
              !attributes.contains('InverseHarmony')) ||
          text.endsWith('nk') ||
          text.endsWith('og'));
  if (attributes.contains('Voicing') || softensByDefault) {
    final end = beforeVowel[beforeVowel.length - 1];
    final cut = beforeVowel.substring(0, beforeVowel.length - 1);
    if (beforeVowel.endsWith('nk')) {
      beforeVowel = '${cut}g';
    } else if (_voiced.containsKey(end)) {
      beforeVowel = '$cut${_voiced[end]}';
    }
  }
  return _Stem(
    text,
    beforeVowel: beforeVowel,
    harmony: attributes.contains('InverseHarmony')
        ? _fronted[vowel] ?? vowel
        : vowel,
  );
}

const _cases = ['(y)I', '(y)A', 'DA', 'DAn', '(n)In', '(y)lA'];

/// Cases after the third person possessive take an N: EVİ, EVİNDE.
const _casesAfterPossessive = ['nI', 'nA', 'ndA', 'ndAn', 'nIn', 'ylA'];
const _possessives = ['(I)m', '(I)n', '(s)I', '(I)mIz', '(I)nIz'];

/// What a word takes when it is the predicate: İYİYİM, HAZIRIZ, VARDI,
/// YOKSA, EVDEKİ.
const _predicates = [
  'DIr',
  '(y)DI',
  '(y)DIm',
  '(y)DIn',
  '(y)DIk',
  '(y)sA',
  '(y)mIş',
  '(y)ken',
  '(y)Im',
  'sIn',
  '(y)Iz',
  'sInIz',
  'DAki',
];

/// Suffixes that make a new word, which then declines like any other:
/// YAŞLI, İŞSİZ, GENÇLİK, OYUNCU, KENTSEL.
const _derivations = ['lI', 'sIz', 'lIk', 'CI', 'sAl'];

/// Forms of a noun, adjective, numeral or pronoun: plural, possessive and
/// case suffixes in that order; the predicate endings on the bare word; and
/// the same again for the words derived from it.
Iterable<String> nominalForms(String lemma, Set<String> attributes) sync* {
  final root = _root(lemma, attributes, isVerb: false);
  if (root == null) return;
  yield* _declined(root);
  for (final derivation in _derivations) {
    yield* _declined(root.add(derivation, softens: derivation == 'lIk'));
  }
}

Iterable<String> _declined(_Stem root) sync* {
  yield* _nominal(root);
  for (final predicate in _predicates) {
    yield root.add(predicate).text;
  }
  yield root.add('(s)I').add('ndAki').text;
}

Iterable<String> _nominal(_Stem root) sync* {
  for (final number in [root, root.add('lAr')]) {
    for (final possessive in [null, ..._possessives]) {
      final stem = possessive == null ? number : number.add(possessive);
      yield stem.text;
      final cases = possessive == '(s)I' ? _casesAfterPossessive : _cases;
      for (final ending in cases) {
        yield stem.add(ending).text;
      }
    }
  }
}

/// Person endings after the past and the conditional (GELDİM, GELSEK).
const _personsShort = ['', 'm', 'n', 'k', 'nIz', 'lAr'];

/// Person endings after the other tenses (GELİRİM, GELMİŞSİN).
const _personsLong = ['', '(y)Im', 'sIn', '(y)Iz', 'sInIz', 'lAr'];

/// Forms of the verb with stem [stem] (GEL for GELMEK): tenses with person
/// endings, imperatives, the common participles and verbal nouns, the
/// negative, the passive and "can / cannot".
Iterable<String> verbalForms(String stem, Set<String> attributes) sync* {
  final root = _root(stem, attributes, isVerb: true);
  if (root == null) return;
  final aorist = root.endsInVowel
      ? '(I)r'
      : attributes.contains('Aorist_I') ||
            (_vowelCount(stem) > 1 && !attributes.contains('Aorist_A'))
      ? 'Ir'
      : 'Ar';
  yield* _verbal(root, aorist);

  final last = stem[stem.length - 1];
  final passive = root.add(
    root.endsInVowel
        ? 'n'
        : last == 'l'
        ? 'In'
        : 'Il',
  );
  yield passive.text;
  yield passive.add('mAk').text;
  yield* _verbal(passive, 'Ir');

  final causative = root.add(
    root.endsInVowel || (_vowelCount(stem) > 1 && 'lr'.contains(last))
        ? 't'
        : 'DIr',
  );
  yield causative.text;
  yield causative.add('mAk').text;
  yield* _verbal(causative, 'Ir');

  yield* _verbal(root.add('(y)Abil'), 'Ir', withNegative: false);
  yield* _negative(root.add('(y)A'));
}

Iterable<String> _verbal(
  _Stem stem,
  String aorist, {
  bool withNegative = true,
}) sync* {
  for (final tense in ['DI', 'sA']) {
    final marked = stem.add(tense);
    for (final person in _personsShort) {
      yield person.isEmpty ? marked.text : marked.add(person).text;
    }
  }
  final tenses = [
    stem.add('mIş'),
    stem.add(aorist),
    _progressive(stem),
    stem.add('(y)AcAk', softens: true),
    stem.add('mAlI'),
  ];
  for (final marked in tenses) {
    for (final person in _personsLong) {
      yield person.isEmpty ? marked.text : marked.add(person).text;
    }
    // GELİRDİM, GELMİŞTİ, GELECEKSE, GELMİŞTİR.
    final past = marked.add('DI');
    for (final person in _personsShort) {
      yield person.isEmpty ? past.text : past.add(person).text;
    }
    yield marked.add('sA').text;
    yield marked.add('DIr').text;
  }
  yield stem.add(aorist).add('ken').text;
  yield stem.add('sA').add('ydI').text;

  for (final mood in ['sIn', 'sInlAr', '(y)In', '(y)InIz']) {
    yield stem.add(mood).text;
  }
  for (final mood in ['(y)A', '(y)AyIm', '(y)AlIm']) {
    yield stem.add(mood).text;
  }

  for (final ending in [
    '(y)Ip',
    '(y)ArAk',
    '(y)IncA',
    'mAdAn',
    'mAktA',
    'mAktAn',
    'mAklA',
    'mAktAdIr',
    'DIktAn',
  ]) {
    yield stem.add(ending).text;
  }
  // GELEN, GELİŞ, GELME and GEÇİCİ decline like nouns.
  for (final noun in ['(y)An', '(y)Iş', 'mA', '(y)IcI']) {
    yield* _nominal(stem.add(noun));
  }
  // GELDİĞİ, GELECEĞİ: the participles that carry a possessive.
  for (final participle in ['DIk', '(y)AcAk']) {
    final marked = stem.add(participle, softens: true);
    yield marked.text;
    for (final possessive in _possessives) {
      final owned = marked.add(possessive);
      yield owned.text;
      if (possessive == '(s)I') {
        for (final ending in _casesAfterPossessive) {
          yield owned.add(ending).text;
        }
      }
    }
    yield marked.add('lArI').text;
  }

  if (withNegative) yield* _negative(stem);
}

/// GELİYOR, BEKLİYOR, OKUYOR: a final A or E of the stem narrows.
_Stem _progressive(_Stem stem) {
  if (!stem.endsInVowel) return stem.add('Iyor');
  final text = stem.text;
  final last = text[text.length - 1];
  if (!'ae'.contains(last)) return stem.add('yor');
  final cut = text.substring(0, text.length - 1);
  return _Stem(cut, harmony: _lastVowel(cut) ?? last).add('Iyor');
}

Iterable<String> _negative(_Stem stem) sync* {
  final negative = stem.add('mA');
  yield negative.text;
  yield negative.add('k').text;
  for (final tense in ['DI', 'sA']) {
    final marked = negative.add(tense);
    for (final person in _personsShort) {
      yield person.isEmpty ? marked.text : marked.add(person).text;
    }
  }
  final never = stem.add('mAz');
  yield stem.add('mAm').text;
  yield stem.add('mAyIz').text;
  for (final ending in ['', 'sIn', 'lAr', 'DI', 'sA']) {
    yield ending.isEmpty ? never.text : never.add(ending).text;
  }
  final tenses = [
    negative.add('mIş'),
    _progressive(negative),
    negative.add('(y)AcAk', softens: true),
    negative.add('mAlI'),
  ];
  for (final marked in tenses) {
    for (final person in _personsLong) {
      yield person.isEmpty ? marked.text : marked.add(person).text;
    }
  }
  for (final ending in [
    'sIn',
    '(y)In',
    '(y)InIz',
    '(y)An',
    '(y)AnlAr',
    '(y)Ip',
    '(y)IncA',
    'DAn',
  ]) {
    yield negative.add(ending).text;
  }
  // GELMEME, GELMEMESİ.
  yield* _nominal(negative.add('mA'));
  final participle = negative.add('DIk', softens: true);
  yield participle.text;
  yield participle.add('(s)I').text;
  yield participle.add('(I)m').text;
}

/// Entries whose forms the suffix rules do not give. The verbs DEMEK and
/// YEMEK are not in Zemberek's dictionary file at all; before a Y their
/// stems narrow (DİYOR, YİYEN) but not always (DEYİP), so both shapes are
/// tried. O, BU and ŞU take an N before every suffix; BANA, SANA, the forms
/// of SU and NE, the question particle with its person endings, the forms
/// of the old verb İMEK (İDİ, İSE, İKEN) and a few words with -Kİ are
/// simply irregular.
const irregularVerbStems = ['de', 'di', 'ye', 'yi', 'denil'];
const irregularNominalStems = ['on', 'bun', 'şun'];
final irregularForms = [
  'bana',
  'sana',
  'suyu',
  'suyun',
  'suyum',
  'suyunu',
  'suyuna',
  'suyunda',
  'suyundan',
  'neyin',
  'önceki',
  'sonraki',
  'şimdiki',
  'bugünkü',
  'dünkü',
  'yarınki',
  'idi',
  'idim',
  'idin',
  'idik',
  'imiş',
  'iken',
  'ise',
  'isem',
  'isen',
  'isek',
  for (final particle in ['mı', 'mi', 'mu', 'mü'])
    for (final ending in ['sIn', 'yIm', 'yIz', 'sInIz', 'DIr', 'ydI'])
      _Stem(particle).add(ending).text,
];
