/// Deterministic xorshift32 generator.
///
/// `dart:math`'s `Random(seed)` does not promise the same sequence across
/// platforms or SDK versions, and the daily puzzle, replays and the
/// simulation bot all need exactly that. Every operation here stays within
/// 32 bits, so the VM and JavaScript builds produce identical output.
class SeededRng {
  SeededRng(int seed) : _state = _initialState(seed) {
    for (var i = 0; i < 8; i++) {
      nextUint32();
    }
  }

  int _state;

  static const int _mask = 0xFFFFFFFF;

  static int _initialState(int seed) {
    final state = ((seed & _mask) ^ 0x9E3779B9) & _mask;
    return state == 0 ? 0x6D2B79F5 : state;
  }

  int nextUint32() {
    var x = _state;
    x = (x ^ (x << 13)) & _mask;
    x = (x ^ (x >> 17)) & _mask;
    x = (x ^ (x << 5)) & _mask;
    _state = x;
    return x;
  }

  /// Uniform-enough integer in `[0, max)`.
  int nextInt(int max) {
    if (max <= 0) {
      throw ArgumentError.value(max, 'max', 'must be positive');
    }
    return nextUint32() % max;
  }

  /// Double in `[0, 1)`.
  double nextDouble() => nextUint32() / 4294967296.0;

  void shuffle<T>(List<T> items) {
    for (var i = items.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = items[i];
      items[i] = items[j];
      items[j] = tmp;
    }
  }
}
