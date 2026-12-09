import 'package:material_ui/material_ui.dart';

import 'package:reefy/services/audio.dart';
import 'package:reefy/services/haptics.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_scope.dart';

/// Color pair of a chunky button: the face and the darker lip under it.
class ButtonTone {
  const ButtonTone(this.face, this.lip, this.text);

  final Color face;
  final Color lip;
  final Color text;

  static const ButtonTone sun = ButtonTone(
    ReefyColors.sun,
    ReefyColors.sunDeep,
    ReefyColors.ink,
  );
  static const ButtonTone mint = ButtonTone(
    ReefyColors.mint,
    ReefyColors.mintDeep,
    ReefyColors.ink,
  );
  static const ButtonTone sky = ButtonTone(
    ReefyColors.sky,
    ReefyColors.skyDeep,
    ReefyColors.cream,
  );
  static const ButtonTone coral = ButtonTone(
    ReefyColors.coral,
    Color(0xFFC93556),
    ReefyColors.cream,
  );
  static const ButtonTone night = ButtonTone(
    ReefyColors.surfaceHigh,
    Color(0xFF1A2250),
    ReefyColors.cream,
  );
}

/// A raised, rounded casual-game button. It sinks into its lip when pressed,
/// plays the button cue, and gives a light tap of haptics.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.tone = ButtonTone.sun,
    this.height = 60,
    this.fontSize = 20,
    this.expand = true,
    this.badge,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Drawn instead of [icon], e.g. the coin on price buttons.
  final Widget? leading;
  final ButtonTone tone;
  final double height;
  final double fontSize;
  final bool expand;

  /// A small count shown in a red dot at the top right, or null.
  final int? badge;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  static const double _lip = 6;

  void _set(bool down) {
    if (_down != down && mounted) {
      setState(() => _down = down);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onPressed != null;
    final ButtonTone tone = widget.tone;
    final double offset = _down ? _lip - 2 : 0;
    final Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (widget.leading != null) ...<Widget>[
          widget.leading!,
          if (widget.label.isNotEmpty) const SizedBox(width: 6),
        ] else if (widget.icon != null) ...<Widget>[
          Icon(widget.icon, color: tone.text, size: widget.fontSize + 4),
          if (widget.label.isNotEmpty) const SizedBox(width: 8),
        ],
        if (widget.label.isNotEmpty)
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tone.text,
                fontSize: widget.fontSize,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.3,
              ),
            ),
          ),
      ],
    );
    final Widget button = Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTap: enabled ? () => _press(context, widget.onPressed!) : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: SizedBox(
            height: widget.height + _lip,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned.fill(
                  top: _lip,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: tone.lip,
                      borderRadius: BorderRadius.circular(widget.height * 0.36),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x55000000),
                          blurRadius: 10,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 60),
                  left: 0,
                  right: 0,
                  top: offset,
                  height: widget.height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.height * 0.36),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Color.lerp(tone.face, const Color(0xFFFFFFFF), 0.18)!,
                          tone.face,
                        ],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Center(child: content),
                    ),
                  ),
                ),
                if (widget.badge != null && widget.badge! > 0)
                  Positioned(
                    right: -4,
                    top: -6 + offset,
                    child: CountBadge(count: widget.badge!),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!widget.expand) {
      return button;
    }
    return SizedBox(width: double.infinity, child: button);
  }
}

/// Red count dot.
class CountBadge extends StatelessWidget {
  const CountBadge({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: ReefyColors.coral,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: ReefyColors.cream, width: 2),
      ),
      alignment: Alignment.center,
      child: Text(
        '$count',
        style: const TextStyle(
          color: ReefyColors.cream,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

/// The big sunny action used by the shell.
class ReefyPrimaryButton extends StatelessWidget {
  const ReefyPrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ChunkyButton(
      label: label,
      icon: icon,
      onPressed: onPressed,
      height: 64,
      fontSize: 22,
    );
  }
}

/// A quieter night-blue action. Used for secondary routes and pause.
class ReefySecondaryButton extends StatelessWidget {
  const ReefySecondaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ChunkyButton(
      label: label,
      icon: icon,
      onPressed: onPressed,
      tone: ButtonTone.night,
      height: 52,
      fontSize: 17,
    );
  }
}

void _press(BuildContext context, VoidCallback onPressed) {
  final services = ReefyScope.maybeOf(context);
  services?.audio.play(AudioCue.button);
  services?.haptics.fire(HapticCue.tap);
  onPressed();
}
