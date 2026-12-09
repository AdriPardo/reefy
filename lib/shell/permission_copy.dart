import 'package:material_ui/material_ui.dart';

import 'package:reefy/services/permission_flow.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';

/// What a permission card says and how it looks, on the splash and in the
/// menu when the question comes back later.
class PermissionCopy {
  const PermissionCopy({
    required this.icon,
    required this.tint,
    required this.title,
    required this.body,
    required this.yes,
  });

  factory PermissionCopy.of(Strings s, PermissionKind kind) {
    return switch (kind) {
      PermissionKind.analytics => PermissionCopy(
        icon: Icons.insights_rounded,
        tint: ReefyColors.sun,
        title: s.analyticsPermissionTitle,
        body: s.analyticsPermissionBody,
        yes: s.consentYes,
      ),
      PermissionKind.notifications => PermissionCopy(
        icon: Icons.notifications_active_rounded,
        tint: ReefyColors.coral,
        title: s.notificationsPermissionTitle,
        body: s.notificationsPermissionBody,
        yes: s.notificationsPermissionYes,
      ),
      PermissionKind.ads => PermissionCopy(
        icon: Icons.volunteer_activism_rounded,
        tint: ReefyColors.mint,
        title: s.adsPermissionTitle,
        body: s.adsPermissionBody,
        yes: s.permissionContinue,
      ),
    };
  }

  final IconData icon;
  final Color tint;
  final String title;
  final String body;
  final String yes;
}
