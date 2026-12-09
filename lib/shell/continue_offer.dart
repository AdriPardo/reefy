import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_primary_button.dart';

/// "One more life?" between game over and the results. A ring counts down
/// [seconds]; when it runs out, or the player says no, [onDecline] runs.
/// The ring stops while [busy] (the video is opening).
class ContinueOffer extends StatefulWidget {
  const ContinueOffer({
    required this.score,
    required this.onWatch,
    required this.onDecline,
    this.busy = false,
    this.seconds = 6,
    super.key,
  });

  final int score;
  final VoidCallback onWatch;
  final VoidCallback onDecline;
  final bool busy;
  final int seconds;

  @override
  State<ContinueOffer> createState() => _ContinueOfferState();
}

class _ContinueOfferState extends State<ContinueOffer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
  );
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _ring.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) {
        _finish(widget.onDecline);
      }
    });
    unawaited(_ring.forward());
  }

  @override
  void didUpdateWidget(ContinueOffer old) {
    super.didUpdateWidget(old);
    if (widget.busy && _ring.isAnimating) {
      _ring.stop();
    }
  }

  void _finish(VoidCallback action) {
    if (_done) {
      return;
    }
    _done = true;
    _ring.stop();
    action();
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: Material(
        color: const Color(0xCC0B1028),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: SizedBox(
                        width: 112,
                        height: 112,
                        child: AnimatedBuilder(
                          animation: _ring,
                          builder: (BuildContext context, Widget? child) {
                            return Stack(
                              alignment: Alignment.center,
                              children: <Widget>[
                                SizedBox.expand(
                                  child: CircularProgressIndicator(
                                    value: 1 - _ring.value,
                                    strokeWidth: 8,
                                    color: ReefyColors.sun,
                                    backgroundColor: const Color(0x33FFFFFF),
                                  ),
                                ),
                                child!,
                              ],
                            );
                          },
                          child: const Icon(
                            Icons.favorite_rounded,
                            color: ReefyColors.coral,
                            size: 52,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      s.continueOfferTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: ReefyColors.cream,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.continueOfferBody(widget.score),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: ReefyColors.mist,
                        fontSize: 16,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ReefyPrimaryButton(
                      label: s.continueWithAd,
                      icon: Icons.smart_display_rounded,
                      onPressed: () {
                        if (widget.busy || _done) {
                          return;
                        }
                        _ring.stop();
                        widget.onWatch();
                      },
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: widget.busy
                          ? null
                          : () => _finish(widget.onDecline),
                      child: Text(
                        s.noThanks,
                        style: const TextStyle(
                          color: ReefyColors.mist,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
