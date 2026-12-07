import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';

/// Layar Buat/Tangkap. Sprint 1: placeholder.
/// Buat manual → Sprint 2 (US-2.5); Tangkap Teks → Sprint 5 (US-2.1).
class CreateScreen extends StatelessWidget {
  const CreateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Buat pengingat')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            'Tangkap teks, suara, dan foto segera hadir.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      ),
    );
  }
}
