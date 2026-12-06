// 서버 없는 체험판: 서버(Java)의 SplittableRandom 대신 쓰는 시드 난수.
// 웹(자바스크립트)에서는 64비트 정수 곱셈이 정확하지 않아서 32비트 연산만 쓴다.
// 같은 시드면 항상 같은 순서의 수가 나온다(원래 서버와 숫자 자체는 다르지만 규칙은 같다).
import 'dart:math' as math;

const _mask = 0xffffffff;

/// 두 32비트 수의 곱 하위 32비트(자바스크립트 Math.imul과 같음).
int imul(int a, int b) {
  a &= _mask;
  b &= _mask;
  final ah = (a >> 16) & 0xffff, al = a & 0xffff;
  final bh = (b >> 16) & 0xffff, bl = b & 0xffff;
  return (al * bl + ((((ah * bl + al * bh) & 0xffff) * 0x10000) & _mask)) & _mask;
}

/// 문자열 → 32비트 해시(FNV-1a).
int hash32(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = imul(h, 0x01000193);
  }
  return h & _mask;
}

/// 자바 String.hashCode와 같은 값(부호 있는 32비트).
int javaHash(String s) {
  var h = 0;
  for (final c in s.codeUnits) {
    h = (imul(31, h) + c) & _mask;
  }
  return h >= 0x80000000 ? h - 0x100000000 : h;
}

int floorMod(int a, int n) => ((a % n) + n) % n;

class Rng {
  int _a, _b, _c, _d;
  double? _spare;

  Rng._(this._a, this._b, this._c, this._d) {
    for (var i = 0; i < 12; i++) _next();
  }

  factory Rng.seeded(int seed) {
    var s = seed & _mask;
    int split() {
      s = (s + 0x9e3779b9) & _mask;
      var z = s;
      z = imul(z ^ (z >> 16), 0x85ebca6b);
      z = imul(z ^ (z >> 13), 0xc2b2ae35);
      return (z ^ (z >> 16)) & _mask;
    }

    return Rng._(split(), split(), split(), split());
  }

  /// 서버 SeasonEngine.rng(seed, 용도, 시즌 번호)와 같은 역할.
  factory Rng.purpose(int seed, String purpose, int seasonNo) => Rng.seeded(hash32('$seed|$purpose|$seasonNo'));

  /// 시드 없는 난수(서버 SecureRandom 자리).
  factory Rng.secure() {
    final r = math.Random.secure();
    int w() => r.nextInt(0x10000) * 0x10000 + r.nextInt(0x10000);
    return Rng._(w(), w(), w(), w() | 1);
  }

  // sfc32
  int _next() {
    final t = (((_a + _b) & _mask) + _d) & _mask;
    _d = (_d + 1) & _mask;
    _a = _b ^ (_b >> 9);
    _b = (_c + ((_c << 3) & _mask)) & _mask;
    _c = ((_c << 21) & _mask) | (_c >> 11);
    _c = (_c + t) & _mask;
    return t;
  }

  double nextDouble() => _next() / 4294967296.0;

  int nextInt(int bound) => (nextDouble() * bound).floor();

  /// 0 이상 2^32 미만(서버 nextLong 자리: 시드 값으로만 쓴다).
  int nextSeed() => _next();

  bool nextBool() => _next() & 1 == 1;

  double nextGaussian() {
    final s = _spare;
    if (s != null) {
      _spare = null;
      return s;
    }
    double u, v, q;
    do {
      u = nextDouble() * 2 - 1;
      v = nextDouble() * 2 - 1;
      q = u * u + v * v;
    } while (q >= 1 || q == 0);
    final m = math.sqrt(-2 * math.log(q) / q);
    _spare = v * m;
    return u * m;
  }

  void shuffle<T>(List<T> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
  }
}

/// 자바 Math.round(양수·음수 모두 floor(x + 0.5)).
int jround(double v) => (v + 0.5).floor();

double round1(double v) => jround(v * 10) / 10.0;
double round2(double v) => jround(v * 100) / 100.0;
double round3(double v) => jround(v * 1000) / 1000.0;

double clampD(double v, double lo, double hi) => v < lo ? lo : (v > hi ? hi : v);

/// "%,d" — 천 단위 쉼표.
String commas(int v) {
  final neg = v < 0;
  final s = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return neg ? '-$b' : b.toString();
}

String two(int v) => v.toString().padLeft(2, '0');
