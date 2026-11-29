import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Grown-ups')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<AgeMode>(
              segments: const [
                ButtonSegment(value: AgeMode.little, label: Text('Little ones')),
                ButtonSegment(value: AgeMode.big, label: Text('Big kids')),
              ],
              selected: {settings.mode},
              onSelectionChanged: (s) => settings.mode = s.first,
            ),
            const SizedBox(height: 12),
            Text(
              settings.mode == AgeMode.little
                  ? 'The marker stays inside the part of the picture where it '
                        'starts, and tracing is very forgiving.'
                  : 'The marker draws anywhere, mistakes and all, and tracing '
                        'needs more care.',
            ),
            const Divider(height: 32),
            SwitchListTile(
              title: const Text('Fill bucket'),
              subtitle: const Text('Colour a whole area with one tap'),
              value: settings.fillBucket,
              onChanged: (v) => settings.fillBucket = v,
            ),
            SwitchListTile(
              title: const Text('Sounds'),
              value: settings.sound,
              onChanged: (v) => settings.sound = v,
            ),
            SwitchListTile(
              title: const Text('Say letters and words'),
              value: settings.speech,
              onChanged: (v) => settings.speech = v,
            ),
          ],
        ),
      ),
    );
  }
}
