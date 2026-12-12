import 'package:go_router/go_router.dart';

import '../../../../routing/routing.dart';
import '../../../pairing/domain/entities/parent_profile_summary.dart';
import 'missed_dose_coordinator.dart';

final class RouterMissedDoseNavigator implements MissedDoseNavigator {
  const RouterMissedDoseNavigator(this._router);

  final GoRouter _router;

  @override
  void showParentsList() => _router.go(Routes.parentsList);

  @override
  void showParentDetail(ParentProfileSummary parent) =>
      _router.push<void>(Routes.parentDetail(parent.id), extra: parent);
}
