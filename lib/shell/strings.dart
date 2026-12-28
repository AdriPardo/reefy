import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';

import 'package:reefy/notifications/reminder_plan.dart';
import 'package:reefy/online/online_models.dart';
import 'package:reefy/progression/achievements.dart';
import 'package:reefy/progression/challenges.dart';
import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/missions.dart';
import 'package:reefy/rules/object_color.dart';

/// Every player-facing string, in Spanish and English.
///
/// The device language picks the set. Anything that is not Spanish uses
/// English. Keep the two lists in step: each getter has both.
class Strings implements ReminderCopy {
  const Strings._(this.es);

  static const Strings english = Strings._(false);
  static const Strings spanish = Strings._(true);

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  static Strings of(BuildContext context) {
    final Locale? locale = Localizations.maybeLocaleOf(context);
    return forLocale(locale);
  }

  static Strings forLocale(Locale? locale) {
    return locale?.languageCode == 'es' ? spanish : english;
  }

  final bool es;

  String _t(String english, String spanish) => es ? spanish : english;

  // General.
  String get tagline => _t(
    'Eat. Grow. Dodge. One more dive.',
    'Come. Crece. Esquiva. Otra inmersión.',
  );
  String get back => _t('Back', 'Atrás');
  String get letsGo => _t("Let's go", '¡A jugar!');
  String get loading => _t('Loading', 'Cargando');
  String get play => _t('Play', 'Jugar');
  String get playAgain => _t('Play again', 'Otra vez');
  String get menu => _t('Menu', 'Menú');
  String get resume => _t('Resume', 'Seguir');
  String get pause => _t('Pause', 'Pausa');
  String get paused => _t('Paused', 'Pausa');
  String get beltFrozen => _t('The reef is still.', 'El arrecife está quieto.');
  String get quitWarning => _t(
    'Leaving ends this round. Your coins and progress are saved.',
    'Si sales, la partida termina. Tus monedas y tu progreso se guardan.',
  );
  String get settings => _t('Settings', 'Ajustes');
  String get shop => _t('Shop', 'Tienda');
  String notEnoughCoins(int missing) => _t(
    missing == 1 ? 'You need 1 more coin' : 'You need $missing more coins',
    missing == 1 ? 'Te falta 1 moneda' : 'Te faltan $missing monedas',
  );
  String get collection => _t('Looks', 'Estilos');
  String get challenges => _t('Challenges', 'Retos');
  String get missions => _t('Missions', 'Misiones');
  String get score => _t('Score', 'Plancton');
  String best(int value) => _t('Best $value', 'Récord $value');
  String get lives => _t('Lives', 'Vidas');
  String combo(int value) => _t('Combo $value', 'Combo $value');
  String levelLabel(int level) => _t('Level $level', 'Nivel $level');
  String xpLabel(int into, int need) =>
      _t('XP $into / $need', 'XP $into / $need');

  // Main menu.
  String get dailyReward => _t('Daily reward', 'Premio diario');
  String get claim => _t('Claim', 'Recoger');
  String get dailyClaimed =>
      _t('Daily reward claimed', 'Premio de hoy recogido');
  String day(int value) => _t('Day $value', 'Día $value');
  String streak(int days) => _t(
    days == 1 ? '1-day streak' : '$days-day streak',
    days == 1 ? 'Racha de 1 día' : 'Racha de $days días',
  );
  String get comeBackTomorrow => _t(
    'Come back tomorrow to keep your streak.',
    'Vuelve mañana para no perder la racha.',
  );
  String get boostersOnDay7 =>
      _t('Day 7 also gives boosters.', 'El día 7 también da potenciadores.');
  String missionsReady(int count) => _t(
    count == 1 ? '1 mission ready to claim' : '$count missions ready to claim',
    count == 1
        ? '1 misión lista para recoger'
        : '$count misiones listas para recoger',
  );
  String missionsLeft(int done, int total) =>
      _t('$done of $total done today', '$done de $total completadas hoy');
  String get dailyRun => _t('Daily run', 'Reto del día');
  String get dailyRunHint =>
      _t('Same reef for everyone today.', 'El mismo arrecife para todos hoy.');
  String dailyRunBest(int value) =>
      _t('Today’s best: $value', 'Tu mejor hoy: $value');

  // Gameplay.
  String get secondChance => _t('Extra life', 'Vida extra');
  String get slow => _t('Slow', 'Lento');
  String get tutorialTap => _t(
    'Drag to swim. Eat the fish smaller than you, dodge the big ones.',
    'Desliza para nadar. Cómete los peces más pequeños que tú y esquiva los grandes.',
  );
  String get tutorialPerfect => _t(
    'Tip: fish nearly your size are a BIG BITE. Keep the green ring full or you go hungry.',
    'Truco: los peces casi de tu tamaño son un BOCADO GRANDE. Mantén el anillo verde lleno o pasarás hambre.',
  );
  String get gotIt => _t('Got it', 'Entendido');
  String get perfect => _t('BIG BITE', 'BOCADO');
  String get fever => _t('FRENZY!', '¡FRENESÍ!');
  String get dodged => _t('DODGED', 'ESQUIVADA');
  String get grew => _t('YOU GREW!', '¡CRECES!');
  String get coinPlus => _t('+1 coin', '+1 moneda');
  String get feverOn =>
      _t('Frenzy: eat anything, x2', 'Frenesí: cómete todo, x2');
  String get slowOn => _t('Slow motion', 'Cámara lenta');
  String nextMultiplier(int combo, int target) =>
      _t('$combo/$target', '$combo/$target');

  String colorName(ObjectColor color) {
    return switch (color) {
      ObjectColor.red => _t('red', 'rojo'),
      ObjectColor.blue => _t('blue', 'azul'),
      ObjectColor.yellow => _t('yellow', 'amarillo'),
      ObjectColor.green => _t('green', 'verde'),
      ObjectColor.purple => _t('purple', 'morado'),
    };
  }

  String get splashNewColor => _t('NEW FISH!', '¡PEZ NUEVO!');
  String get splashNewBelt => _t('DEEPER!', '¡MÁS HONDO!');
  String get splashWave => _t('SHOALS!', '¡BANCOS DE PECES!');
  String get splashSwap => _t('CURRENTS!', '¡CORRIENTES!');
  String get swapTitle => _t('The sea pushes you', 'El mar te empuja');
  String get swapHint => _t(
    'When the arrows flash, a current is coming. It pushes you and every fish sideways for a few seconds.',
    'Cuando parpadean las flechas, llega una corriente. Te empuja a ti y a todos los peces de lado unos segundos.',
  );
  String get swapCue => _t('CURRENT!', '¡CORRIENTE!');
  String beltCount(int count) => _t('Depth $count', 'Profundidad $count');
  String waveCount(int count) =>
      _t('Up to ${count + 1} in a shoal', 'Hasta ${count + 1} en un banco');
  String get newBeltHint => _t(
    'Shoals of small fish swim together. Sweep through them for a big combo.',
    'Los peces pequeños llegan en bancos. Atraviésalos para un combo enorme.',
  );

  String kindTitle(ObjectKind kind) {
    return switch (kind) {
      ObjectKind.wild => _t('Golden fish', 'Pez dorado'),
      ObjectKind.bomb => _t('Jellyfish!', '¡Medusa!'),
      ObjectKind.chameleon => _t('Pufferfish', 'Pez globo'),
      ObjectKind.coin => _t('Pearl fish', 'Pez perla'),
      ObjectKind.normal => '',
    };
  }

  String kindBody(ObjectKind kind) {
    return switch (kind) {
      ObjectKind.wild => _t(
        'Always edible, whatever its size. Scores double.',
        'Te lo puedes comer siempre, sea del tamaño que sea. Puntúa doble.',
      ),
      ObjectKind.bomb => _t(
        'Never touch it, it stings. Let it drift past.',
        'No la toques nunca, pica. Déjala pasar.',
      ),
      ObjectKind.chameleon => _t(
        'Small at first. Halfway down it puffs up and gets too big to eat.',
        'Al principio es pequeño. A mitad de camino se hincha y ya no te lo puedes comer.',
      ),
      ObjectKind.coin => _t(
        'Eat it to keep its pearl: one coin.',
        'Cómetelo y te quedas su perla: una moneda.',
      ),
      ObjectKind.normal => '',
    };
  }

  // Results.
  String get gameOver => _t('Swim over', 'Fin de la partida');
  String livesLost({
    required int missed,
    required int wrong,
    required int bombs,
  }) {
    final List<String> parts = <String>[
      if (missed > 0) es ? '$missed por hambre' : '$missed to hunger',
      if (wrong > 0)
        es
            ? '$wrong ${wrong == 1 ? 'mordisco' : 'mordiscos'} de pez grande'
            : '$wrong big-fish ${wrong == 1 ? 'bite' : 'bites'}',
      if (bombs > 0)
        es
            ? '$bombs ${bombs == 1 ? 'picadura' : 'picaduras'} de medusa'
            : '$bombs jellyfish ${bombs == 1 ? 'sting' : 'stings'}',
    ];
    return _t('Lives lost: ', 'Vidas perdidas: ') + parts.join(' · ');
  }

  String get newBest => _t('NEW BEST!', '¡NUEVO RÉCORD!');
  String toBest(int points) => _t(
    'Only $points points from your best!',
    '¡Te faltaron $points puntos para tu récord!',
  );
  String get coinsEarned => _t('Coins', 'Monedas');
  String get xpEarned => _t('XP', 'XP');
  String levelUp(int level) => _t('Level $level!', '¡Nivel $level!');
  String get challengeDone => _t('Challenge complete', 'Reto completado');
  String get nextChallenge => _t('Next challenge', 'Siguiente reto');
  String get missionDone => _t('Mission complete', 'Misión completada');
  String get unlockedLook =>
      _t('New look unlocked', 'Nuevo aspecto desbloqueado');
  String get boostersAdded => _t('Boosters added', 'Potenciadores añadidos');
  String get continueLabel => _t('Continue', 'Continuar');
  String get doubleCoins =>
      _t('Double coins · watch ad', 'Doblar monedas · ver anuncio');

  // Ads.
  String get continueOfferTitle => _t('One more life?', '¿Una vida más?');
  String continueOfferBody(int score) => _t(
    'Watch a short video and keep going from $score points.',
    'Mira un vídeo corto y sigue desde $score puntos.',
  );
  String get continueWithAd =>
      _t('Continue · watch ad', 'Continuar · ver anuncio');
  String get adPrivacy => _t('Ad privacy', 'Privacidad de anuncios');
  String get adPrivacyBody => _t(
    'Change how ads may use your data.',
    'Cambia cómo pueden usar tus datos los anuncios.',
  );
  String get noThanks => _t('No, thanks', 'No, gracias');

  // Shop and collection.
  String get shopNote => _t(
    'Looks only. Nothing here changes score, speed, or lives.',
    'Solo aspecto. Nada cambia la puntuación, la velocidad ni las vidas.',
  );
  String buy(int price) => _t('Buy $price', 'Comprar $price');
  String get owned => _t('Owned', 'Tuyo');
  String get equip => _t('Use', 'Usar');
  String get selected => _t('Selected', 'En uso');
  String unlockAtLevel(int level) => _t('Level $level', 'Nivel $level');
  String get boosters => _t('Boosters', 'Potenciadores');
  String get themes => _t('Themes', 'Temas');
  String get skins => _t('Fish shapes', 'Peces');
  String get containers => _t('Your fish', 'Tu pez');
  String get backgrounds => _t('Reefs', 'Arrecifes');
  String youHave(int count) => _t('You have $count', 'Tienes $count');
  String get secondChanceDetail => _t(
    'Restores one life, once per round.',
    'Recupera una vida, una vez por partida.',
  );
  String get slowDetail =>
      _t('Slows the sea for a few seconds.', 'Frena el mar unos segundos.');
  String get store => _t('Store', 'Tienda de pago');
  String get storeOffers => _t('Special offers', 'Ofertas especiales');
  String get storeCoins => _t('Coin packs', 'Packs de monedas');
  String get removeAdsTitle => _t('Remove ads', 'Quitar anuncios');
  String get removeAdsDetail => _t(
    'No more ads between rounds. Bonus videos stay optional.',
    'Sin anuncios entre partidas. Los vídeos con premio siguen siendo opcionales.',
  );
  String get starterPackTitle => _t('Starter pack', 'Pack de inicio');
  String get boosterCrateTitle => _t('Booster crate', 'Caja de potenciadores');
  String get onceOnly => _t('Only once', 'Solo una vez');
  String coinsAmount(int coins) => _t('$coins coins', '$coins monedas');
  String livesAmount(int count) =>
      _t('$count extra lives', '$count vidas extra');
  String slowAmount(int count) =>
      _t('$count slow-motions', '$count cámaras lentas');
  String bonusPercent(int percent) =>
      _t('+$percent% free', '+$percent% gratis');
  String get bestValue => _t('Best value', 'Más popular');
  String get purchaseBought =>
      _t('Purchase complete. Enjoy!', '¡Compra completada! A disfrutar.');
  String get purchasePending => _t(
    'Payment pending. You will get it as soon as it is approved.',
    'Pago pendiente. Lo recibirás en cuanto se apruebe.',
  );
  String get purchaseFailed => _t(
    'The purchase did not go through. You were not charged.',
    'La compra no se ha completado. No se te ha cobrado nada.',
  );
  String get purchasesRestored =>
      _t('Purchases restored', 'Compras restauradas');
  String get storeUnavailable => _t(
    'The store is not available right now.',
    'La tienda no está disponible ahora mismo.',
  );
  String get restorePurchases => _t('Restore purchases', 'Restaurar compras');
  String get adsRemovedNote =>
      _t('Ads removed. Thank you!', 'Anuncios quitados. ¡Gracias!');

  String cosmeticDetail(Cosmetic cosmetic) {
    if (!es) {
      return cosmetic.detail;
    }
    return switch (cosmetic.id) {
      CosmeticIds.themeInk => 'El arrecife original.',
      CosmeticIds.themeTide => 'Un mar fresco.',
      CosmeticIds.themeEmber => 'Brasas cálidas.',
      CosmeticIds.themeNoir => 'Premio de nivel.',
      CosmeticIds.themeLagoon => 'Premio de nivel.',
      CosmeticIds.themeSolar => 'Premio de nivel.',
      CosmeticIds.themeCandy => 'Un campo dulce y morado.',
      CosmeticIds.themeNeon => 'Corales que brillan.',
      CosmeticIds.skinClassic => 'El pez de siempre.',
      CosmeticIds.skinRound => 'Peces globo redondos.',
      CosmeticIds.skinDiamond => 'Peces ángel.',
      CosmeticIds.skinHexagon => 'Peces cofre.',
      CosmeticIds.skinStar => 'Estrellas de mar.',
      CosmeticIds.containerClassic => 'Tu pez de siempre.',
      CosmeticIds.containerSlim => 'Silueta fina.',
      CosmeticIds.backgroundInk => 'Rocas tranquilas.',
      CosmeticIds.backgroundStripe => 'Algas que se mecen.',
      CosmeticIds.backgroundDots => 'Plancton a la deriva.',
      CosmeticIds.themeForest => 'Premio de nivel. Bosque profundo.',
      CosmeticIds.themeAurora => 'Premio de nivel. Luces del norte.',
      CosmeticIds.themeRoyal => 'Premio de nivel. Azul marino y oro.',
      CosmeticIds.themeSakura => 'Rosa de cerezo.',
      CosmeticIds.themeGlacier => 'Aguas heladas y corales escarchados.',
      CosmeticIds.themeVolcano => 'Fumarolas y coral de lava.',
      CosmeticIds.themeGalaxy => 'Un mar de estrellas.',
      CosmeticIds.themeMint => 'Agua menta y coral blanco.',
      CosmeticIds.themeSunset => 'Atardecer naranja sobre el agua.',
      CosmeticIds.themeOcean => 'Azules de mar profundo.',
      CosmeticIds.themeMidnight => 'Fondo abisal con coral plateado.',
      CosmeticIds.themeCyber => 'Agua magenta y coral cian.',
      CosmeticIds.themeGold => 'Oro macizo. Para los más pacientes.',
      CosmeticIds.themeObsidian => 'Exclusivo. Cristal negro y coral violeta.',
      CosmeticIds.themePrism => 'Exclusivo. Coral de arcoíris.',
      _ when cosmetic.slot == CosmeticSlot.title => unlockHint(cosmetic),
      _ => cosmetic.detail,
    };
  }

  // Achievements, titles, weekly missions, and the shop deal.
  String get achievements => _t('Achievements', 'Logros');
  String get roundChallenges => _t('Round challenges', 'Retos de partida');
  String get achievementsSubtitle => _t(
    'Lifetime goals in five tiers. Higher tiers give titles.',
    'Metas de por vida en cinco niveles. Los niveles altos dan títulos.',
  );
  String get achievementReady => _t('Achievement reached', 'Logro conseguido');
  String get maxed => _t('Complete', 'Completo');
  String get titles => _t('Titles', 'Títulos');
  String get newTitle => _t('New title', 'Título nuevo');
  String get exclusiveReward => _t('Exclusive look', 'Estilo exclusivo');
  String get locked => _t('Locked', 'Bloqueado');
  String get weeklyMissions => _t('This week', 'Esta semana');
  String get dailyMissions => _t('Today', 'Hoy');
  String weekDaysLeft(int days) => _t(
    days == 1 ? 'Last day' : '$days days left',
    days == 1 ? 'Último día' : 'Quedan $days días',
  );
  String get weeklyDone =>
      _t('Weekly mission complete', 'Misión semanal completada');
  String get dailyDeal => _t('Deal of the day', 'Oferta del día');
  String get dealGone => _t(
    'Deal bought. A new one tomorrow.',
    'Oferta comprada. Mañana hay otra.',
  );
  String dealOff(int percent) => _t('-$percent%', '-$percent %');
  String packOf(int count) => _t('Pack of $count', 'Pack de $count');
  String get premiumThemes => _t('Premium themes', 'Temas premium');

  String achievementName(AchievementDefinition a) {
    return switch (a.id) {
      'sorted' => _t('Big eater', 'Gran comilón'),
      'perfects' => _t('Big mouth', 'Bocazas'),
      'fevers' => _t('Frenzied', 'Frenético'),
      'bombs' => _t('Jelly dodger', 'Esquivamedusas'),
      'rounds' => _t('Veteran', 'Veterano'),
      'missions' => _t('Mission control', 'Control de misiones'),
      'daily_runs' => _t('Daily regular', 'Fiel al reto'),
      'streak' => _t('Loyal', 'Incondicional'),
      'looks' => _t('Collector', 'Coleccionista'),
      'score' => _t('High scorer', 'Récord tras récord'),
      'combo' => _t('Combo master', 'Maestro del combo'),
      'coins' => _t('Saver', 'Ahorrador'),
      _ => a.id,
    };
  }

  String achievementGoal(AchievementDefinition a, int n) {
    return switch (a.stat) {
      LifetimeStat.sorted => _t('Eat $n fish', 'Cómete $n peces'),
      LifetimeStat.perfects => _t(
        'Take $n big bites',
        'Haz $n bocados grandes',
      ),
      LifetimeStat.fevers => _t(
        'Reach frenzy $n times',
        'Llega $n veces al frenesí',
      ),
      LifetimeStat.bombsDodged => _t(
        'Dodge $n jellyfish',
        'Esquiva $n medusas',
      ),
      LifetimeStat.rounds => _t('Play $n rounds', 'Juega $n partidas'),
      LifetimeStat.missions => _t('Claim $n missions', 'Recoge $n misiones'),
      LifetimeStat.dailyRuns => _t(
        'Play the daily run $n times',
        'Juega $n veces el reto del día',
      ),
      LifetimeStat.bestStreak => _t(
        'Reach a $n-day streak',
        'Consigue una racha de $n días',
      ),
      LifetimeStat.looksOwned => _t('Own $n looks', 'Ten $n estilos'),
      LifetimeStat.bestScore => _t(
        'Score $n in one round',
        'Consigue $n puntos en una partida',
      ),
      LifetimeStat.bestCombo => _t('Reach a combo of $n', 'Haz un combo de $n'),
      LifetimeStat.coinsEarned => _t(
        'Earn $n coins in total',
        'Gana $n monedas en total',
      ),
    };
  }

  String cosmeticName(Cosmetic cosmetic) {
    if (!es) {
      return cosmetic.name;
    }
    return switch (cosmetic.id) {
      CosmeticIds.skinRound => 'Globos',
      CosmeticIds.skinDiamond => 'Ángeles',
      CosmeticIds.skinHexagon => 'Cofres',
      CosmeticIds.skinStar => 'Estrellas de mar',
      CosmeticIds.skinClassic => 'Clásicos',
      CosmeticIds.containerClassic => 'Payaso',
      CosmeticIds.containerSlim => 'Payaso fino',
      CosmeticIds.backgroundInk => 'Rocas',
      CosmeticIds.backgroundStripe => 'Algas',
      CosmeticIds.backgroundDots => 'Plancton',
      CosmeticIds.themeForest => 'Bosque',
      CosmeticIds.themeGlacier => 'Glaciar',
      CosmeticIds.themeVolcano => 'Volcán',
      CosmeticIds.themeGalaxy => 'Galaxia',
      CosmeticIds.themeRoyal => 'Real',
      CosmeticIds.themeMint => 'Menta',
      CosmeticIds.themeSunset => 'Atardecer',
      CosmeticIds.themeOcean => 'Océano',
      CosmeticIds.themeMidnight => 'Medianoche',
      CosmeticIds.themeGold => 'Oro',
      CosmeticIds.themeObsidian => 'Obsidiana',
      CosmeticIds.themePrism => 'Prisma',
      CosmeticIds.themeCandy => 'Caramelo',
      CosmeticIds.themeEmber => 'Brasa',
      CosmeticIds.themeTide => 'Marea',
      CosmeticIds.themeLagoon => 'Laguna',
      CosmeticIds.themeInk => 'Arrecife',
      CosmeticIds.titleRookie => 'Novato',
      CosmeticIds.titleOperator => 'Grumete',
      CosmeticIds.titleForeman => 'Marinero',
      CosmeticIds.titleChief => 'Capitán',
      CosmeticIds.titleSorter => 'Tragón',
      CosmeticIds.titleBeltLegend => 'Leyenda del arrecife',
      CosmeticIds.titlePerfectionist => 'Perfeccionista',
      CosmeticIds.titleFever => 'Puro frenesí',
      CosmeticIds.titleDefuser => 'Esquivamedusas',
      CosmeticIds.titleVeteran => 'Veterano',
      CosmeticIds.titleDutiful => 'Cumplidor',
      CosmeticIds.titleDailyFan => 'Fiel al reto',
      CosmeticIds.titleLoyal => 'Incondicional',
      CosmeticIds.titleCollector => 'Coleccionista',
      CosmeticIds.titleComboMaster => 'Maestro del combo',
      CosmeticIds.titleRecord => 'Récord viviente',
      CosmeticIds.titleTycoon => 'Magnate',
      CosmeticIds.titleFan => 'Fan del arrecife',
      CosmeticIds.titleNightOwl => 'Búho nocturno',
      CosmeticIds.titleBigBoss => 'Tiburón',
      _ => cosmetic.name,
    };
  }

  /// How a locked look is earned, for the collection.
  String unlockHint(Cosmetic cosmetic) {
    final int? level = cosmetic.unlockLevel;
    final String? achievement = cosmetic.achievementId;
    if (level != null) {
      return _t('Reach level $level', 'Llega al nivel $level');
    }
    if (achievement != null) {
      final AchievementDefinition? a = achievementById(achievement);
      final int tier = cosmetic.achievementTier ?? 1;
      if (a != null) {
        return '${achievementName(a)} ${tierNumeral(tier)}';
      }
    }
    final int? price = cosmetic.coinPrice;
    if (price != null) {
      return _t('In the shop: $price coins', 'En la tienda: $price monedas');
    }
    return '';
  }

  // Settings.
  String get music => _t('Music', 'Música');
  String get effects => _t('Effects', 'Efectos');
  String get vibration => _t('Vibration', 'Vibración');
  String get statsSharing =>
      _t('Share anonymous stats', 'Compartir estadísticas anónimas');
  String get notificationsSetting => _t('Notifications', 'Notificaciones');
  String get notificationsBlocked => _t(
    'Notifications are off for Reefy in your phone settings.',
    'Las notificaciones de Reefy están desactivadas en los ajustes del teléfono.',
  );
  @override
  String get notificationChannel =>
      _t('Reminders and leagues', 'Recordatorios y ligas');
  @override
  String reminderTitle(PlannedReminder r) => switch (r.kind) {
    ReminderKind.streak => _t(
      'Your ${r.streak}-day streak 🔥',
      'Tu racha de ${r.streak} días 🔥',
    ),
    ReminderKind.leagueClosing => _t(
      'The league closes in a few hours',
      'La liga cierra en unas horas',
    ),
    ReminderKind.weeklyMissions => _t(
      'New weekly missions',
      'Misiones semanales nuevas',
    ),
    ReminderKind.comeBack1 => _t('One more round?', '¿Otra partida?'),
    ReminderKind.comeBack3 => _t(
      'The reef misses you',
      'El arrecife te echa de menos',
    ),
    ReminderKind.comeBack7 => _t('Been a while!', '¡Cuánto tiempo!'),
  };
  @override
  String reminderBody(PlannedReminder r, {required int bestScore}) =>
      switch (r.kind) {
        ReminderKind.streak => _t(
          'Claim today\'s reward before midnight to keep it going.',
          'Recoge el premio de hoy antes de medianoche para no perderla.',
        ),
        ReminderKind.leagueClosing => _t(
          'Play a round and climb before the week ends.',
          'Juega una partida y sube puestos antes del cierre.',
        ),
        ReminderKind.weeklyMissions => _t(
          'Fresh rewards are waiting for you this week.',
          'Hay recompensas nuevas esperándote esta semana.',
        ),
        ReminderKind.comeBack1 =>
          bestScore > 0
              ? _t(
                  'Your best is $bestScore. Can you beat it today?',
                  'Tu récord es $bestScore. ¿Lo superas hoy?',
                )
              : _t('The reef is waiting for you.', 'El arrecife te espera.'),
        ReminderKind.comeBack3 => _t(
          'Your daily reward is waiting. One quick round and done.',
          'Tu premio diario te espera. Una partida rápida y listo.',
        ),
        ReminderKind.comeBack7 => _t(
          'Your coins and progress are still here. Come back any time.',
          'Tus monedas y tu progreso siguen aquí. Vuelve cuando quieras.',
        ),
      };
  String get consentTitle =>
      _t('Help improve Reefy?', '¿Nos ayudas a mejorar Reefy?');
  String get consentBody => _t(
    'Share anonymous game stats, like how long rounds last. No name, no ads, no tracking. You can change it in Settings.',
    'Comparte estadísticas anónimas del juego, como cuánto duran las partidas. Sin nombre, sin anuncios y sin rastreo. Puedes cambiarlo en Ajustes.',
  );
  String get consentYes => _t('Yes, share', 'Sí, compartir');
  String get consentNo => _t('No, thanks', 'No, gracias');

  // Splash and permission cards.
  String get splashTapToSkip => _t('Tap to skip', 'Toca para saltar');
  String permissionStep(int index, int count) =>
      _t('$index of $count', '$index de $count');
  String get permissionContinue => _t('Continue', 'Continuar');
  String get analyticsPermissionTitle =>
      _t('Help us make Reefy better', 'Ayúdanos a mejorar Reefy');
  String get analyticsPermissionBody => _t(
    'Share anonymous game stats, like how long rounds last, so we can tune the difficulty. No name and no tracking. You can change it in Settings.',
    'Comparte estadísticas anónimas, como cuánto duran las partidas, para ajustar la dificultad. Sin nombre y sin rastreo. Puedes cambiarlo en Ajustes.',
  );
  String get notificationsPermissionTitle =>
      _t('Want a heads-up?', '¿Te avisamos?');
  String get notificationsPermissionBody => _t(
    'We let you know when your streak is in danger, new missions arrive or someone passes you in your league. Few alerts, never spam.',
    'Te avisamos cuando tu racha esté en peligro, lleguen misiones nuevas o alguien te adelante en la liga. Pocos avisos y nunca spam.',
  );
  String get notificationsPermissionYes =>
      _t('Yes, let me know', 'Sí, avísame');
  String get adsPermissionTitle =>
      _t('Free thanks to ads', 'Gratis gracias a los anuncios');
  String get adsPermissionBody => _t(
    'Reefy is free because it shows some ads. Next, you can choose whether they fit your tastes. Whatever you pick, you will not see more ads.',
    'Reefy es gratis porque muestra algunos anuncios. A continuación puedes elegir si se ajustan a tus gustos. Elijas lo que elijas, no verás más anuncios.',
  );
  String get replayTutorial =>
      _t('Show the tutorial again', 'Ver el tutorial otra vez');
  String get tutorialReset => _t(
    'The tutorial will show in your next round.',
    'El tutorial saldrá en tu próxima partida.',
  );
  String get stats => _t('Your stats', 'Tus números');
  String get gamesPlayed => _t('Rounds played', 'Rondas jugadas');
  String get bestScore => _t('Best score', 'Récord');
  String get bestCombo => _t('Best combo', 'Mejor combo');
  String get challengesDone => _t('Challenges done', 'Retos completados');

  // Challenges and missions.
  String get done => _t('Done', 'Hecho');
  String reward(int coins) => _t('$coins coins', '$coins monedas');
  String get missionsSubtitle => _t(
    'New missions every day, and bigger ones every Monday.',
    'Misiones nuevas cada día, y más grandes cada lunes.',
  );

  String challengeTitle(ChallengeDefinition c) {
    if (!es) {
      return c.title;
    }
    final int n = c.target;
    return switch (c.kind) {
      ChallengeKind.score => 'Consigue $n puntos',
      ChallengeKind.combo => 'Haz un combo de $n',
      ChallengeKind.cleanSorts =>
        c.id == 'clean.10'
            ? 'Cómete 10 sin que te muerdan'
            : 'Cómete $n seguidos sin fallos',
      ChallengeKind.objectsSorted => 'Cómete $n peces en una inmersión',
      ChallengeKind.scoreWithin =>
        'Consigue $n puntos en ${(c.withinSeconds ?? 0).round()} segundos',
      ChallengeKind.scoreWithMistakes =>
        'Consigue $n puntos con ${c.maxMistakes ?? 0} fallo${(c.maxMistakes ?? 0) == 1 ? '' : 's'} como mucho',
      ChallengeKind.gamesPlayed =>
        n == 1 ? 'Termina una partida' : 'Termina $n partidas',
      ChallengeKind.perfectSorts => 'Haz $n bocados grandes en una inmersión',
      ChallengeKind.bombsDodged => 'Esquiva $n medusas en una inmersión',
      ChallengeKind.fevers =>
        n == 1
            ? 'Llega al frenesí'
            : 'Llega al frenesí $n veces en una inmersión',
      ChallengeKind.surviveSeconds =>
        n <= 60
            ? 'Aguanta hasta los bancos de peces'
            : n <= 150
            ? 'Aguanta hasta el quinto pez'
            : 'Aguanta ${n ~/ 60} minutos en una partida',
    };
  }

  String missionTitle(MissionDefinition m) {
    final int n = m.target;
    final String color = m.color == null ? '' : colorName(m.color!);
    return switch (m.kind) {
      MissionKind.playRounds => _t('Play $n rounds', 'Juega $n partidas'),
      MissionKind.sortTotal => _t('Eat $n fish', 'Cómete $n peces'),
      MissionKind.scoreBest => _t(
        'Score $n in one round',
        'Consigue $n puntos en una partida',
      ),
      MissionKind.comboBest => _t('Reach a combo of $n', 'Haz un combo de $n'),
      MissionKind.perfectTotal => _t(
        'Take $n big bites',
        'Haz $n bocados grandes',
      ),
      MissionKind.dodgeTotal => _t('Let $n bombs pass', 'Deja pasar $n bombas'),
      MissionKind.sortColorTotal => _t(
        'Eat $n $color fish',
        'Cómete $n peces de color $color',
      ),
      MissionKind.surviveBest => _t(
        'Last $n seconds in one round',
        'Aguanta $n segundos en una partida',
      ),
      MissionKind.coinsTotal => _t(
        'Eat $n pearl fish',
        'Cómete $n peces perla',
      ),
    };
  }

  // Online: rankings, leagues and the account.
  String get rankings => _t('Leagues & ranking', 'Ligas y ranking');
  String get leaguesShort => _t('Leagues', 'Ligas');
  String get rankingsConsentBody => _t(
    'Your score and a public player name will be sent to the rankings. '
        'You can leave and delete your data at any time.',
    'Tu puntuación y un nombre público se enviarán a los rankings. '
        'Puedes salir y borrar tus datos cuando quieras.',
  );
  String get rankingsJoin => _t('Join', 'Participar');
  String get notNow => _t('Not now', 'Ahora no');
  String get rankingsOff => _t(
    'Rankings are off. Your rounds stay on this device.',
    'Los rankings están apagados. Tus partidas se quedan en este dispositivo.',
  );
  String get deleteOnlineData =>
      _t('Delete my online data', 'Eliminar mis datos online');
  String get deleteOnlineDataWarning => _t(
    'This removes your rankings, your league place, and the cloud copy. '
        'It cannot be undone.',
    'Esto borra tus rankings, tu puesto en la liga y la copia en la nube. '
        'No se puede deshacer.',
  );
  String get leagueInviteTitle =>
      _t('Compete in the weekly league!', '¡Compite en la liga semanal!');
  String leagueInviteBody(int score) => _t(
    'Your $score points could already climb a group of real players. '
        'Move up a division each week and win coins.',
    'Con tus $score puntos ya podrías escalar en un grupo de jugadores '
        'reales. Sube de división cada semana y gana monedas.',
  );
  String get leagueInviteCta => _t('Join the league', 'Entrar en la liga');
  String get leaguePlayToJoin => _t('Play to join', 'Juega para entrar');
  String get newTag => _t('NEW', 'NUEVO');
  String get leagueTab => _t('League', 'Liga');
  String get weekTab => _t('Week', 'Semana');
  String get allTimeTab => _t('All time', 'Siempre');
  String get dailyTab => _t('Daily run', 'Partida diaria');
  String divisionName(Division d) => switch (d) {
    Division.bronze => _t('Bronze', 'Bronce'),
    Division.silver => _t('Silver', 'Plata'),
    Division.gold => _t('Gold', 'Oro'),
    Division.sapphire => _t('Sapphire', 'Zafiro'),
    Division.ruby => _t('Ruby', 'Rubí'),
    Division.diamond => _t('Diamond', 'Diamante'),
  };
  String leagueTitle(Division d) =>
      _t('${divisionName(d)} league', 'Liga ${divisionName(d)}');
  String leagueEndsIn(Duration left) {
    final int days = left.inDays;
    final int hours = left.inHours % 24;
    if (days > 0) {
      return _t('Ends in ${days}d ${hours}h', 'Termina en ${days}d ${hours}h');
    }
    final int minutes = left.inMinutes % 60;
    return _t(
      'Ends in ${hours}h ${minutes}m',
      'Termina en ${hours}h ${minutes}m',
    );
  }

  String get leagueNotJoined => _t(
    'Play a round to join this week\'s league. Your points are the sum of '
        'every round this week.',
    'Juega una partida para entrar en la liga de esta semana. Tus puntos son la '
        'suma de todas tus partidas de la semana.',
  );
  String leagueRules(int up, int down) => _t(
    'Top $up move up${down > 0 ? ', bottom $down move down' : ''}. '
        'The week closes Monday 00:00 UTC and you start the next one in your '
        'new league automatically.',
    'Los $up primeros suben${down > 0 ? ' y los $down últimos bajan' : ''}. '
        'La semana cierra el lunes a las 00:00 UTC y empiezas la siguiente en '
        'tu nueva liga sin hacer nada.',
  );
  String get promotionZone => _t('Promotion zone', 'Zona de ascenso');
  String get demotionZone => _t('Demotion zone', 'Zona de descenso');
  String get boardEmpty => _t(
    'No scores yet. Be the first!',
    'Aún no hay puntuaciones. ¡Sé el primero!',
  );
  String get boardYou => _t('You', 'Tú');
  String get offlineRankings => _t(
    'Rankings need an internet connection. Your rounds still count for '
        'missions and coins.',
    'Los rankings necesitan conexión. Tus partidas siguen contando para '
        'misiones y monedas.',
  );
  String get retry => _t('Retry', 'Reintentar');
  String weekResultTitle(LeagueOutcome outcome, Division next) =>
      switch (outcome) {
        LeagueOutcome.up => _t(
          'Promoted to ${divisionName(next)}!',
          '¡Subes a ${divisionName(next)}!',
        ),
        LeagueOutcome.down => _t(
          'Down to ${divisionName(next)}',
          'Bajas a ${divisionName(next)}',
        ),
        LeagueOutcome.stay => _t(
          'You stay in ${divisionName(next)}',
          'Sigues en ${divisionName(next)}',
        ),
      };
  String weekResultBody(int rank, int size) => _t(
    'Last week you finished #$rank of $size.',
    'La semana pasada quedaste $rankº de $size.',
  );
  String claimCoins(int coins) => _t('Claim $coins', 'Cobrar $coins');

  // Account.
  String get account => _t('Account', 'Cuenta');
  String get playerName => _t('Player name', 'Nombre de jugador');
  String get editName => _t('Change name', 'Cambiar nombre');
  String get save => _t('Save', 'Guardar');
  String get cancel => _t('Cancel', 'Cancelar');
  String nameError(String reason) => switch (reason) {
    'length' => _t('Use 3 to 16 characters.', 'Usa de 3 a 16 caracteres.'),
    'characters' => _t(
      'Use letters, numbers, spaces, dots and dashes.',
      'Usa letras, números, espacios, puntos y guiones.',
    ),
    'blocked' => _t('Pick another name.', 'Elige otro nombre.'),
    _ => _t('No connection. Try again.', 'Sin conexión. Inténtalo otra vez.'),
  };
  String get guestAccount => _t(
    'Playing as a guest. Sign in to keep your progress if you change or '
        'reset your phone.',
    'Juegas como invitado. Inicia sesión para no perder tu progreso si '
        'cambias de móvil o lo restableces.',
  );
  String linkedAccount(String provider) => _t(
    'Signed in with $provider. Your progress is saved in the cloud.',
    'Sesión iniciada con $provider. Tu progreso se guarda en la nube.',
  );
  String get signInGoogle => _t('Continue with Google', 'Continuar con Google');
  String get signInApple => _t('Continue with Apple', 'Continuar con Apple');
  String get signInSoon => _t(
    'Sign-in with Google and Apple is coming soon.',
    'El inicio de sesión con Google y Apple llegará pronto.',
  );
  String get signInFailed => _t(
    'Could not sign in. Try again.',
    'No se pudo iniciar sesión. Inténtalo otra vez.',
  );
  String get signedIn => _t('Signed in', 'Sesión iniciada');
  String get signOut => _t('Sign out', 'Cerrar sesión');
  String get signOutWarning => _t(
    'Your progress stays on this phone and in your account.',
    'Tu progreso se queda en este móvil y en tu cuenta.',
  );
  String get deleteAccount => _t('Delete account', 'Eliminar cuenta');
  String get deleteAccountWarning => _t(
    'This deletes your account, your cloud save and your scores on every '
        'board. Progress on this phone stays. This cannot be undone.',
    'Se borrarán tu cuenta, tu progreso en la nube y tus puntuaciones en '
        'todos los rankings. El progreso de este móvil se queda. No se puede '
        'deshacer.',
  );
  String get accountDeleted => _t('Account deleted', 'Cuenta eliminada');
  String get somethingFailed =>
      _t('Something went wrong. Try again.', 'Algo falló. Inténtalo otra vez.');
  String get saveConflictTitle =>
      _t('Which progress do you keep?', '¿Qué progreso quieres conservar?');
  String get saveConflictBody => _t(
    'This account already has progress saved. The one you do not pick is '
        'replaced.',
    'Esta cuenta ya tiene progreso guardado. El que no elijas se sustituye.',
  );
  String get cloudProgress => _t('Account', 'Cuenta');
  String get deviceProgress => _t('This phone', 'Este móvil');
  String progressSummary(int level, int coins) =>
      _t('Level $level · $coins coins', 'Nivel $level · $coins monedas');
}

/// Material and widget localizations for every supported language.
///
/// The app's own strings live in [Strings]. Framework strings such as
/// tooltips fall back to the built-in English set.
class FallbackMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const FallbackMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      DefaultMaterialLocalizations.load(locale);

  @override
  bool shouldReload(FallbackMaterialLocalizationsDelegate old) => false;
}

class FallbackWidgetsLocalizationsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const FallbackWidgetsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      DefaultWidgetsLocalizations.load(locale);

  @override
  bool shouldReload(FallbackWidgetsLocalizationsDelegate old) => false;
}

class FallbackCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const FallbackCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      DefaultCupertinoLocalizations.load(locale);

  @override
  bool shouldReload(FallbackCupertinoLocalizationsDelegate old) => false;
}
