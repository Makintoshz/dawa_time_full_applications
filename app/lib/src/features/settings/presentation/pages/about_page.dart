import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../localization/localization.dart';
import '../../domain/services/app_version_source.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({super.key, this.versionSource});

  final AppVersionSource? versionSource;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  late final Future<String?> _version = _read();

  Future<String?> _read() async {
    try {
      return await (widget.versionSource ?? sl<AppVersionSource>()).version();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutEntry)),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.medication_outlined,
                  size: AppSpacing.s7 * 2,
                  color: AppColors.primary,
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  l10n.appTitle,
                  key: const Key('about_app_name'),
                  style: AppTypography.headline,
                ),
                const SizedBox(height: AppSpacing.s2),
                FutureBuilder<String?>(
                  future: _version,
                  builder: (context, snapshot) => switch (snapshot.data) {
                    final String version => Text(
                      l10n.aboutVersion(version),
                      key: const Key('about_version'),
                      style: AppTypography.body.copyWith(
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    _ => const SizedBox.shrink(),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
