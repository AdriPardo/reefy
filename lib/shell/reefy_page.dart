import 'package:material_ui/material_ui.dart';

import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_scope.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// A titled screen with a round back control, the coin count, and the night
/// background.
class ReefyPage extends StatelessWidget {
  const ReefyPage({
    required this.title,
    required this.child,
    this.showCoins = true,
    super.key,
  });

  final String title;
  final Widget child;
  final bool showCoins;

  @override
  Widget build(BuildContext context) {
    final services = ReefyScope.watch(context);
    return Scaffold(
      backgroundColor: ReefyColors.inkDeep,
      body: NightBackground(
        shapes: 5,
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 16, 4),
                child: Row(
                  children: <Widget>[
                    RoundIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: Strings.of(context).back,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ReefyColors.cream,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (showCoins && services != null)
                      CoinPill(coins: services.progress.save.coins),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
