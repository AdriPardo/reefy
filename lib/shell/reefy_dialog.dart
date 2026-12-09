import 'package:material_ui/material_ui.dart';

import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_primary_button.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// One button of a [ReefyDialog].
class ReefyDialogAction {
  const ReefyDialogAction({
    required this.label,
    required this.onPressed,
    this.tone = ButtonTone.night,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final ButtonTone tone;
  final IconData? icon;
}

/// The game's popup: a night card with a round colored badge on top, a
/// title, a body, and chunky buttons stacked with the main one first.
class ReefyDialog extends StatelessWidget {
  const ReefyDialog({
    required this.icon,
    required this.title,
    required this.actions,
    this.color = ReefyColors.sun,
    this.message,
    this.content,
    super.key,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? message;

  /// Shown under [message], e.g. a text field or option buttons.
  final Widget? content;

  /// Main action first.
  final List<ReefyDialogAction> actions;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Reveal(
          pop: true,
          offset: 0,
          duration: const Duration(milliseconds: 260),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: <Widget>[
              Container(
                margin: const EdgeInsets.only(top: 34),
                padding: const EdgeInsets.fromLTRB(20, 46, 20, 18),
                decoration: BoxDecoration(
                  color: ReefyColors.surface,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: color, width: 2.5),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: color.withValues(alpha: 0.25),
                      blurRadius: 30,
                    ),
                    const BoxShadow(
                      color: Color(0x99000000),
                      blurRadius: 24,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: ReefyColors.cream,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          height: 1.15,
                        ),
                      ),
                      if (message != null) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          message!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: ReefyColors.mist,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                      ],
                      if (content != null) ...<Widget>[
                        const SizedBox(height: 14),
                        content!,
                      ],
                      const SizedBox(height: 18),
                      for (var i = 0; i < actions.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(height: 8),
                        ChunkyButton(
                          label: actions[i].label,
                          icon: actions[i].icon,
                          tone: actions[i].tone,
                          height: i == 0 ? 54 : 48,
                          fontSize: i == 0 ? 18 : 16,
                          onPressed: actions[i].onPressed,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: ReefyColors.surface, width: 5),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: color.withValues(alpha: 0.5),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: Icon(icon, color: ReefyColors.ink, size: 34),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows a [ReefyDialog] over a dimmed night backdrop.
Future<T?> showReefyDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierColor: const Color(0xB30B1028),
    builder: builder,
  );
}

/// The game's text field: rounded, dark, sunny when focused.
InputDecoration reefyInputDecoration({String? errorText, String? hint}) {
  OutlineInputBorder border(Color color, [double width = 2]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    filled: true,
    fillColor: ReefyColors.inkDeep,
    hintText: hint,
    hintStyle: const TextStyle(color: ReefyColors.mist),
    errorText: errorText,
    errorStyle: const TextStyle(
      color: ReefyColors.coral,
      fontWeight: FontWeight.w800,
    ),
    counterStyle: const TextStyle(
      color: ReefyColors.mist,
      fontWeight: FontWeight.w700,
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    enabledBorder: border(ReefyColors.stroke),
    focusedBorder: border(ReefyColors.sun, 2.5),
    errorBorder: border(ReefyColors.coral),
    focusedErrorBorder: border(ReefyColors.coral, 2.5),
  );
}
