/// Lets one pointer press classify at most once.
///
/// A second down for a pointer that is still held is ignored. Releasing the
/// pointer opens the next press immediately. This does not wait on animation.
class TapGuard {
  final Set<int> _held = <int>{};

  /// True when this down is the first for [pointerId] since it was released.
  bool accept(int pointerId) => _held.add(pointerId);

  void release(int pointerId) {
    _held.remove(pointerId);
  }

  void clear() {
    _held.clear();
  }
}
