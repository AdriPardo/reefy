# REEFY — Game Design Document

**Status:** Phases 2, 3, and 4 are in this build, plus the offline seams of phase 5. A round scores with combo multipliers, spends a life on a wrong color or a missed object, raises belt speed and tightens the spawn gap on a data schedule, pauses, and keeps a personal best. Coins, challenges, a daily reward, and cosmetics persist in a local JSON file. Analytics, ad policy, and the store catalog are interfaces and data. No ad SDK, purchase SDK, or Firebase is installed. iOS TestFlight upload is the GitHub Action in `docs/ios-release.md`. Google Play upload is still manual.
**Tagline:** A simple game. One more round.
**Platforms:** iOS and Android, portrait, one-handed touch.
**Engine:** Flutter for screens, navigation, and the platform shell. Flame for the playfield. Offline. No backend.
**Session shape:** Short rounds. Easy to learn, harder to keep a streak.

## 1. Fantasy

Colored objects travel along a conveyor. Three containers sit at the bottom of the screen, each tied to a color. The player taps the container that matches the object that must be sorted.

The toy is immediate: red object, red container. Pressure comes from speed, from the streak, and from having only three lives.

## 2. Audience

General casual players. No prior knowledge, no multiplayer, no long tutorial. The first round teaches the verb. Later rounds demand attention.

## 3. Core loop

1. An object appears on the conveyor.
2. It moves toward the decision point.
3. The player taps one container.
4. A correct tap scores and extends the combo.
5. A wrong tap, or a missed object, costs a life and clears the combo.
6. At zero lives the round ends and the result is shown.
7. The player can start another round immediately.

The game must stay playable with no network connection. A round never calls a backend.

## 4. Controls

- One tap selects one container.
- No gestures.
- Input is acknowledged on the frame it arrives.
- Accidental repeated taps must not fire the action more than once. Phase 1 classifies on pointer down and ignores a second down from that same pointer until it is released. The next press is not delayed by feedback. Menu and game-over actions are Flutter buttons. Each press runs once.

## 5. Scoring

Initial values, all data-driven later (not hard-coded in controllers):

| Action | Points |
|---|---:|
| Correct sort | +10 |
| Combo of 5 | score multiplier x2 |
| Combo of 10 | score multiplier x3 |
| Combo of 20 | score multiplier x4 |

Score math lives on `Round` and `ComboTable`. Extra milestones are added on `RoundConfig`. They do not need a new rule class. A correct sort awards `pointsPerCorrect` (10) times the multiplier for the combo after that sort, so the fifth correct in a row is already x2.

## 6. Lives and combos

When an object reaches the end and costs a life, any other object that escapes in the next 1.2 seconds clears the combo but costs no life (`RoundConfig.missGraceSeconds`), so a wave across several belts cannot end the round in one blink. Wrong taps always cost a life. The results screen says how the lives were lost (objects that reached the end, wrong containers, bombs tapped).

- The player starts with 3 lives.
- Each mistake spends one life. A wrong color and an object that reaches the end unsorted are both mistakes. Either one resets the combo to 0.
- Consecutive correct sorts raise the combo.
- Combo steps produce visible, audible feedback and apply the multiplier.
- Feedback never delays the next input.

## 7. Difficulty

Difficulty rises during an endless round in two ways.

**Speed never stops rising**, like an endless runner or a tiles game. The belt speed is the opening 0.28 belt lengths per second times 1 + 0.005 × seconds of difficulty clock: ×1.5 after 100 s, ×2 after 200 s, ×3 after 400 s, with no ceiling (`RoundConfig.speedGrowth`). The spawn gap shrinks the same way from 1.4 s (`gapGrowth` 0.004, never below 0.4 s).

**Something new arrives every 10 to 25 seconds.** `RoundConfig.difficultySteps` lists a time and the one thing that changes then: active colors, belts, how many objects may arrive together, or a special object.

| Time | What changes |
|---:|---|
| 22 s | Wild objects |
| 35 s | Fourth color (green) and its container |
| 45 s | A second belt |
| 60 s | Objects can arrive two at a time, on different belts |
| 78 s | Bombs |
| 100 s | Fifth color (purple) |
| 110 s | A third belt |
| 130 s | Coin objects |
| 150 s | Chameleons |
| 165 s | Up to three at a time |
| 180 s | A fourth belt |
| 250 s | Up to four at a time |

Belts run at ×1, ×1.25, ×1.1 and ×1.35 of the belt speed, left to right. Once waves are on, 40% of spawns put two or more objects on different belts at the same moment.

A new color, a new belt, and a new wave size each show a large centered splash for about two seconds (for example "¡NUEVO COLOR! VERDE" with the color). While the splash is up the belts stop, nothing spawns, and taps are ignored for 2 seconds (`RoundConfig.unlockFreezeSeconds`), so reading it never costs a life. The first extra belt also shows a one-line tip. Special objects show a short banner with one line of rules the first time the player ever meets them (remembered in the save as `seenTips`; "Replay tutorial" in Settings resets them). A new color always adds a container on the right, and the next object uses it. The first-ever round is a guided tutorial: slower, scripted colors, an arrow over the right container for the first four objects, and the whole schedule pushed back 20 seconds.

With several belts, the lead object is the one closest to the end as a fraction of its belt, across all belts. An object on a faster belt can overtake one on a slower belt, so the player has to watch them all.

Difficulty steps are data, so tuning does not require a code change.

### Adaptive difficulty

The steps above are written in seconds of a *difficulty clock*, not of real time (`lib/rules/adaptive_pace.dart`). In endless mode the clock adapts to the player:

- **Within a round.** The clock's pace follows the player's form over the last 12 events. A plain correct sort keeps it steady, late (perfect) sorts and long clean stretches push it up to 1.6× real time, mistakes pull it down to 0.6×. After a mistake the ramp pauses for 5 s (pace 0.35) and the belt eases off: up to 15% slower and 25% more time between objects, fading over 8 s. On the last life the ramp is capped at 0.8× and half of that relief stays.
- **Between rounds** (`lib/progression/skill.dart`). Each endless round leaves its reach on the difficulty clock. `skillRating` is a moving average of it (30% latest round). A new or weak player starts at pace 0.8–0.9. A strong one starts up to 1.3× and skips up to 20 s of the slow opening, and the belts run faster from the first second (`PaceConfig.startSpeed`: 1× up to a rating of 100, then 1.1× at 150, 1.2× at 200, 1.3× from 260; +5% on a hot streak, up to 1.35×). A player with no rounds yet always starts at normal speed. Two short rounds in a row (below 70% of the rating) make the next one a mercy round: slower, no head start, normal belt speed, capped at 1.3×, longer breathers. Three rounds in a row well past the rating (above 125%) start the next one a little hotter.
- **Fair.** Points, lives, and the rules never change, only when the schedule arrives and how much the belt eases off after a mistake. The daily run uses the fixed schedule so its scores compare, and it does not move the rating.

In simulation, a slow player survives about 40% longer than on the fixed schedule, and a strong player reaches about 25% further into the schedule in the same time.

## 8. Objects and scoring extras

Every color also carries a symbol (circle, square, triangle, plus, star) on the object and on its container, so the game stays readable without color vision.

- **Wild:** any container is correct and it scores double.
- **Bomb:** do not tap it. Letting it leave the belt is worth 5 points and keeps the combo. Tapping it costs a life.
- **Chameleon:** switches to another color at 45% of the belt. A dot shows the color it will become.
- **Coin:** a normal object that also gives one coin.
- **Perfect:** a correct sort in the last 32% of the belt (the brighter zone) adds 5 base points before the multiplier.
- **Fever:** every 15 correct in a row starts 6 seconds of double points. Any mistake ends it.

## 9. Modes

### Endless

The main mode and the MVP:

- No fixed end
- Rising difficulty
- 3 lives
- Running score
- Personal best
- Game over when lives hit zero

### Daily run

The same endless round for everyone on a given date: the random seed comes from the local date. It keeps its own best for the day and does not touch the endless personal best.

### Challenges

A secondary mode. The structure must hold about 30 challenges defined as data, not as one class per challenge. Examples of goals:

- Reach 500 points
- Reach a combo of 20
- Finish a round with no mistakes
- Reach 1000 points before a timer ends
- Sort 100 objects correctly

### Later modes

New modes plug in beside Endless and Challenges. They do not rewrite the sorting rules.

## 10. Economy

**REEFY Coins** are the only soft currency. They come from rounds, challenges, daily rewards, and special goals. They buy cosmetics.

Cosmetics:

- Object skins
- Color themes
- Container skins
- Backgrounds
- Visual effects

Cosmetics never change speed, score, or lives.

### Daily rewards

A seven-day streak calendar (15, 20, 25, 35, 45, 60, 120 coins). Claiming on consecutive local days walks the calendar; missing a day starts again from day 1. Day 7 also grants one charge of each booster. Skipping a claim never blocks play.

### Daily missions

Three missions a day, one from each difficulty tier, picked from the local date so they are the same on every device. Some count across every round of the day (rounds played, objects sorted, perfect sorts, bombs let through, objects of one color), others keep the best round (score, combo, seconds survived). A finished mission is claimed by hand for coins and 25 XP.

### Levels

Each finished round gives XP (10, plus score / 40, plus half the objects sorted). Level `n` to `n + 1` costs `60 + 30 × (n − 1)` XP. Each level pays coins, every second level a Slow Motion charge, every fourth an Extra Life charge, and some levels unlock looks (Noir at 3, Lagoon at 6, Star objects at 8, Solar at 10). Noir, Lagoon, and Solar stay in the store catalog for a later paid release, but while real money is off they are level rewards, so nothing in the game is a dead end.

### Boosters

Two boosters, implemented behind a shared interface so more can be added:

- **Second Chance** (shown as Extra Life) — restore one life, once per round. 80 coins in the shop
- **Slow Motion** — temporarily reduce gameplay speed. 50 coins in the shop

Boosters also come from levels and the day-7 daily reward.

## 11. Presentation

Look: colorful, playful, modern, clean. Not a toddler toy, and not a grey technical demo.

Screens:

1. Splash / Bootstrap
2. Main Menu
3. Gameplay
4. Pause
5. Game Over
6. Results
7. Challenges
8. Shop
9. Collection
10. Settings

Bootstrap, Main Menu, and Gameplay are routes. Pause and the results panel are overlays on `/play`. There is no Menu button during play: leaving goes through Pause, so a stray thumb cannot end a round. The game pauses itself when the app goes to the background.

The results panel counts the score up, celebrates a new best, says "only N points from your best" when the player was close, and lists coins, XP, level-ups, finished challenges, finished missions, and the progress of the nearest unfinished challenge. Play again is the biggest button.

Challenges, Missions, Shop, Collection (shown as Looks), and Settings are their own routes from the menu. The menu shows level and XP, coins, the daily calendar, the missions tile, and the daily run tile. The first-round tutorial flag is `hintSeen` on the save. Settings can reset it.

All player-facing text is in Spanish and English (`lib/shell/strings.dart`), following the device language.

### Gameplay HUD

Score, personal best, lives, combo, pause, the conveyor, and the containers. The containers stay the most obvious control.

### Motion

Spawn, travel, correct sort, wrong sort, lost life, combo step, game over, rewards. Animation never blocks input.

### Look

Night-blue field with a gradient, chunky raised buttons, floating shapes in the menu, and a word mark in the five sorting colors. Objects have a shadow, a highlight, and their color symbol. Containers are raised and squash when an object lands. A correct sort flies the object into its container with a burst of particles and a floating score. The lead object has a pulsing ring.

### Audio and haptics

Music, correct (pitch rises with the combo), perfect, wrong, bomb, combo, fever, unlock, level up, button, reward, game over. Effects rotate through a pool of players so fast play does not cut sounds off. Music and effects have separate volume controls. Vibration: a light tap on a correct sort, medium on a milestone, heavy on a mistake, and an on/off switch in Settings.

## 12. Business model

Free to play. The catalog and the placement rules are in the build. No ad or purchase SDK is linked, and normal play does not show a fake ad.

- Rewarded ads are opt-in. The local gateway completes one only when a debug or test double says so.
- Interstitials are allowed only between rounds, behind a frequency cap, never during a round, never at cold start, and never back to back.
- Remove ads is a non-consumable at 3.99 EUR. It removes interstitials and keeps rewarded ads optional.
- Coin packs are 0.99 / 2.99 / 4.99 EUR.
- Store cosmetic themes are 1.99 to 3.99 EUR. Coin-priced looks are a separate offline shop.

No subscriptions. Prices live on `storeCatalog`. `adsRemoved` in the save is a local presentation flag. The store has to restore it later. Continue once, double coins, and an extra daily reward are granted only when the gateway reports completion.

## 13. Analytics hypotheses

Events, behind `Analytics`. `lib/rules` does not import it. Debug builds log them. Release builds use a no-op until a vendor is chosen:

`session_started`, `game_started`, `game_finished`, `combo_reached`, `challenge_completed`, `reward_claimed`, `ad_impression`, `ad_reward_completed`, `purchase_completed`.

When relevant, attach score, round duration, difficulty step, mistakes, mode, and reward type.

Early targets, treated as hypotheses rather than promises:

| Metric | Hypothesis |
|---|---:|
| D1 retention | ≥ 30% |
| D7 retention | ≥ 10% |
| Rounds per session | ≥ 3 |
| Session length | 3–8 minutes |

## 14. Quality bar

- 60 FPS on supported phones
- Immediate taps
- Fast loads
- No UI stalls
- No per-frame allocations on the hot path
- Object pooling when objects spawn often enough to matter
- Safe areas and common phone aspect ratios
- Offline rounds

## 15. MVP acceptance

The MVP is accepted when a player can start from the menu, see objects move on the conveyor, sort them, gain points, lose lives, build combos, feel difficulty rise, reach game over at zero lives, see the final score, keep a personal best, and play again. The build runs offline and compiles for iOS and Android. Ads and store submission are not required for that acceptance.

## 16. Priority

1. A round people want to repeat
2. Precise controls
3. Retention
4. Look and sound
5. Progression
6. Analytics
7. Monetization
8. Future scale

Do not trade the round for an earlier ad.
