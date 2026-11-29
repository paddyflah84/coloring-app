import 'dart:ui';

/// A letter as ordered pen strokes.
///
/// Units: capitals run from y = 0 to the baseline at y = 100, small letters
/// start at y = 45, and tails reach y = 132. Stroke strings use only the
/// absolute M, L and C commands of SVG paths.
class Letter {
  const Letter(this.width, this.strokes);

  final double width;
  final List<String> strokes;
}

const double kLetterTop = -8;
const double kLetterBottom = 136;
const double kLetterGap = 14;
const double kSpaceWidth = 40;

/// From one line to the next, and the extra needed under letters with tails.
const double kLinePitch = 118;
const double kTailDepth = 26;

/// Words wider than this are split, so that letters stay big enough to trace.
const double kSplitWidth = 520;

/// Where long words read best when split.
const List<String> _goodBreaks = ['Ambu-lance', 'Heli-copter'];

const _bowlLeft =
    'M50 60 C46 49 39 45 30 45 C14 45 5 57 5 72 C5 88 14 100 30 100 C39 100 46 96 50 85';
const _bowlRight =
    'M8 60 C12 49 22 45 31 45 C47 45 56 57 56 72 C56 88 47 100 31 100 C22 100 12 96 8 85';

const Map<String, Letter> kLetters = {
  'A': Letter(70, ['M35 0 L5 100', 'M35 0 L65 100', 'M17 62 L53 62']),
  'B': Letter(62, [
    'M8 0 L8 100',
    'M8 0 L30 0 C58 0 58 48 30 48 L8 48',
    'M8 48 L32 48 C64 48 64 100 32 100 L8 100',
  ]),
  'C': Letter(74, [
    'M68 20 C60 4 50 0 40 0 C18 0 5 22 5 50 C5 78 18 100 40 100 C50 100 60 96 68 80',
  ]),
  'D': Letter(72, ['M8 0 L8 100', 'M8 0 L28 0 C80 0 80 100 28 100 L8 100']),
  'E': Letter(58, ['M8 0 L8 100', 'M8 0 L52 0', 'M8 50 L46 50', 'M8 100 L52 100']),
  'F': Letter(56, ['M8 0 L8 100', 'M8 0 L52 0', 'M8 50 L44 50']),
  'G': Letter(76, [
    'M68 20 C60 4 50 0 40 0 C18 0 5 22 5 50 C5 78 18 100 40 100 C58 100 69 88 69 56 L44 56',
  ]),
  'H': Letter(70, ['M8 0 L8 100', 'M62 0 L62 100', 'M8 50 L62 50']),
  'I': Letter(24, ['M12 0 L12 100']),
  'J': Letter(50, ['M42 0 L42 72 C42 110 8 110 6 76']),
  'K': Letter(60, ['M8 0 L8 100', 'M54 0 L8 56', 'M24 37 L56 100']),
  'L': Letter(56, ['M8 0 L8 100 L52 100']),
  'M': Letter(84, ['M8 100 L8 0', 'M8 0 L42 70 L76 0', 'M76 0 L76 100']),
  'N': Letter(70, ['M8 100 L8 0', 'M8 0 L62 100', 'M62 100 L62 0']),
  'O': Letter(80, [
    'M40 0 C18 0 5 22 5 50 C5 78 18 100 40 100 C62 100 75 78 75 50 C75 22 62 0 40 0',
  ]),
  'P': Letter(60, ['M8 0 L8 100', 'M8 0 L32 0 C62 0 62 52 32 52 L8 52']),
  'Q': Letter(82, [
    'M40 0 C18 0 5 22 5 50 C5 78 18 100 40 100 C62 100 75 78 75 50 C75 22 62 0 40 0',
    'M50 72 L76 106',
  ]),
  'R': Letter(62, [
    'M8 0 L8 100',
    'M8 0 L32 0 C62 0 62 50 32 50 L8 50',
    'M28 50 L56 100',
  ]),
  'S': Letter(60, [
    'M53 16 C46 3 38 0 30 0 C16 0 7 10 7 24 C7 40 18 45 30 50 C43 55 54 61 54 76 C54 92 42 100 30 100 C18 100 10 94 6 82',
  ]),
  'T': Letter(64, ['M32 0 L32 100', 'M5 0 L59 0']),
  'U': Letter(68, ['M8 0 L8 64 C8 112 60 112 60 64 L60 0']),
  'V': Letter(68, ['M5 0 L34 100 L63 0']),
  'W': Letter(94, ['M5 0 L26 100 L47 20 L68 100 L89 0']),
  'X': Letter(64, ['M6 0 L58 100', 'M58 0 L6 100']),
  'Y': Letter(64, ['M5 0 L32 50', 'M59 0 L32 50 L32 100']),
  'Z': Letter(62, ['M6 0 L56 0 L6 100 L56 100']),
  'a': Letter(58, [_bowlLeft, 'M50 45 L50 100']),
  'b': Letter(62, ['M8 0 L8 100', _bowlRight]),
  'c': Letter(54, [
    'M49 57 C44 48 38 45 30 45 C14 45 5 57 5 72 C5 88 14 100 30 100 C38 100 45 97 50 88',
  ]),
  'd': Letter(58, [_bowlLeft, 'M50 0 L50 100']),
  'e': Letter(56, [
    'M6 72 L51 72 C51 54 42 45 29 45 C14 45 5 57 5 72 C5 88 14 100 30 100 C39 100 46 97 50 88',
  ]),
  'f': Letter(42, ['M40 8 C34 -2 18 -2 18 22 L18 100', 'M5 45 L36 45']),
  'g': Letter(58, [_bowlLeft, 'M50 45 L50 108 C50 136 14 136 8 118']),
  'h': Letter(58, ['M8 0 L8 100', 'M8 64 C16 40 50 36 50 66 L50 100']),
  'i': Letter(22, ['M11 45 L11 100', 'M11 20 L11 20']),
  'j': Letter(30, ['M22 45 L22 110 C22 132 6 134 2 122', 'M22 20 L22 20']),
  'k': Letter(50, ['M8 0 L8 100', 'M44 45 L8 76', 'M21 65 L46 100']),
  'l': Letter(22, ['M11 0 L11 100']),
  'm': Letter(84, [
    'M8 45 L8 100',
    'M8 62 C14 40 42 38 42 64 L42 100',
    'M42 62 C48 40 76 38 76 64 L76 100',
  ]),
  'n': Letter(58, ['M8 45 L8 100', 'M8 64 C16 40 50 36 50 66 L50 100']),
  'o': Letter(60, [
    'M30 45 C14 45 5 57 5 72 C5 88 14 100 30 100 C46 100 55 88 55 72 C55 57 46 45 30 45',
  ]),
  'p': Letter(62, ['M8 45 L8 132', _bowlRight]),
  'q': Letter(58, [_bowlLeft, 'M50 45 L50 132']),
  'r': Letter(42, ['M8 45 L8 100', 'M8 64 C14 48 28 42 38 49']),
  's': Letter(46, [
    'M41 54 C36 47 30 45 24 45 C14 45 8 51 8 58 C8 67 16 70 24 72 C34 74 41 78 41 87 C41 96 33 100 24 100 C15 100 9 97 5 90',
  ]),
  't': Letter(42, ['M18 14 L18 82 C18 100 30 103 37 96', 'M5 45 L36 45']),
  'u': Letter(58, ['M8 45 L8 78 C8 106 48 106 50 78', 'M50 45 L50 100']),
  'v': Letter(56, ['M5 45 L28 100 L51 45']),
  'w': Letter(78, ['M5 45 L22 100 L39 56 L56 100 L73 45']),
  'x': Letter(52, ['M6 45 L46 100', 'M46 45 L6 100']),
  'y': Letter(56, ['M5 45 L28 98', 'M51 45 L18 130']),
  'z': Letter(50, ['M6 45 L44 45 L6 100 L44 100']),
};

double wordWidth(String word) {
  var x = 0.0;
  for (final ch in word.split('')) {
    final letter = kLetters[ch];
    x += letter == null ? kSpaceWidth : letter.width + kLetterGap;
  }
  return x <= kLetterGap ? 1 : x - kLetterGap;
}

/// The word as one line, or two if it is long: at a space when there is one,
/// otherwise at a known good place, otherwise near the middle.
List<String> splitWord(String word) {
  if (wordWidth(word) <= kSplitWidth) return [word];
  for (final b in _goodBreaks) {
    if (b.replaceAll('-', '') == word) return b.split('-');
  }
  final spaces = [
    for (var i = 1; i < word.length - 1; i++)
      if (word[i] == ' ') i,
  ];
  final places = spaces.isNotEmpty
      ? spaces
      : [for (var i = 1; i < word.length; i++) i];
  List<String> cut(int i) => [word.substring(0, i).trim(), word.substring(i).trim()];
  double widest(int i) {
    final [a, b] = cut(i);
    final wa = wordWidth(a), wb = wordWidth(b);
    return wa > wb ? wa : wb;
  }
  return cut(places.reduce((a, b) => widest(b) < widest(a) ? b : a));
}

Path parseStroke(String data) {
  final path = Path();
  for (final m in RegExp(r'([MLC])([^MLC]*)').allMatches(data)) {
    final v = m[2]!.trim().split(RegExp(r'[\s,]+')).map(double.parse).toList();
    switch (m[1]) {
      case 'M':
        path.moveTo(v[0], v[1]);
      case 'L':
        path.lineTo(v[0], v[1]);
      case 'C':
        path.cubicTo(v[0], v[1], v[2], v[3], v[4], v[5]);
    }
  }
  return path;
}

/// Evenly spaced dots along a stroke, including both ends. A stroke with no
/// length (the dot of an i) gives a single dot.
List<Offset> sampleStroke(String data, {double spacing = 11}) {
  final dots = <Offset>[];
  for (final metric in parseStroke(data).computeMetrics()) {
    if (metric.length < 1) continue;
    final steps = (metric.length / spacing).round().clamp(1, 1000);
    for (var i = 0; i <= steps; i++) {
      dots.add(metric.getTangentForOffset(metric.length * i / steps)!.position);
    }
  }
  if (dots.isEmpty) {
    final v = RegExp(r'M\s*([-\d.]+)[\s,]+([-\d.]+)').firstMatch(data)!;
    dots.add(Offset(double.parse(v[1]!), double.parse(v[2]!)));
  }
  return dots;
}
