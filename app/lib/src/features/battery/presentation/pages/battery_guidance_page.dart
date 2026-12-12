import 'package:material_ui/material_ui.dart';

import '../bloc/battery_guidance_bloc.dart';
import '../widgets/battery_guidance.dart';

class BatteryGuidancePage extends StatelessWidget {
  const BatteryGuidancePage({super.key, this.bloc});

  final BatteryGuidanceBloc? bloc;

  @override
  Widget build(BuildContext context) {
    return BatteryGuidance(
      bloc: bloc,
      onDone: () => Navigator.of(context).maybePop(),
    );
  }
}
