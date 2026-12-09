/// Cosmetic identifiers. Presentation code maps these to colors and shapes.
abstract final class CosmeticIds {
  static const String themeInk = 'theme.ink';
  static const String themeTide = 'theme.tide';
  static const String themeEmber = 'theme.ember';
  static const String themeNoir = 'theme.noir';
  static const String themeLagoon = 'theme.lagoon';
  static const String themeSolar = 'theme.solar';
  static const String themeCandy = 'theme.candy';
  static const String themeNeon = 'theme.neon';
  static const String skinClassic = 'skin.classic';
  static const String skinRound = 'skin.round';
  static const String skinDiamond = 'skin.diamond';
  static const String skinHexagon = 'skin.hexagon';
  static const String skinStar = 'skin.star';
  static const String containerClassic = 'container.classic';
  static const String containerSlim = 'container.slim';
  static const String backgroundInk = 'background.ink';
  static const String backgroundStripe = 'background.stripe';
  static const String backgroundDots = 'background.dots';
  static const String themeForest = 'theme.forest';
  static const String themeAurora = 'theme.aurora';
  static const String themeRoyal = 'theme.royal';
  static const String themeSakura = 'theme.sakura';
  static const String themeGlacier = 'theme.glacier';
  static const String themeVolcano = 'theme.volcano';
  static const String themeGalaxy = 'theme.galaxy';
  static const String titleRookie = 'title.rookie';
  static const String titleOperator = 'title.operator';
  static const String titleForeman = 'title.foreman';
  static const String titleChief = 'title.chief';
  static const String titleSorter = 'title.sorter';
  static const String titleBeltLegend = 'title.belt_legend';
  static const String titlePerfectionist = 'title.perfectionist';
  static const String titleFever = 'title.fever';
  static const String titleDefuser = 'title.defuser';
  static const String titleVeteran = 'title.veteran';
  static const String titleDutiful = 'title.dutiful';
  static const String titleDailyFan = 'title.daily_fan';
  static const String titleLoyal = 'title.loyal';
  static const String titleCollector = 'title.collector';
  static const String titleComboMaster = 'title.combo_master';
  static const String titleRecord = 'title.record';
  static const String titleTycoon = 'title.tycoon';
  static const String themeMint = 'theme.mint';
  static const String themeSunset = 'theme.sunset';
  static const String themeOcean = 'theme.ocean';
  static const String themeMidnight = 'theme.midnight';
  static const String themeCyber = 'theme.cyber';
  static const String themeGold = 'theme.gold';
  static const String titleNightOwl = 'title.night_owl';
  static const String titleFan = 'title.fan';
  static const String titleBigBoss = 'title.big_boss';
  static const String themeObsidian = 'theme.obsidian';
  static const String themePrism = 'theme.prism';
}

/// Where a look goes. [title] is a player title shown on the menu; it never
/// reaches the playfield.
enum CosmeticSlot { theme, objectSkin, container, background, title }

/// One shop or store item. [coinPrice] is null when the store catalog owns it.
class Cosmetic {
  const Cosmetic({
    required this.id,
    required this.slot,
    required this.name,
    required this.detail,
    this.coinPrice,
    this.ownedByDefault = false,
    this.unlockLevel,
    this.achievementId,
    this.achievementTier,
  });

  final String id;
  final CosmeticSlot slot;
  final String name;
  final String detail;
  final int? coinPrice;
  final bool ownedByDefault;

  /// Player level that grants this look for free, or null.
  final int? unlockLevel;

  /// Achievement (and its 1-based tier) that grants this look, or null.
  final String? achievementId;
  final int? achievementTier;

  bool get soldForCoins => coinPrice != null;
}

/// Starter looks, coin unlocks, level rewards, and achievement titles.
const List<Cosmetic> cosmeticCatalog = <Cosmetic>[
  Cosmetic(
    id: CosmeticIds.themeInk,
    slot: CosmeticSlot.theme,
    name: 'Ink',
    detail: 'The original dark field.',
    ownedByDefault: true,
  ),
  Cosmetic(
    id: CosmeticIds.themeTide,
    slot: CosmeticSlot.theme,
    name: 'Tide',
    detail: 'A cooler field. Sorting colors stay the same.',
    coinPrice: 250,
  ),
  Cosmetic(
    id: CosmeticIds.themeEmber,
    slot: CosmeticSlot.theme,
    name: 'Ember',
    detail: 'A warmer field. Sorting colors stay the same.',
    coinPrice: 350,
  ),
  Cosmetic(
    id: CosmeticIds.themeNoir,
    slot: CosmeticSlot.theme,
    name: 'Noir',
    detail: 'Level reward.',
    unlockLevel: 3,
  ),
  Cosmetic(
    id: CosmeticIds.themeLagoon,
    slot: CosmeticSlot.theme,
    name: 'Lagoon',
    detail: 'Level reward.',
    unlockLevel: 6,
  ),
  Cosmetic(
    id: CosmeticIds.themeSolar,
    slot: CosmeticSlot.theme,
    name: 'Solar',
    detail: 'Level reward.',
    unlockLevel: 10,
  ),
  Cosmetic(
    id: CosmeticIds.themeCandy,
    slot: CosmeticSlot.theme,
    name: 'Candy',
    detail: 'A sweet purple field.',
    coinPrice: 600,
  ),
  Cosmetic(
    id: CosmeticIds.themeNeon,
    slot: CosmeticSlot.theme,
    name: 'Neon',
    detail: 'Night field with glowing rails.',
    coinPrice: 900,
  ),
  Cosmetic(
    id: CosmeticIds.skinClassic,
    slot: CosmeticSlot.objectSkin,
    name: 'Classic',
    detail: 'Rounded blocks.',
    ownedByDefault: true,
  ),
  Cosmetic(
    id: CosmeticIds.skinRound,
    slot: CosmeticSlot.objectSkin,
    name: 'Round',
    detail: 'Circular objects.',
    coinPrice: 200,
  ),
  Cosmetic(
    id: CosmeticIds.skinDiamond,
    slot: CosmeticSlot.objectSkin,
    name: 'Diamond',
    detail: 'Diamond objects.',
    coinPrice: 300,
  ),
  Cosmetic(
    id: CosmeticIds.skinHexagon,
    slot: CosmeticSlot.objectSkin,
    name: 'Hexagon',
    detail: 'Six-sided objects.',
    coinPrice: 450,
  ),
  Cosmetic(
    id: CosmeticIds.skinStar,
    slot: CosmeticSlot.objectSkin,
    name: 'Star',
    detail: 'Star-shaped objects.',
    unlockLevel: 8,
  ),
  Cosmetic(
    id: CosmeticIds.containerClassic,
    slot: CosmeticSlot.container,
    name: 'Open bin',
    detail: 'The original containers.',
    ownedByDefault: true,
  ),
  Cosmetic(
    id: CosmeticIds.containerSlim,
    slot: CosmeticSlot.container,
    name: 'Slim bin',
    detail: 'A thinner rim. The hit target does not change.',
    coinPrice: 200,
  ),
  Cosmetic(
    id: CosmeticIds.backgroundInk,
    slot: CosmeticSlot.background,
    name: 'Plain',
    detail: 'A quiet belt.',
    ownedByDefault: true,
  ),
  Cosmetic(
    id: CosmeticIds.backgroundStripe,
    slot: CosmeticSlot.background,
    name: 'Stripes',
    detail: 'Extra belt stripes.',
    coinPrice: 150,
  ),
  Cosmetic(
    id: CosmeticIds.backgroundDots,
    slot: CosmeticSlot.background,
    name: 'Dots',
    detail: 'A dotted belt.',
    coinPrice: 150,
  ),
  Cosmetic(
    id: CosmeticIds.themeForest,
    slot: CosmeticSlot.theme,
    name: 'Forest',
    detail: 'Level reward. Deep green woods.',
    unlockLevel: 12,
  ),
  Cosmetic(
    id: CosmeticIds.themeAurora,
    slot: CosmeticSlot.theme,
    name: 'Aurora',
    detail: 'Level reward. Northern lights.',
    unlockLevel: 20,
  ),
  Cosmetic(
    id: CosmeticIds.themeRoyal,
    slot: CosmeticSlot.theme,
    name: 'Royal',
    detail: 'Level reward. Navy and gold.',
    unlockLevel: 30,
  ),
  Cosmetic(
    id: CosmeticIds.themeSakura,
    slot: CosmeticSlot.theme,
    name: 'Sakura',
    detail: 'Cherry blossom pink.',
    coinPrice: 1500,
  ),
  Cosmetic(
    id: CosmeticIds.themeGlacier,
    slot: CosmeticSlot.theme,
    name: 'Glacier',
    detail: 'Ice blue with frosted rails.',
    coinPrice: 2000,
  ),
  Cosmetic(
    id: CosmeticIds.themeVolcano,
    slot: CosmeticSlot.theme,
    name: 'Volcano',
    detail: 'Basalt belts and lava rails.',
    coinPrice: 3000,
  ),
  Cosmetic(
    id: CosmeticIds.themeGalaxy,
    slot: CosmeticSlot.theme,
    name: 'Galaxy',
    detail: 'A belt across the stars.',
    coinPrice: 5000,
  ),
  Cosmetic(
    id: CosmeticIds.titleRookie,
    slot: CosmeticSlot.title,
    name: 'Rookie',
    detail: 'Everyone starts here.',
    ownedByDefault: true,
  ),
  Cosmetic(
    id: CosmeticIds.titleOperator,
    slot: CosmeticSlot.title,
    name: 'Operator',
    detail: 'Reach level 5.',
    unlockLevel: 5,
  ),
  Cosmetic(
    id: CosmeticIds.titleForeman,
    slot: CosmeticSlot.title,
    name: 'Foreman',
    detail: 'Reach level 15.',
    unlockLevel: 15,
  ),
  Cosmetic(
    id: CosmeticIds.titleChief,
    slot: CosmeticSlot.title,
    name: 'Plant chief',
    detail: 'Reach level 25.',
    unlockLevel: 25,
  ),
  Cosmetic(
    id: CosmeticIds.titleSorter,
    slot: CosmeticSlot.title,
    name: 'Sorter',
    detail: 'Achievement: Sorting machine III.',
    achievementId: 'sorted',
    achievementTier: 3,
  ),
  Cosmetic(
    id: CosmeticIds.titleBeltLegend,
    slot: CosmeticSlot.title,
    name: 'Belt legend',
    detail: 'Achievement: Sorting machine V.',
    achievementId: 'sorted',
    achievementTier: 5,
  ),
  Cosmetic(
    id: CosmeticIds.titlePerfectionist,
    slot: CosmeticSlot.title,
    name: 'Perfectionist',
    detail: 'Achievement: Perfectionist IV.',
    achievementId: 'perfects',
    achievementTier: 4,
  ),
  Cosmetic(
    id: CosmeticIds.titleFever,
    slot: CosmeticSlot.title,
    name: 'Fever pitch',
    detail: 'Achievement: On fire IV.',
    achievementId: 'fevers',
    achievementTier: 4,
  ),
  Cosmetic(
    id: CosmeticIds.titleDefuser,
    slot: CosmeticSlot.title,
    name: 'Bomb squad',
    detail: 'Achievement: Bomb squad III.',
    achievementId: 'bombs',
    achievementTier: 3,
  ),
  Cosmetic(
    id: CosmeticIds.titleVeteran,
    slot: CosmeticSlot.title,
    name: 'Veteran',
    detail: 'Achievement: Veteran IV.',
    achievementId: 'rounds',
    achievementTier: 4,
  ),
  Cosmetic(
    id: CosmeticIds.titleDutiful,
    slot: CosmeticSlot.title,
    name: 'Dutiful',
    detail: 'Achievement: Mission control III.',
    achievementId: 'missions',
    achievementTier: 3,
  ),
  Cosmetic(
    id: CosmeticIds.titleDailyFan,
    slot: CosmeticSlot.title,
    name: 'Daily regular',
    detail: 'Achievement: Daily regular III.',
    achievementId: 'daily_runs',
    achievementTier: 3,
  ),
  Cosmetic(
    id: CosmeticIds.titleLoyal,
    slot: CosmeticSlot.title,
    name: 'Loyal',
    detail: 'Achievement: Loyal IV.',
    achievementId: 'streak',
    achievementTier: 4,
  ),
  Cosmetic(
    id: CosmeticIds.titleCollector,
    slot: CosmeticSlot.title,
    name: 'Collector',
    detail: 'Achievement: Collector IV.',
    achievementId: 'looks',
    achievementTier: 4,
  ),
  Cosmetic(
    id: CosmeticIds.titleComboMaster,
    slot: CosmeticSlot.title,
    name: 'Combo master',
    detail: 'Achievement: Combo master IV.',
    achievementId: 'combo',
    achievementTier: 4,
  ),
  Cosmetic(
    id: CosmeticIds.titleRecord,
    slot: CosmeticSlot.title,
    name: 'Living record',
    detail: 'Achievement: High scorer V.',
    achievementId: 'score',
    achievementTier: 5,
  ),
  Cosmetic(
    id: CosmeticIds.titleTycoon,
    slot: CosmeticSlot.title,
    name: 'Tycoon',
    detail: 'For players with coins to spare.',
    coinPrice: 10000,
  ),
  Cosmetic(
    id: CosmeticIds.themeMint,
    slot: CosmeticSlot.theme,
    name: 'Mint',
    detail: 'Fresh mint with white rails.',
    coinPrice: 800,
  ),
  Cosmetic(
    id: CosmeticIds.themeSunset,
    slot: CosmeticSlot.theme,
    name: 'Sunset',
    detail: 'Orange dusk over the belts.',
    coinPrice: 1200,
  ),
  Cosmetic(
    id: CosmeticIds.themeOcean,
    slot: CosmeticSlot.theme,
    name: 'Ocean',
    detail: 'Deep sea blues.',
    coinPrice: 1800,
  ),
  Cosmetic(
    id: CosmeticIds.themeMidnight,
    slot: CosmeticSlot.theme,
    name: 'Midnight',
    detail: 'Almost black, with silver rails.',
    coinPrice: 2500,
  ),
  Cosmetic(
    id: CosmeticIds.themeCyber,
    slot: CosmeticSlot.theme,
    name: 'Cyber',
    detail: 'Magenta grid, cyan rails.',
    coinPrice: 4000,
  ),
  Cosmetic(
    id: CosmeticIds.themeGold,
    slot: CosmeticSlot.theme,
    name: 'Gold',
    detail: 'Solid gold. For the very patient.',
    coinPrice: 8000,
  ),
  Cosmetic(
    id: CosmeticIds.titleFan,
    slot: CosmeticSlot.title,
    name: 'Belt fan',
    detail: 'A title for coins.',
    coinPrice: 400,
  ),
  Cosmetic(
    id: CosmeticIds.titleNightOwl,
    slot: CosmeticSlot.title,
    name: 'Night owl',
    detail: 'A title for coins.',
    coinPrice: 1500,
  ),
  Cosmetic(
    id: CosmeticIds.titleBigBoss,
    slot: CosmeticSlot.title,
    name: 'Big boss',
    detail: 'A title for coins.',
    coinPrice: 4000,
  ),
  Cosmetic(
    id: CosmeticIds.themeObsidian,
    slot: CosmeticSlot.theme,
    name: 'Obsidian',
    detail: 'Exclusive. Black glass with violet rails.',
    achievementId: 'perfects',
    achievementTier: 5,
  ),
  Cosmetic(
    id: CosmeticIds.themePrism,
    slot: CosmeticSlot.theme,
    name: 'Prism',
    detail: 'Exclusive. Rainbow rails.',
    achievementId: 'combo',
    achievementTier: 5,
  ),
];

const List<String> defaultUnlockedCosmetics = <String>[
  CosmeticIds.themeInk,
  CosmeticIds.skinClassic,
  CosmeticIds.containerClassic,
  CosmeticIds.backgroundInk,
  CosmeticIds.titleRookie,
];

Cosmetic? cosmeticById(String id) {
  for (final Cosmetic cosmetic in cosmeticCatalog) {
    if (cosmetic.id == id) {
      return cosmetic;
    }
  }
  return null;
}
