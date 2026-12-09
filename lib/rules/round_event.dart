/// What the latest resolved action was. Ignored presses do not change it.
///
/// [dodged] is a bomb that left the belt untouched. [bomb] is a tapped bomb.
enum RoundEvent { none, correct, wrong, miss, gameOver, dodged, bomb }

/// Something new the difficulty schedule just added to the round.
enum RoundUnlock { none, color, lane, wave, kind, swap }
