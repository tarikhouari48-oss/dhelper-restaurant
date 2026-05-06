import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLocale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);

    const languages = [
      ('Español', Locale('es')),
      ('English', Locale('en')),
      ('Français', Locale('fr')),
      ('العربية', Locale('ar')),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          _SectionHeader('APARIENCIA'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto), label: Text('Auto')),
                ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode), label: Text('Claro')),
                ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode), label: Text('Oscuro')),
              ],
              selected: {themeMode},
              onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).state = s.first,
            ),
          ),
          const Divider(),
          _SectionHeader('IDIOMA'),
          ...languages.map(
            (lang) => RadioListTile<Locale>(
              title: Text(lang.$1),
              value: lang.$2,
              groupValue: currentLocale,
              onChanged: (v) => ref.read(localeProvider.notifier).state = v!,
            ),
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.storefront_rounded, color: Color(0xFFFF6A00)),
            title: Text('D-helper Restaurante'),
            subtitle: Text('Delivery partner for restaurants · v1.0'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey)),
      );
}
