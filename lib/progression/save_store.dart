import 'dart:convert';
import 'dart:io';

import 'package:reefy/progression/player_save.dart';

/// Bytes of the primary save and its backup. Implementations must not delete
/// a backup while replacing a corrupt primary.
abstract interface class SaveStore {
  Future<String?> readPrimary();

  Future<String?> readBackup();

  /// Writes [contents] as the primary file.
  ///
  /// When the current primary is valid JSON with a `saveVersion`, it is copied
  /// to the backup first. A corrupt primary is not copied over a good backup.
  Future<void> write(String contents);

  /// Replaces the primary file and leaves the backup untouched.
  Future<void> restorePrimary(String contents);
}

class MemorySaveStore implements SaveStore {
  String? primary;
  String? backup;

  @override
  Future<String?> readPrimary() async => primary;

  @override
  Future<String?> readBackup() async => backup;

  @override
  Future<void> write(String contents) async {
    if (primary != null && _isSaveDocument(primary!)) {
      backup = primary;
    }
    primary = contents;
  }

  @override
  Future<void> restorePrimary(String contents) async {
    primary = contents;
  }
}

class FileSaveStore implements SaveStore {
  FileSaveStore(this.directory);

  final Directory directory;

  File get primary => File('${directory.path}/player_save.json');

  File get backup => File('${directory.path}/player_save.json.bak');

  @override
  Future<String?> readPrimary() => _readIfExists(primary);

  @override
  Future<String?> readBackup() => _readIfExists(backup);

  @override
  Future<void> write(String contents) async {
    if (await primary.exists()) {
      final String previous = await primary.readAsString();
      if (_isSaveDocument(previous)) {
        await backup.writeAsString(previous, flush: true);
      }
    }
    await _replace(primary, contents);
  }

  @override
  Future<void> restorePrimary(String contents) async {
    await _replace(primary, contents);
  }

  Future<String?> _readIfExists(File file) async {
    if (!await file.exists()) {
      return null;
    }
    return file.readAsString();
  }

  Future<void> _replace(File file, String contents) async {
    final File temp = File('${file.path}.tmp');
    await temp.writeAsString(contents, flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    await temp.rename(file.path);
  }
}

/// True when [raw] is a JSON object that at least names a save version.
///
/// Used to decide whether the current primary may replace the backup. A
/// corrupt payload returns false and the previous backup stays.
bool _isSaveDocument(String raw) {
  try {
    final Object? decoded = jsonDecode(raw);
    return decoded is Map && decoded['saveVersion'] is int;
  } on FormatException {
    return false;
  }
}

/// Loads a profile without destroying a good backup.
class SaveRepository {
  SaveRepository(this.store);

  final SaveStore store;

  Future<PlayerSave> load() async {
    final String? primary = await store.readPrimary();
    if (primary != null) {
      try {
        final PlayerSave save = PlayerSave.decode(primary);
        if (save.migrated) {
          await store.write(save.encode());
        }
        return save;
      } on FormatException {
        // Leave the corrupt primary in place until a good write replaces it.
      }
    }
    final String? backup = await store.readBackup();
    if (backup != null) {
      try {
        final PlayerSave save = PlayerSave.decode(backup);
        await store.restorePrimary(save.encode());
        return save;
      } on FormatException {
        // Both copies are unusable. Fall through to defaults.
      }
    }
    return const PlayerSave.initial();
  }

  Future<void> save(PlayerSave save) {
    return store.write(save.encode());
  }
}
