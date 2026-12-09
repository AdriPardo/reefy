import 'package:reefy/rules/round_result.dart';

/// What a challenge compares against a [RoundResult].
///
/// One evaluator handles every entry. New goals are new rows, not new classes.
enum ChallengeKind {
  score,
  combo,
  cleanSorts,
  objectsSorted,
  scoreWithin,
  scoreWithMistakes,
  gamesPlayed,
  perfectSorts,
  bombsDodged,
  fevers,
  surviveSeconds,
}

class ChallengeDefinition {
  const ChallengeDefinition({
    required this.id,
    required this.title,
    required this.kind,
    required this.target,
    required this.rewardCoins,
    this.withinSeconds,
    this.maxMistakes,
  });

  final String id;
  final String title;
  final ChallengeKind kind;
  final int target;
  final int rewardCoins;
  final double? withinSeconds;
  final int? maxMistakes;
}

/// One-round goals, sized for skilled play: the top ones take real mastery.
/// Ids carry the target, so an old, easier goal never counts for a new one.
const List<ChallengeDefinition> challengeCatalog = <ChallengeDefinition>[
  ChallengeDefinition(
    id: 'score.2000',
    title: 'Reach 2000 points',
    kind: ChallengeKind.score,
    target: 2000,
    rewardCoins: 20,
  ),
  ChallengeDefinition(
    id: 'score.5000',
    title: 'Reach 5000 points',
    kind: ChallengeKind.score,
    target: 5000,
    rewardCoins: 40,
  ),
  ChallengeDefinition(
    id: 'score.10000',
    title: 'Reach 10000 points',
    kind: ChallengeKind.score,
    target: 10000,
    rewardCoins: 70,
  ),
  ChallengeDefinition(
    id: 'score.20000',
    title: 'Reach 20000 points',
    kind: ChallengeKind.score,
    target: 20000,
    rewardCoins: 120,
  ),
  ChallengeDefinition(
    id: 'score.40000',
    title: 'Reach 40000 points',
    kind: ChallengeKind.score,
    target: 40000,
    rewardCoins: 200,
  ),
  ChallengeDefinition(
    id: 'score.75000',
    title: 'Reach 75000 points',
    kind: ChallengeKind.score,
    target: 75000,
    rewardCoins: 300,
  ),
  ChallengeDefinition(
    id: 'score.120000',
    title: 'Reach 120000 points',
    kind: ChallengeKind.score,
    target: 120000,
    rewardCoins: 450,
  ),
  ChallengeDefinition(
    id: 'combo.25',
    title: 'Reach a combo of 25',
    kind: ChallengeKind.combo,
    target: 25,
    rewardCoins: 30,
  ),
  ChallengeDefinition(
    id: 'combo.50',
    title: 'Reach a combo of 50',
    kind: ChallengeKind.combo,
    target: 50,
    rewardCoins: 60,
  ),
  ChallengeDefinition(
    id: 'combo.100',
    title: 'Reach a combo of 100',
    kind: ChallengeKind.combo,
    target: 100,
    rewardCoins: 120,
  ),
  ChallengeDefinition(
    id: 'combo.200',
    title: 'Reach a combo of 200',
    kind: ChallengeKind.combo,
    target: 200,
    rewardCoins: 220,
  ),
  ChallengeDefinition(
    id: 'combo.350',
    title: 'Reach a combo of 350',
    kind: ChallengeKind.combo,
    target: 350,
    rewardCoins: 400,
  ),
  ChallengeDefinition(
    id: 'clean.30',
    title: 'Sort 30 with no mistakes',
    kind: ChallengeKind.cleanSorts,
    target: 30,
    rewardCoins: 30,
  ),
  ChallengeDefinition(
    id: 'clean.75',
    title: 'Sort 75 with no mistakes',
    kind: ChallengeKind.cleanSorts,
    target: 75,
    rewardCoins: 80,
  ),
  ChallengeDefinition(
    id: 'clean.150',
    title: 'Sort 150 with no mistakes',
    kind: ChallengeKind.cleanSorts,
    target: 150,
    rewardCoins: 160,
  ),
  ChallengeDefinition(
    id: 'clean.300',
    title: 'Sort 300 with no mistakes',
    kind: ChallengeKind.cleanSorts,
    target: 300,
    rewardCoins: 320,
  ),
  ChallengeDefinition(
    id: 'objects.100',
    title: 'Sort 100 objects in one round',
    kind: ChallengeKind.objectsSorted,
    target: 100,
    rewardCoins: 25,
  ),
  ChallengeDefinition(
    id: 'objects.200',
    title: 'Sort 200 objects in one round',
    kind: ChallengeKind.objectsSorted,
    target: 200,
    rewardCoins: 50,
  ),
  ChallengeDefinition(
    id: 'objects.350',
    title: 'Sort 350 objects in one round',
    kind: ChallengeKind.objectsSorted,
    target: 350,
    rewardCoins: 100,
  ),
  ChallengeDefinition(
    id: 'objects.500',
    title: 'Sort 500 objects in one round',
    kind: ChallengeKind.objectsSorted,
    target: 500,
    rewardCoins: 180,
  ),
  ChallengeDefinition(
    id: 'objects.800',
    title: 'Sort 800 objects in one round',
    kind: ChallengeKind.objectsSorted,
    target: 800,
    rewardCoins: 350,
  ),
  ChallengeDefinition(
    id: 'timed.3000',
    title: 'Score 3000 within 60 seconds',
    kind: ChallengeKind.scoreWithin,
    target: 3000,
    withinSeconds: 60,
    rewardCoins: 50,
  ),
  ChallengeDefinition(
    id: 'timed.8000',
    title: 'Score 8000 within 120 seconds',
    kind: ChallengeKind.scoreWithin,
    target: 8000,
    withinSeconds: 120,
    rewardCoins: 120,
  ),
  ChallengeDefinition(
    id: 'timed.20000',
    title: 'Score 20000 within 180 seconds',
    kind: ChallengeKind.scoreWithin,
    target: 20000,
    withinSeconds: 180,
    rewardCoins: 250,
  ),
  ChallengeDefinition(
    id: 'careful.5000',
    title: 'Score 5000 with at most 1 mistake',
    kind: ChallengeKind.scoreWithMistakes,
    target: 5000,
    maxMistakes: 1,
    rewardCoins: 80,
  ),
  ChallengeDefinition(
    id: 'careful.10000',
    title: 'Score 10000 with no mistakes',
    kind: ChallengeKind.scoreWithMistakes,
    target: 10000,
    maxMistakes: 0,
    rewardCoins: 250,
  ),
  ChallengeDefinition(
    id: 'games.1',
    title: 'Finish a round',
    kind: ChallengeKind.gamesPlayed,
    target: 1,
    rewardCoins: 10,
  ),
  ChallengeDefinition(
    id: 'games.25',
    title: 'Finish 25 rounds',
    kind: ChallengeKind.gamesPlayed,
    target: 25,
    rewardCoins: 60,
  ),
  ChallengeDefinition(
    id: 'games.100',
    title: 'Finish 100 rounds',
    kind: ChallengeKind.gamesPlayed,
    target: 100,
    rewardCoins: 200,
  ),
  ChallengeDefinition(
    id: 'games.300',
    title: 'Finish 300 rounds',
    kind: ChallengeKind.gamesPlayed,
    target: 300,
    rewardCoins: 450,
  ),
  ChallengeDefinition(
    id: 'perfect.50',
    title: 'Make 50 perfect sorts in one round',
    kind: ChallengeKind.perfectSorts,
    target: 50,
    rewardCoins: 40,
  ),
  ChallengeDefinition(
    id: 'perfect.150',
    title: 'Make 150 perfect sorts in one round',
    kind: ChallengeKind.perfectSorts,
    target: 150,
    rewardCoins: 120,
  ),
  ChallengeDefinition(
    id: 'perfect.300',
    title: 'Make 300 perfect sorts in one round',
    kind: ChallengeKind.perfectSorts,
    target: 300,
    rewardCoins: 250,
  ),
  ChallengeDefinition(
    id: 'bombs.5',
    title: 'Let 5 bombs pass in one round',
    kind: ChallengeKind.bombsDodged,
    target: 5,
    rewardCoins: 40,
  ),
  ChallengeDefinition(
    id: 'bombs.12',
    title: 'Let 12 bombs pass in one round',
    kind: ChallengeKind.bombsDodged,
    target: 12,
    rewardCoins: 100,
  ),
  ChallengeDefinition(
    id: 'bombs.25',
    title: 'Let 25 bombs pass in one round',
    kind: ChallengeKind.bombsDodged,
    target: 25,
    rewardCoins: 220,
  ),
  ChallengeDefinition(
    id: 'fever.3',
    title: 'Reach fever 3 times in one round',
    kind: ChallengeKind.fevers,
    target: 3,
    rewardCoins: 40,
  ),
  ChallengeDefinition(
    id: 'fever.8',
    title: 'Reach fever 8 times in one round',
    kind: ChallengeKind.fevers,
    target: 8,
    rewardCoins: 120,
  ),
  ChallengeDefinition(
    id: 'fever.15',
    title: 'Reach fever 15 times in one round',
    kind: ChallengeKind.fevers,
    target: 15,
    rewardCoins: 250,
  ),
  ChallengeDefinition(
    id: 'survive.60',
    title: 'Reach the second belt',
    kind: ChallengeKind.surviveSeconds,
    target: 60,
    rewardCoins: 25,
  ),
  ChallengeDefinition(
    id: 'survive.150',
    title: 'Reach the fifth color',
    kind: ChallengeKind.surviveSeconds,
    target: 150,
    rewardCoins: 60,
  ),
  ChallengeDefinition(
    id: 'survive.240',
    title: 'Last 4 minutes in one round',
    kind: ChallengeKind.surviveSeconds,
    target: 240,
    rewardCoins: 150,
  ),
  ChallengeDefinition(
    id: 'survive.360',
    title: 'Last 6 minutes in one round',
    kind: ChallengeKind.surviveSeconds,
    target: 360,
    rewardCoins: 300,
  ),
];

ChallengeDefinition? challengeById(String id) {
  for (final ChallengeDefinition challenge in challengeCatalog) {
    if (challenge.id == id) {
      return challenge;
    }
  }
  return null;
}

bool challengeMet(
  ChallengeDefinition challenge,
  RoundResult result, {
  required int totalGames,
}) {
  return switch (challenge.kind) {
    ChallengeKind.score => result.score >= challenge.target,
    ChallengeKind.combo => result.bestCombo >= challenge.target,
    ChallengeKind.cleanSorts => result.bestCleanStreak >= challenge.target,
    ChallengeKind.objectsSorted => result.objectsSorted >= challenge.target,
    ChallengeKind.scoreWithin => result.reachedScoreWithin(
      challenge.target,
      challenge.withinSeconds ?? 0,
    ),
    ChallengeKind.scoreWithMistakes =>
      result.score >= challenge.target &&
          result.mistakes <= (challenge.maxMistakes ?? 0),
    ChallengeKind.gamesPlayed => totalGames >= challenge.target,
    ChallengeKind.perfectSorts => result.perfectSorts >= challenge.target,
    ChallengeKind.bombsDodged => result.bombsDodged >= challenge.target,
    ChallengeKind.fevers => result.feversReached >= challenge.target,
    ChallengeKind.surviveSeconds => result.durationSeconds >= challenge.target,
  };
}

/// Ids in [challengeCatalog] order that are newly met and not in [already].
List<String> newlyCompletedChallenges({
  required RoundResult result,
  required int totalGames,
  required Iterable<String> already,
}) {
  final Set<String> done = Set<String>.of(already);
  final List<String> fresh = <String>[];
  for (final ChallengeDefinition challenge in challengeCatalog) {
    if (done.contains(challenge.id)) {
      continue;
    }
    if (challengeMet(challenge, result, totalGames: totalGames)) {
      fresh.add(challenge.id);
    }
  }
  return fresh;
}
