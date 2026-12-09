import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:reefy/core/route_names.dart';
import 'package:reefy/online/calendar.dart';
import 'package:reefy/online/online_models.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/services/audio.dart';
import 'package:reefy/shell/account_card.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_page.dart';
import 'package:reefy/shell/reefy_primary_button.dart';
import 'package:reefy/shell/reefy_scope.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// Colors of the league badges, lowest division first.
const List<Color> divisionColors = <Color>[
  Color(0xFFCD8B52),
  Color(0xFFC9D3E8),
  ReefyColors.gold,
  ReefyColors.sky,
  ReefyColors.coral,
  Color(0xFF8FF3FF),
];

/// This week's league group and the three global boards.
class RankingsScreen extends StatefulWidget {
  const RankingsScreen({super.key});

  @override
  State<RankingsScreen> createState() => _RankingsScreenState();
}

class _RankingsScreenState extends State<RankingsScreen> {
  var _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) {
      return;
    }
    _asked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_askIfNeeded());
    });
  }

  Future<void> _askIfNeeded() async {
    final ReefyServices? services = ReefyScope.maybeOf(context);
    if (!mounted || services == null || !services.rankingsAvailable) {
      return;
    }
    if (services.progress.save.rankingsConsent != RankingsConsent.unasked) {
      return;
    }
    final bool join = await showRankingsConsentDialog(context);
    if (!mounted) {
      return;
    }
    await services.setRankingsConsent(join);
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final ReefyServices? services = ReefyScope.maybeOf(context);
    if (services != null &&
        services.rankingsAvailable &&
        !services.rankingsOptedIn) {
      return ReefyPage(
        title: s.rankings,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            ReefyCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    s.rankingsConsentBody,
                    style: const TextStyle(
                      color: ReefyColors.cream,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ChunkyButton(
                    label: s.rankingsJoin,
                    icon: Icons.emoji_events_rounded,
                    tone: ButtonTone.sun,
                    height: 48,
                    fontSize: 16,
                    onPressed: () async {
                      if (await showRankingsConsentDialog(context)) {
                        await services.setRankingsConsent(true);
                        if (context.mounted) {
                          setState(() {});
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return ReefyPage(
      title: s.rankings,
      child: DefaultTabController(
        length: 4,
        child: Column(
          children: <Widget>[
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: <Widget>[
                Tab(text: s.leagueTab),
                Tab(text: s.weekTab),
                Tab(text: s.allTimeTab),
                Tab(text: s.dailyTab),
              ],
            ),
            const SizedBox(height: 8),
            const Expanded(
              child: TabBarView(
                children: <Widget>[
                  _LeagueTab(),
                  _BoardTab(kind: BoardKind.week),
                  _BoardTab(kind: BoardKind.allTime),
                  _BoardTab(kind: BoardKind.daily),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Loads with [load] and shows a spinner, an offline card, or [builder].
class _Loader<T> extends StatefulWidget {
  const _Loader({required this.load, required this.builder});

  final Future<T?> Function(ReefyServices services) load;
  final Widget Function(BuildContext context, T value, VoidCallback reload)
  builder;

  @override
  State<_Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<_Loader<T>>
    with AutomaticKeepAliveClientMixin<_Loader<T>> {
  Future<T?>? _future;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _start();
  }

  Future<T?> _start() {
    final ReefyServices? services = ReefyScope.maybeOf(context);
    if (services == null || !services.online.available) {
      return Future<T?>.value();
    }
    return widget.load(services);
  }

  void _reload() {
    setState(() {
      _future = _start();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final Strings s = Strings.of(context);
    return FutureBuilder<T?>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<T?> snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _SkeletonList();
        }
        final T? value = snapshot.data;
        if (value == null) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              ReefyCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Icon(
                      Icons.cloud_off_rounded,
                      color: ReefyColors.mist,
                      size: 40,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.offlineRankings,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: ReefyColors.cream,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ChunkyButton(
                      label: s.retry,
                      icon: Icons.refresh_rounded,
                      tone: ButtonTone.sky,
                      height: 46,
                      fontSize: 16,
                      onPressed: _reload,
                    ),
                  ],
                ),
              ),
            ],
          );
        }
        return RefreshIndicator(
          color: ReefyColors.sun,
          onRefresh: () async => _reload(),
          child: widget.builder(context, value, _reload),
        );
      },
    );
  }
}

class _LeagueData {
  const _LeagueData(this.league, this.result);

  final LeagueView league;
  final LeagueResult? result;
}

class _LeagueTab extends StatelessWidget {
  const _LeagueTab();

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    return _Loader<_LeagueData>(
      load: (ReefyServices services) async {
        final LeagueView? league = await services.online.league();
        if (league == null) {
          return null;
        }
        return _LeagueData(league, await services.online.pendingResult());
      },
      builder: (BuildContext context, _LeagueData data, VoidCallback reload) {
        final LeagueView league = data.league;
        final Color badge = divisionColors[league.division.index];
        // Players carried over from last week sit at 0 until they play. The
        // week close ranks only players with points, like these zones.
        final int size = league.members
            .where((BoardEntry e) => e.score > 0)
            .length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: <Widget>[
            if (data.result != null) ...<Widget>[
              _WeekResultCard(result: data.result!, onClaimed: reload),
              const SizedBox(height: 12),
            ],
            ReefyCard(
              border: badge,
              child: Row(
                children: <Widget>[
                  Icon(Icons.shield_rounded, color: badge, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          s.leagueTitle(league.division),
                          style: const TextStyle(
                            color: ReefyColors.cream,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.leagueEndsIn(
                            league.weekEndsAt.difference(DateTime.now()),
                          ),
                          style: const TextStyle(
                            color: ReefyColors.mist,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                league.joined
                    ? s.leagueRules(league.promoteCount, league.demoteCount)
                    : s.leagueNotJoined,
                style: const TextStyle(
                  color: ReefyColors.mist,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
            ),
            if (!league.joined) ...<Widget>[
              const SizedBox(height: 12),
              ChunkyButton(
                label: s.leaguePlayToJoin,
                icon: Icons.play_arrow_rounded,
                height: 52,
                fontSize: 18,
                onPressed: () {
                  Navigator.of(context)
                      .pushReplacementNamed(RouteNames.gameplay);
                },
              ),
            ],
            const SizedBox(height: 10),
            for (final BoardEntry member in league.members) ...<Widget>[
              if (member.rank == league.promoteCount + 1 &&
                  league.promoteCount > 0)
                _ZoneLine(label: s.promotionZone, color: ReefyColors.mint),
              if (league.demoteCount > 0 &&
                  member.score > 0 &&
                  member.rank == size - league.demoteCount + 1)
                _ZoneLine(label: s.demotionZone, color: ReefyColors.coral),
              _Row(
                entry: member,
                accent: member.score <= 0
                    ? null
                    : member.rank <= league.promoteCount
                    ? ReefyColors.mint
                    : member.rank > size - league.demoteCount
                    ? ReefyColors.coral
                    : null,
              ),
              const SizedBox(height: 6),
            ],
          ],
        );
      },
    );
  }
}

class _WeekResultCard extends StatefulWidget {
  const _WeekResultCard({required this.result, required this.onClaimed});

  final LeagueResult result;
  final VoidCallback onClaimed;

  @override
  State<_WeekResultCard> createState() => _WeekResultCardState();
}

class _WeekResultCardState extends State<_WeekResultCard> {
  bool _busy = false;

  Future<void> _claim() async {
    final ReefyServices? services = ReefyScope.maybeOf(context);
    if (services == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    final int coins = await services.claimLeagueResult(widget.result);
    if (!mounted) {
      return;
    }
    if (coins > 0) {
      services.audio.play(AudioCue.reward);
    }
    widget.onClaimed();
  }

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final LeagueResult result = widget.result;
    final Color color = switch (result.outcome) {
      LeagueOutcome.up => ReefyColors.mint,
      LeagueOutcome.down => ReefyColors.coral,
      LeagueOutcome.stay => ReefyColors.sky,
    };
    return ReefyCard(
      border: ReefyColors.sun,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            s.weekResultTitle(result.outcome, result.nextDivision),
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            s.weekResultBody(result.rank, result.groupSize),
            style: const TextStyle(
              color: ReefyColors.cream,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          ChunkyButton(
            label: s.claimCoins(result.rewardCoins),
            icon: Icons.redeem_rounded,
            tone: ButtonTone.mint,
            height: 46,
            fontSize: 16,
            onPressed: _busy ? null : () => unawaited(_claim()),
          ),
        ],
      ),
    );
  }
}

class _ZoneLine extends StatelessWidget {
  const _ZoneLine({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(
        children: <Widget>[
          Expanded(child: Divider(color: color.withValues(alpha: 0.6))),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Divider(color: color.withValues(alpha: 0.6))),
        ],
      ),
    );
  }
}

class _BoardTab extends StatelessWidget {
  const _BoardTab({required this.kind});

  final BoardKind kind;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    return _Loader<BoardView>(
      load: (ReefyServices services) =>
          services.online.board(kind, localDay: services.progress.today),
      builder: (BuildContext context, BoardView board, VoidCallback reload) {
        final BoardEntry? me = board.me;
        final bool meInTop = board.top.any((BoardEntry e) => e.isMe);
        return Column(
          children: <Widget>[
            Expanded(
              child: board.top.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(32, 48, 32, 24),
                      children: <Widget>[
                        const Icon(
                          Icons.leaderboard_rounded,
                          color: ReefyColors.surfaceHigh,
                          size: 72,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          s.boardEmpty,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: ReefyColors.mist,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: board.top.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (BuildContext context, int index) =>
                          _Row(entry: board.top[index]),
                    ),
            ),
            if (me != null && !meInTop)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _Row(entry: me),
              ),
          ],
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.entry, this.accent});

  final BoardEntry entry;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final Color? medal = switch (entry.rank) {
      1 => ReefyColors.gold,
      2 => const Color(0xFFC9D3E8),
      3 => const Color(0xFFCD8B52),
      _ => null,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: entry.isMe ? ReefyColors.surfaceHigh : ReefyColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: entry.isMe ? ReefyColors.sun : accent ?? ReefyColors.stroke,
          width: entry.isMe ? 2 : 1,
        ),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 44,
            child: Align(
              alignment: Alignment.centerLeft,
              child: medal != null
                  ? Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: medal,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Color.lerp(
                            medal,
                            const Color(0xFF000000),
                            0.3,
                          )!,
                          width: 2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${entry.rank}',
                        style: const TextStyle(
                          color: ReefyColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        '${entry.rank}',
                        style: const TextStyle(
                          color: ReefyColors.mist,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
            ),
          ),
          Expanded(
            child: Text(
              entry.isMe ? '${entry.name} (${s.boardYou})' : entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: ReefyColors.cream,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            '${entry.score}',
            style: const TextStyle(
              color: ReefyColors.cream,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

/// Grey placeholder rows that pulse while a board loads, so the page keeps
/// its shape instead of flashing a spinner.
class _SkeletonList extends StatefulWidget {
  const _SkeletonList();

  @override
  State<_SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<_SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncAmbientMotion(_controller, context, reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: Strings.of(context).loading,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          return Opacity(
            opacity: 0.45 + 0.35 * _controller.value,
            child: child,
          );
        },
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          children: <Widget>[
            for (var i = 0; i < 8; i++) ...<Widget>[
              Container(
                height: 46,
                decoration: BoxDecoration(
                  color: ReefyColors.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 24,
                      height: 12,
                      decoration: BoxDecoration(
                        color: ReefyColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Container(
                      width: 90.0 + (i * 37) % 70,
                      height: 12,
                      decoration: BoxDecoration(
                        color: ReefyColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 48,
                      height: 12,
                      decoration: BoxDecoration(
                        color: ReefyColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }
}
