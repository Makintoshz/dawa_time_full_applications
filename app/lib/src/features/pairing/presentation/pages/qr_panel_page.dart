import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../localization/localization.dart';
import '../bloc/qr_panel_bloc.dart';
import '../widgets/qr_panel.dart';

class QrPanelPage extends StatelessWidget {
  const QrPanelPage({super.key, this.bloc});

  final QrPanelBloc? bloc;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.addFollower)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: QrPanel(
              bloc: bloc,
              onClaimed: (_) {
                final navigator = Navigator.of(context);
                if (navigator.canPop()) navigator.pop();
              },
            ),
          ),
        ),
      ),
    );
  }
}
