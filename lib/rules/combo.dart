/// One combo length and the score multiplier that starts there.
///
/// A streak of [streak] or more uses [multiplier] until a higher milestone
/// applies. Add another entry to the list to add another step. The round does
/// not special-case 5, 10, or 20.
class ComboMilestone {
  const ComboMilestone({required this.streak, required this.multiplier})
    : assert(streak > 0, 'streak must be positive'),
      assert(multiplier > 0, 'multiplier must be positive');

  final int streak;
  final int multiplier;
}

/// Maps a consecutive-correct count onto a score multiplier.
class ComboTable {
  const ComboTable(this.milestones);

  final List<ComboMilestone> milestones;

  /// Multiplier for [combo] correct sorts in a row. One when nothing matches.
  int multiplierFor(int combo) {
    var multiplier = 1;
    for (final ComboMilestone milestone in milestones) {
      if (combo >= milestone.streak && milestone.multiplier > multiplier) {
        multiplier = milestone.multiplier;
      }
    }
    return multiplier;
  }

  /// True when [combo] lands exactly on a configured milestone.
  bool isMilestone(int combo) {
    for (final ComboMilestone milestone in milestones) {
      if (milestone.streak == combo) {
        return true;
      }
    }
    return false;
  }
}

/// Initial ladder: 5 → x2, 10 → x3, 20 → x4.
const List<ComboMilestone> defaultComboMilestones = <ComboMilestone>[
  ComboMilestone(streak: 5, multiplier: 2),
  ComboMilestone(streak: 10, multiplier: 3),
  ComboMilestone(streak: 20, multiplier: 4),
];

const ComboTable defaultComboTable = ComboTable(defaultComboMilestones);
