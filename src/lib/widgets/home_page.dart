import 'package:flutter/material.dart';

/// Home dashboard for the Classic tab layout.
///
/// This is intentionally a navigation surface: weather radar, APRS weather
/// requests, maps, messages, and radio controls continue to use their existing
/// Classic screens and implementations.
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onNavigate});

  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Welcome to Reach.beta', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 6),
            Text(
              'Your radio, APRS activity, maps, and weather tools in one place.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            _HomeFeatureCard(
              icon: Icons.cloud_outlined,
              title: 'Weather',
              description:
                  'Open the existing weather radar on the Map, or go to APRS to request a local report through WXBOT.',
              primaryLabel: 'Open weather radar',
              onPrimary: () => onNavigate('Map'),
              secondaryLabel: 'APRS weather report',
              onSecondary: () => onNavigate('APRS'),
              prominent: true,
            ),
            const SizedBox(height: 20),
            Text('Quick access', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: wide ? 3 : 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: wide ? 2.0 : 1.55,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _HomeShortcut(
                  icon: Icons.radio,
                  title: 'Radio',
                  subtitle: 'Connect and control',
                  onTap: () => onNavigate('Radio'),
                ),
                _HomeShortcut(
                  icon: Icons.forum_outlined,
                  title: 'APRS',
                  subtitle: 'Messages and stations',
                  onTap: () => onNavigate('APRS'),
                ),
                _HomeShortcut(
                  icon: Icons.map_outlined,
                  title: 'Map',
                  subtitle: 'Stations and radar layers',
                  onTap: () => onNavigate('Map'),
                ),
                _HomeShortcut(
                  icon: Icons.graphic_eq,
                  title: 'Audio',
                  subtitle: 'Audio tools',
                  onTap: () => onNavigate('Audio'),
                ),
                _HomeShortcut(
                  icon: Icons.receipt_long_outlined,
                  title: 'Packets',
                  subtitle: 'Packet activity',
                  onTap: () => onNavigate('Packets'),
                ),
                _HomeShortcut(
                  icon: Icons.contacts_outlined,
                  title: 'Contacts',
                  subtitle: 'Your address book',
                  onTap: () => onNavigate('Contacts'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _HomeFeatureCard extends StatelessWidget {
  const _HomeFeatureCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
    this.prominent = false,
  });

  final IconData icon;
  final String title;
  final String description;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String secondaryLabel;
  final VoidCallback onSecondary;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 28, color: scheme.primary),
                const SizedBox(width: 10),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 8),
            Text(description),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onPrimary,
                  icon: const Icon(Icons.radar),
                  label: Text(primaryLabel),
                ),
                OutlinedButton(
                  onPressed: onSecondary,
                  child: Text(secondaryLabel),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeShortcut extends StatelessWidget {
  const _HomeShortcut({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: scheme.primary, size: 25),
              const SizedBox(height: 8),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
