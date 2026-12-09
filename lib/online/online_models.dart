import 'package:reefy/online/calendar.dart';

/// League tiers, lowest first. Must match DIVISIONS in
/// backend/functions/src/rules/leagues.ts.
enum Division { bronze, silver, gold, sapphire, ruby, diamond }

Division divisionFrom(Object? value) {
  if (value is int && value >= 0 && value < Division.values.length) {
    return Division.values[value];
  }
  return Division.bronze;
}

/// One row of a board or a league group.
class BoardEntry {
  const BoardEntry({
    required this.uid,
    required this.name,
    required this.score,
    required this.rank,
    this.isMe = false,
  });

  final String uid;
  final String name;
  final int score;

  /// 1-based. Zero when unknown.
  final int rank;
  final bool isMe;
}

/// A board's top rows and where the player stands on it.
class BoardView {
  const BoardView({required this.kind, required this.top, this.me});

  final BoardKind kind;
  final List<BoardEntry> top;

  /// Null when the player has no score on this board yet.
  final BoardEntry? me;
}

/// The player's group in this week's league.
class LeagueView {
  const LeagueView({
    required this.division,
    required this.members,
    required this.weekEndsAt,
    required this.promoteCount,
    required this.demoteCount,
  });

  final Division division;

  /// Ranked by points. Empty until the first round of the week.
  final List<BoardEntry> members;
  final DateTime weekEndsAt;
  final int promoteCount;
  final int demoteCount;

  bool get joined => members.any((BoardEntry e) => e.isMe);

  /// Same rules as promotedCount and demotedCount on the server.
  static int promotedFor(int size, Division division) {
    if (division == Division.values.last || size < 2) {
      return 0;
    }
    final int count = size ~/ 5;
    return count < 1 ? 1 : count;
  }

  static int demotedFor(int size, Division division) {
    if (division == Division.bronze || size < 10) {
      return 0;
    }
    return size ~/ 6;
  }
}

enum LeagueOutcome { up, stay, down }

/// A finished week waiting to be claimed.
class LeagueResult {
  const LeagueResult({
    required this.week,
    required this.rank,
    required this.groupSize,
    required this.division,
    required this.nextDivision,
    required this.outcome,
    required this.rewardCoins,
  });

  final String week;
  final int rank;
  final int groupSize;
  final Division division;
  final Division nextDivision;
  final LeagueOutcome outcome;
  final int rewardCoins;
}

enum AccountProvider { anonymous, google, apple }

/// Who the game is signed in as.
class AccountInfo {
  const AccountInfo({
    required this.uid,
    required this.name,
    required this.providers,
    this.email,
  });

  final String uid;
  final String name;
  final Set<AccountProvider> providers;
  final String? email;

  /// True once the progress is tied to Google or Apple and survives a
  /// reinstall or a new phone.
  bool get linked =>
      providers.contains(AccountProvider.google) ||
      providers.contains(AccountProvider.apple);
}

/// What a finished round did online.
class SubmitOutcome {
  const SubmitOutcome({required this.accepted, this.reason, this.leaguePoints});

  final bool accepted;
  final String? reason;
  final int? leaguePoints;
}

enum OnlineStatus { off, connecting, ready, failed }

/// Result of signing in with Google or Apple.
enum LinkOutcome {
  /// This device's progress now belongs to the account.
  linked,

  /// The account already had progress. The game switched to it, and the
  /// player may need to pick which progress to keep.
  switched,
  cancelled,
  failed,
}
