import 'package:flutter/widgets.dart';

import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/services/reefy_services.dart';

/// Provides the save, audio, and seams to every route.
class ReefyScope extends InheritedNotifier<PlayerProgress> {
  ReefyScope({required this.services, required super.child, super.key})
    : super(notifier: services.progress);

  final ReefyServices services;

  static ReefyServices of(BuildContext context) {
    final ReefyScope? scope = context
        .dependOnInheritedWidgetOfExactType<ReefyScope>();
    assert(scope != null, 'ReefyScope is missing above this widget');
    return scope!.services;
  }

  static ReefyServices? maybeOf(BuildContext context) {
    return context.getInheritedWidgetOfExactType<ReefyScope>()?.services;
  }

  /// Subscribes when the scope is present, and returns null when it is not.
  static ReefyServices? watch(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ReefyScope>()?.services;
  }
}
