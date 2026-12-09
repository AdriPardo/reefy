import 'package:reefy/progression/player_save.dart';

/// The progress stored for a Google or Apple account.
class CloudSave {
  const CloudSave({
    required this.data,
    required this.xp,
    required this.coins,
    this.updatedAt,
  });

  /// The same JSON the game writes to the phone.
  final String data;
  final int xp;
  final int coins;
  final DateTime? updatedAt;

  /// Null when [data] is not a save this build can read.
  PlayerSave? decode() {
    try {
      return PlayerSave.decode(data);
    } on Object {
      return null;
    }
  }
}

enum SaveChoice {
  /// Keep this phone's progress and upload it.
  keepLocal,

  /// Replace this phone's progress with the account's.
  useCloud,

  /// They differ and both have progress. The player picks.
  ask,
}

/// Decides what to do when an account's progress meets this phone's.
SaveChoice chooseSave({required PlayerSave local, required CloudSave? cloud}) {
  if (cloud == null || cloud.decode() == null) {
    return SaveChoice.keepLocal;
  }
  if (local.xp == 0 && local.totalGames == 0) {
    return SaveChoice.useCloud;
  }
  if (cloud.xp == local.xp && cloud.coins == local.coins) {
    return SaveChoice.keepLocal;
  }
  return SaveChoice.ask;
}

/// Two saves the player must pick between.
class SaveConflict {
  const SaveConflict({required this.local, required this.cloud});

  final PlayerSave local;
  final PlayerSave cloud;
}
