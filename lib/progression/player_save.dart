import 'dart:convert';

import 'package:reefy/core/product_info.dart';
import 'package:reefy/progression/cosmetics.dart';

/// Answer to the first-launch question about anonymous usage statistics.
enum AnalyticsConsent {
  unasked,
  granted,
  denied;

  /// Unknown or missing values read as [unasked], so the question shows again.
  static AnalyticsConsent parse(Object? raw) {
    for (final AnalyticsConsent value in values) {
      if (value.name == raw) {
        return value;
      }
    }
    return unasked;
  }
}

/// Whether the player joined leagues and rankings.
///
/// Separate from [AnalyticsConsent]. Nothing is sent to Auth, App Check,
/// Firestore, or Functions while this is [unasked] or [denied].
enum RankingsConsent {
  unasked,
  granted,
  denied;

  static RankingsConsent parse(Object? raw) {
    for (final RankingsConsent value in values) {
      if (value.name == raw) {
        return value;
      }
    }
    return unasked;
  }
}

/// Whether the player wants reminders and league news on this phone.
///
/// [granted] means the player said yes in the game. The phone's own setting
/// can still block them; the game then simply shows nothing.
enum NotificationsConsent {
  unasked,
  granted,
  denied;

  static NotificationsConsent parse(Object? raw) {
    for (final NotificationsConsent value in values) {
      if (value.name == raw) {
        return value;
      }
    }
    return unasked;
  }
}

/// Versioned local profile.
///
/// Version 1 stored the original field set. Version 2 adds audio levels, the
/// first-run hint, booster charges, the daily index, and the container and
/// background selections. Version 3 adds experience, the daily streak, daily
/// missions, the daily run, haptics, and the best combo. Version 4 adds
/// lifetime stats, achievement tiers, the player title, weekly missions, and
/// the daily shop deal. Missing fields migrate to defaults.
///
/// [adsRemoved] is set when the store confirms or restores the remove-ads
/// product. Ads read it; the purchase service writes it.
class PlayerSave {
  const PlayerSave({
    required this.saveVersion,
    required this.coins,
    required this.bestScore,
    required this.totalGames,
    required this.totalPoints,
    required this.unlockedCosmetics,
    required this.completedChallenges,
    required this.selectedTheme,
    required this.selectedObjectSkin,
    required this.selectedContainer,
    required this.selectedBackground,
    required this.adsRemoved,
    required this.lastDailyRewardDate,
    required this.dailyRewardIndex,
    required this.musicVolume,
    required this.effectsVolume,
    required this.hintSeen,
    required this.secondChanceCharges,
    required this.slowMotionCharges,
    this.xp = 0,
    this.dailyStreak = 0,
    this.missionsDate,
    this.missionProgress = const <int>[],
    this.missionClaimed = const <bool>[],
    this.dailyRunDate,
    this.dailyRunBest = 0,
    this.hapticsOn = true,
    this.bestCombo = 0,
    this.levelRewardsClaimed = 1,
    this.analyticsConsent = AnalyticsConsent.unasked,
    this.rankingsConsent = RankingsConsent.unasked,
    this.rankingsEverOn = false,
    this.skillRating = 0,
    this.comfortSpeed = 0,
    this.toughRounds = 0,
    this.hotRounds = 0,
    this.seenTips = const <String>[],
    this.stats = const <String, int>{},
    this.achievementTiers = const <String, int>{},
    this.selectedTitle = CosmeticIds.titleRookie,
    this.weeklyDate,
    this.weeklyProgress = const <int>[],
    this.weeklyClaimed = const <bool>[],
    this.dealDate,
    this.leagueInviteDate,
    this.notificationsConsent = NotificationsConsent.unasked,
    this.notificationAskDate,
    this.notificationAsks = 0,
    this.ownedProducts = const <String>[],
    this.grantedPurchases = const <String>[],
    this.migrated = false,
  });

  const PlayerSave.initial()
    : saveVersion = ProductInfo.saveVersion,
      coins = 0,
      bestScore = 0,
      totalGames = 0,
      totalPoints = 0,
      unlockedCosmetics = defaultUnlockedCosmetics,
      completedChallenges = const <String>[],
      selectedTheme = CosmeticIds.themeInk,
      selectedObjectSkin = CosmeticIds.skinClassic,
      selectedContainer = CosmeticIds.containerClassic,
      selectedBackground = CosmeticIds.backgroundInk,
      adsRemoved = false,
      lastDailyRewardDate = null,
      dailyRewardIndex = 0,
      musicVolume = 0.7,
      effectsVolume = 1,
      hintSeen = false,
      secondChanceCharges = 1,
      slowMotionCharges = 1,
      xp = 0,
      dailyStreak = 0,
      missionsDate = null,
      missionProgress = const <int>[],
      missionClaimed = const <bool>[],
      dailyRunDate = null,
      dailyRunBest = 0,
      hapticsOn = true,
      bestCombo = 0,
      levelRewardsClaimed = 1,
      analyticsConsent = AnalyticsConsent.unasked,
      rankingsConsent = RankingsConsent.unasked,
      rankingsEverOn = false,
      skillRating = 0,
      comfortSpeed = 0,
      toughRounds = 0,
      hotRounds = 0,
      seenTips = const <String>[],
      stats = const <String, int>{},
      achievementTiers = const <String, int>{},
      selectedTitle = CosmeticIds.titleRookie,
      weeklyDate = null,
      weeklyProgress = const <int>[],
      weeklyClaimed = const <bool>[],
      dealDate = null,
      leagueInviteDate = null,
      notificationsConsent = NotificationsConsent.unasked,
      notificationAskDate = null,
      notificationAsks = 0,
      ownedProducts = const <String>[],
      grantedPurchases = const <String>[],
      migrated = false;

  final int saveVersion;
  final int coins;
  final int bestScore;
  final int totalGames;
  final int totalPoints;
  final List<String> unlockedCosmetics;
  final List<String> completedChallenges;
  final String selectedTheme;
  final String selectedObjectSkin;
  final String selectedContainer;
  final String selectedBackground;
  final bool adsRemoved;
  final String? lastDailyRewardDate;
  final int dailyRewardIndex;
  final double musicVolume;
  final double effectsVolume;
  final bool hintSeen;
  final int secondChanceCharges;
  final int slowMotionCharges;

  /// Lifetime experience. The player level is derived from it.
  final int xp;

  /// Consecutive local days with a claimed daily reward, ending on
  /// [lastDailyRewardDate].
  final int dailyStreak;

  /// Local date the three daily missions belong to, and their state.
  final String? missionsDate;
  final List<int> missionProgress;
  final List<bool> missionClaimed;

  /// Local date and best score of the daily run.
  final String? dailyRunDate;
  final int dailyRunBest;

  final bool hapticsOn;
  final int bestCombo;

  /// Highest level whose reward has been granted. Level 1 has none.
  final int levelRewardsClaimed;

  /// Whether the player allowed anonymous usage statistics. Nothing is sent
  /// while this is [AnalyticsConsent.unasked] or [AnalyticsConsent.denied].
  final AnalyticsConsent analyticsConsent;

  /// Whether the player joined leagues and rankings. Online calls stay off
  /// until this is [RankingsConsent.granted].
  final RankingsConsent rankingsConsent;

  /// True after the player has joined once, so leaving can offer to delete
  /// the data that was already sent.
  final bool rankingsEverOn;

  /// Typical seconds of difficulty schedule this player reaches in an endless
  /// round (a moving average). 0 before the first round.
  final double skillRating;

  /// Typical top belt speed this player reaches in an endless round, as a
  /// multiple of the opening speed (a moving average). 0 before the first
  /// round. The next round can start near it.
  final double comfortSpeed;

  /// Endless rounds in a row that ended well below [skillRating].
  final int toughRounds;

  /// Endless rounds in a row that went well past [skillRating].
  final int hotRounds;

  /// In-round explanations already shown once, such as `kind_bomb` or
  /// `belts`. Each one shows only the first time.
  final List<String> seenTips;

  /// Lifetime counters keyed by `LifetimeStat.name` (sorted, perfects, ...).
  final Map<String, int> stats;

  /// Achievement id to the highest tier already paid out.
  final Map<String, int> achievementTiers;

  /// Title look shown next to the level on the menu.
  final String selectedTitle;

  /// Monday (local date) the weekly missions belong to, and their state.
  final String? weeklyDate;
  final List<int> weeklyProgress;
  final List<bool> weeklyClaimed;

  /// Local date the daily shop deal was bought, so it sells once a day.
  final String? dealDate;

  /// Local date the results screen last invited the player to the leagues.
  final String? leagueInviteDate;

  /// The player's answer about notifications. A phone's choice: a cloud
  /// profile never overrides it.
  final NotificationsConsent notificationsConsent;

  /// Local date the results screen last offered notifications.
  final String? notificationAskDate;

  /// How many times the results screen has offered notifications.
  final int notificationAsks;

  /// Store products that are bought once and kept, such as remove-ads or the
  /// starter pack. A restore from the store adds to this list.
  final List<String> ownedProducts;

  /// Store transaction ids already paid into this save, newest last, so a
  /// purchase the store reports twice is granted once.
  final List<String> grantedPurchases;

  /// True when [decode] lifted an older [saveVersion]. Not written to disk.
  final bool migrated;

  bool owns(String id) => unlockedCosmetics.contains(id);

  PlayerSave copyWith({
    int? coins,
    int? bestScore,
    int? totalGames,
    int? totalPoints,
    List<String>? unlockedCosmetics,
    List<String>? completedChallenges,
    String? selectedTheme,
    String? selectedObjectSkin,
    String? selectedContainer,
    String? selectedBackground,
    bool? adsRemoved,
    String? lastDailyRewardDate,
    bool clearDailyRewardDate = false,
    int? dailyRewardIndex,
    double? musicVolume,
    double? effectsVolume,
    bool? hintSeen,
    int? secondChanceCharges,
    int? slowMotionCharges,
    int? xp,
    int? dailyStreak,
    String? missionsDate,
    List<int>? missionProgress,
    List<bool>? missionClaimed,
    String? dailyRunDate,
    int? dailyRunBest,
    bool? hapticsOn,
    int? bestCombo,
    int? levelRewardsClaimed,
    AnalyticsConsent? analyticsConsent,
    RankingsConsent? rankingsConsent,
    bool? rankingsEverOn,
    double? skillRating,
    double? comfortSpeed,
    int? toughRounds,
    int? hotRounds,
    List<String>? seenTips,
    Map<String, int>? stats,
    Map<String, int>? achievementTiers,
    String? selectedTitle,
    String? weeklyDate,
    List<int>? weeklyProgress,
    List<bool>? weeklyClaimed,
    String? dealDate,
    String? leagueInviteDate,
    NotificationsConsent? notificationsConsent,
    String? notificationAskDate,
    int? notificationAsks,
    List<String>? ownedProducts,
    List<String>? grantedPurchases,
  }) {
    return PlayerSave(
      saveVersion: ProductInfo.saveVersion,
      coins: coins ?? this.coins,
      bestScore: bestScore ?? this.bestScore,
      totalGames: totalGames ?? this.totalGames,
      totalPoints: totalPoints ?? this.totalPoints,
      unlockedCosmetics: unlockedCosmetics ?? this.unlockedCosmetics,
      completedChallenges: completedChallenges ?? this.completedChallenges,
      selectedTheme: selectedTheme ?? this.selectedTheme,
      selectedObjectSkin: selectedObjectSkin ?? this.selectedObjectSkin,
      selectedContainer: selectedContainer ?? this.selectedContainer,
      selectedBackground: selectedBackground ?? this.selectedBackground,
      adsRemoved: adsRemoved ?? this.adsRemoved,
      lastDailyRewardDate: clearDailyRewardDate
          ? null
          : (lastDailyRewardDate ?? this.lastDailyRewardDate),
      dailyRewardIndex: dailyRewardIndex ?? this.dailyRewardIndex,
      musicVolume: musicVolume ?? this.musicVolume,
      effectsVolume: effectsVolume ?? this.effectsVolume,
      hintSeen: hintSeen ?? this.hintSeen,
      secondChanceCharges: secondChanceCharges ?? this.secondChanceCharges,
      slowMotionCharges: slowMotionCharges ?? this.slowMotionCharges,
      xp: xp ?? this.xp,
      dailyStreak: dailyStreak ?? this.dailyStreak,
      missionsDate: missionsDate ?? this.missionsDate,
      missionProgress: missionProgress ?? this.missionProgress,
      missionClaimed: missionClaimed ?? this.missionClaimed,
      dailyRunDate: dailyRunDate ?? this.dailyRunDate,
      dailyRunBest: dailyRunBest ?? this.dailyRunBest,
      hapticsOn: hapticsOn ?? this.hapticsOn,
      bestCombo: bestCombo ?? this.bestCombo,
      levelRewardsClaimed: levelRewardsClaimed ?? this.levelRewardsClaimed,
      analyticsConsent: analyticsConsent ?? this.analyticsConsent,
      rankingsConsent: rankingsConsent ?? this.rankingsConsent,
      rankingsEverOn: rankingsEverOn ?? this.rankingsEverOn,
      skillRating: skillRating ?? this.skillRating,
      comfortSpeed: comfortSpeed ?? this.comfortSpeed,
      toughRounds: toughRounds ?? this.toughRounds,
      hotRounds: hotRounds ?? this.hotRounds,
      seenTips: seenTips ?? this.seenTips,
      stats: stats ?? this.stats,
      achievementTiers: achievementTiers ?? this.achievementTiers,
      selectedTitle: selectedTitle ?? this.selectedTitle,
      weeklyDate: weeklyDate ?? this.weeklyDate,
      weeklyProgress: weeklyProgress ?? this.weeklyProgress,
      weeklyClaimed: weeklyClaimed ?? this.weeklyClaimed,
      dealDate: dealDate ?? this.dealDate,
      leagueInviteDate: leagueInviteDate ?? this.leagueInviteDate,
      notificationsConsent: notificationsConsent ?? this.notificationsConsent,
      notificationAskDate: notificationAskDate ?? this.notificationAskDate,
      notificationAsks: notificationAsks ?? this.notificationAsks,
      ownedProducts: ownedProducts ?? this.ownedProducts,
      grantedPurchases: grantedPurchases ?? this.grantedPurchases,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'saveVersion': saveVersion,
      'coins': coins,
      'bestScore': bestScore,
      'totalGames': totalGames,
      'totalPoints': totalPoints,
      'unlockedCosmetics': unlockedCosmetics,
      'completedChallenges': completedChallenges,
      'selectedTheme': selectedTheme,
      'selectedObjectSkin': selectedObjectSkin,
      'selectedContainer': selectedContainer,
      'selectedBackground': selectedBackground,
      'adsRemoved': adsRemoved,
      'lastDailyRewardDate': lastDailyRewardDate,
      'dailyRewardIndex': dailyRewardIndex,
      'musicVolume': musicVolume,
      'effectsVolume': effectsVolume,
      'hintSeen': hintSeen,
      'secondChanceCharges': secondChanceCharges,
      'slowMotionCharges': slowMotionCharges,
      'xp': xp,
      'dailyStreak': dailyStreak,
      'missionsDate': missionsDate,
      'missionProgress': missionProgress,
      'missionClaimed': missionClaimed,
      'dailyRunDate': dailyRunDate,
      'dailyRunBest': dailyRunBest,
      'hapticsOn': hapticsOn,
      'bestCombo': bestCombo,
      'levelRewardsClaimed': levelRewardsClaimed,
      'analyticsConsent': analyticsConsent.name,
      'rankingsConsent': rankingsConsent.name,
      'rankingsEverOn': rankingsEverOn,
      'skillRating': skillRating,
      'comfortSpeed': comfortSpeed,
      'toughRounds': toughRounds,
      'hotRounds': hotRounds,
      'seenTips': seenTips,
      'stats': stats,
      'achievementTiers': achievementTiers,
      'selectedTitle': selectedTitle,
      'weeklyDate': weeklyDate,
      'weeklyProgress': weeklyProgress,
      'weeklyClaimed': weeklyClaimed,
      'dealDate': dealDate,
      'leagueInviteDate': leagueInviteDate,
      'notificationsConsent': notificationsConsent.name,
      'notificationAskDate': notificationAskDate,
      'notificationAsks': notificationAsks,
      'ownedProducts': ownedProducts,
      'grantedPurchases': grantedPurchases,
    };
  }

  String encode() => jsonEncode(toJson());

  static PlayerSave decode(String raw) {
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      rethrow;
    }
    if (decoded is! Map) {
      throw const FormatException('save root must be an object');
    }
    return fromJson(Map<String, Object?>.from(decoded));
  }

  static PlayerSave fromJson(Map<String, Object?> json) {
    if (!json.containsKey('saveVersion') || json['saveVersion'] is! int) {
      throw const FormatException('saveVersion');
    }
    final int version = json['saveVersion']! as int;
    if (version > ProductInfo.saveVersion) {
      throw FormatException('saveVersion $version is newer than this build');
    }
    final bool migrated = version < ProductInfo.saveVersion;
    final List<String> unlocked = _unionUnlocked(
      _stringList(json, 'unlockedCosmetics'),
    );
    return PlayerSave(
      saveVersion: ProductInfo.saveVersion,
      coins: _nonNegativeInt(json, 'coins'),
      bestScore: _nonNegativeInt(json, 'bestScore'),
      totalGames: _nonNegativeInt(json, 'totalGames'),
      totalPoints: _nonNegativeInt(json, 'totalPoints'),
      unlockedCosmetics: unlocked,
      completedChallenges: _stringList(json, 'completedChallenges'),
      selectedTheme: _ownedSelection(
        json['selectedTheme'],
        unlocked,
        CosmeticIds.themeInk,
        CosmeticSlot.theme,
      ),
      selectedObjectSkin: _ownedSelection(
        json['selectedObjectSkin'],
        unlocked,
        CosmeticIds.skinClassic,
        CosmeticSlot.objectSkin,
      ),
      selectedContainer: _ownedSelection(
        json['selectedContainer'],
        unlocked,
        CosmeticIds.containerClassic,
        CosmeticSlot.container,
      ),
      selectedBackground: _ownedSelection(
        json['selectedBackground'],
        unlocked,
        CosmeticIds.backgroundInk,
        CosmeticSlot.background,
      ),
      adsRemoved: _bool(json, 'adsRemoved'),
      lastDailyRewardDate: _date(json['lastDailyRewardDate']),
      dailyRewardIndex: _nonNegativeInt(json, 'dailyRewardIndex'),
      musicVolume: _volume(json, 'musicVolume', fallback: 0.7),
      effectsVolume: _volume(json, 'effectsVolume', fallback: 1),
      hintSeen: _bool(json, 'hintSeen'),
      secondChanceCharges: _nonNegativeInt(
        json,
        'secondChanceCharges',
        fallback: 1,
      ),
      slowMotionCharges: _nonNegativeInt(
        json,
        'slowMotionCharges',
        fallback: 1,
      ),
      xp: _nonNegativeInt(json, 'xp'),
      dailyStreak: _nonNegativeInt(json, 'dailyStreak'),
      missionsDate: _optionalDate(json['missionsDate'], 'missionsDate'),
      missionProgress: _intList(json, 'missionProgress'),
      missionClaimed: _boolList(json, 'missionClaimed'),
      dailyRunDate: _optionalDate(json['dailyRunDate'], 'dailyRunDate'),
      dailyRunBest: _nonNegativeInt(json, 'dailyRunBest'),
      hapticsOn: !json.containsKey('hapticsOn') || json['hapticsOn'] == null
          ? true
          : _bool(json, 'hapticsOn'),
      bestCombo: _nonNegativeInt(json, 'bestCombo'),
      levelRewardsClaimed: _nonNegativeInt(
        json,
        'levelRewardsClaimed',
        fallback: 1,
      ),
      analyticsConsent: AnalyticsConsent.parse(json['analyticsConsent']),
      rankingsConsent: RankingsConsent.parse(json['rankingsConsent']),
      rankingsEverOn: json['rankingsEverOn'] == true,
      skillRating: _nonNegativeDouble(json, 'skillRating'),
      comfortSpeed: _nonNegativeDouble(json, 'comfortSpeed'),
      toughRounds: _nonNegativeInt(json, 'toughRounds'),
      hotRounds: _nonNegativeInt(json, 'hotRounds'),
      seenTips: _stringList(json, 'seenTips'),
      stats: _intMap(json, 'stats'),
      achievementTiers: _intMap(json, 'achievementTiers'),
      selectedTitle: _ownedSelection(
        json['selectedTitle'],
        unlocked,
        CosmeticIds.titleRookie,
        CosmeticSlot.title,
      ),
      weeklyDate: _optionalDate(json['weeklyDate'], 'weeklyDate'),
      weeklyProgress: _intList(json, 'weeklyProgress'),
      weeklyClaimed: _boolList(json, 'weeklyClaimed'),
      dealDate: _optionalDate(json['dealDate'], 'dealDate'),
      leagueInviteDate: _optionalDate(
        json['leagueInviteDate'],
        'leagueInviteDate',
      ),
      notificationsConsent: NotificationsConsent.parse(
        json['notificationsConsent'],
      ),
      notificationAskDate: _optionalDate(
        json['notificationAskDate'],
        'notificationAskDate',
      ),
      notificationAsks: _nonNegativeInt(json, 'notificationAsks'),
      ownedProducts: _stringList(json, 'ownedProducts'),
      grantedPurchases: _stringList(json, 'grantedPurchases'),
      migrated: migrated,
    );
  }
}

List<String> _unionUnlocked(List<String> parsed) {
  final List<String> unlocked = List<String>.of(defaultUnlockedCosmetics);
  for (final String id in parsed) {
    if (!unlocked.contains(id)) {
      unlocked.add(id);
    }
  }
  return List<String>.unmodifiable(unlocked);
}

String _ownedSelection(
  Object? raw,
  List<String> unlocked,
  String fallback,
  CosmeticSlot slot,
) {
  if (raw is! String) {
    return fallback;
  }
  final Cosmetic? cosmetic = cosmeticById(raw);
  if (cosmetic == null || cosmetic.slot != slot || !unlocked.contains(raw)) {
    return fallback;
  }
  return raw;
}

int _nonNegativeInt(Map<String, Object?> json, String key, {int fallback = 0}) {
  if (!json.containsKey(key) || json[key] == null) {
    return fallback;
  }
  final Object? value = json[key];
  if (value is! int) {
    throw FormatException(key);
  }
  return value < 0 ? 0 : value;
}

bool _bool(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) {
    return false;
  }
  final Object? value = json[key];
  if (value is! bool) {
    throw FormatException(key);
  }
  return value;
}

double _nonNegativeDouble(Map<String, Object?> json, String key) {
  final Object? value = json[key];
  if (value == null) {
    return 0;
  }
  if (value is! num) {
    throw FormatException(key);
  }
  final double parsed = value.toDouble();
  return parsed.isFinite && parsed > 0 ? parsed : 0;
}

double _volume(
  Map<String, Object?> json,
  String key, {
  required double fallback,
}) {
  if (!json.containsKey(key) || json[key] == null) {
    return fallback;
  }
  final Object? value = json[key];
  if (value is! num) {
    throw FormatException(key);
  }
  final double volume = value.toDouble();
  if (volume < 0) {
    return 0;
  }
  if (volume > 1) {
    return 1;
  }
  return volume;
}

String? _date(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is! String || value.length != 10) {
    throw const FormatException('lastDailyRewardDate');
  }
  return value;
}

String? _optionalDate(Object? value, String key) {
  if (value == null) {
    return null;
  }
  if (value is! String || value.length != 10) {
    throw FormatException(key);
  }
  return value;
}

List<int> _intList(Map<String, Object?> json, String key) {
  final Object? value = json[key];
  if (value == null) {
    return const <int>[];
  }
  if (value is! List) {
    throw FormatException(key);
  }
  return List<int>.unmodifiable(<int>[
    for (final Object? entry in value)
      if (entry is int) (entry < 0 ? 0 : entry) else throw FormatException(key),
  ]);
}

List<bool> _boolList(Map<String, Object?> json, String key) {
  final Object? value = json[key];
  if (value == null) {
    return const <bool>[];
  }
  if (value is! List) {
    throw FormatException(key);
  }
  return List<bool>.unmodifiable(<bool>[
    for (final Object? entry in value)
      if (entry is bool) entry else throw FormatException(key),
  ]);
}

Map<String, int> _intMap(Map<String, Object?> json, String key) {
  final Object? value = json[key];
  if (value == null) {
    return const <String, int>{};
  }
  if (value is! Map) {
    throw FormatException(key);
  }
  final Map<String, int> parsed = <String, int>{};
  for (final MapEntry<Object?, Object?> entry in value.entries) {
    final Object? k = entry.key;
    final Object? v = entry.value;
    if (k is! String || v is! int) {
      throw FormatException(key);
    }
    parsed[k] = v < 0 ? 0 : v;
  }
  return Map<String, int>.unmodifiable(parsed);
}

List<String> _stringList(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) {
    return const <String>[];
  }
  final Object? value = json[key];
  if (value is! List) {
    throw FormatException(key);
  }
  final List<String> items = <String>[];
  for (final Object? entry in value) {
    if (entry is! String) {
      throw FormatException(key);
    }
    items.add(entry);
  }
  return List<String>.unmodifiable(items);
}
