/// Spawn clock. The opening object is placed by the round itself.
///
/// After that, spawns come due at [interval], then again after each gap.
/// [retarget] changes the gap when a difficulty step says so. Time already
/// waited still counts toward the new gap.
class SpawnSchedule {
  SpawnSchedule({required double interval})
    : interval = interval,
      nextDue = interval;

  double interval;
  double elapsed = 0;
  double nextDue;

  void reset({double? interval}) {
    if (interval != null) {
      this.interval = interval;
    }
    elapsed = 0;
    nextDue = this.interval;
  }

  /// Changes the gap between spawns without discarding time already waited.
  void retarget(double nextInterval) {
    if (nextInterval <= 0 || nextInterval == interval) {
      return;
    }
    nextDue = nextDue - interval + nextInterval;
    interval = nextInterval;
    if (nextDue < elapsed) {
      nextDue = elapsed;
    }
  }

  /// How many spawns fall due after moving the clock forward by [dt] seconds.
  int advance(double dt) {
    if (dt <= 0 || interval <= 0) {
      return 0;
    }
    elapsed += dt;
    var count = 0;
    while (elapsed >= nextDue) {
      count += 1;
      nextDue += interval;
      if (count > 10000) {
        break;
      }
    }
    return count;
  }
}
