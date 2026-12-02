import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../state.dart';
import '../theme.dart';

/// Themenuebersicht: Einstieg aus der Dashboard-Themenliste.
///
/// Zeigt den Abschnitt "Neu hier?" ausschliesslich, wenn fuer das Thema
/// Lernmodul-Inhalte vorliegen (Pilot-Themen, docs/34 Abschnitt 4). Alle
/// anderen Themen zeigen nur die Kopfzeile mit dem Kartenstand - kein
/// Leerzustand, kein toter Tab (AK4). Die Inhalte kommen aus dem lokalen
/// Cache von [AppState], nicht aus einem Netzaufruf (AK3).
class ThemaUebersichtPage extends StatelessWidget {
  const ThemaUebersichtPage({required this.topic, super.key});

  final Map<String, dynamic> topic;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);
    final typography = theme.extension<SubsumoTypography>()!;
    final slug = topic['slug'] as String?;
    final modul = slug == null ? null : app.lernModulFor(slug);
    final total = topic['cards_total'] as int? ?? 0;
    final mature = topic['cards_mature'] as int? ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(topic['title'] as String)),
      body: ReadableWidth(
        maxWidth: 860,
        child: ListView(
          padding: const EdgeInsets.all(Spacing.xl),
          children: [
            SubsumoPageHeader(
              eyebrow: 'Thema',
              title: topic['title'] as String,
              subtitle: '$mature von $total Karten reif',
            ),
            if (modul != null && !modul.isEmpty) ...[
              const SizedBox(height: Spacing.xl),
              Text('Neu hier?', style: typography.headingSmall),
              const SizedBox(height: Spacing.xs),
              Text(
                'Einstieg ins Thema, bevor du Karten lernst.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Spacing.md),
              SubsumoPanel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ..._entries(
                      context,
                      'Lernskript',
                      Icons.article_outlined,
                      modul.lernskripte,
                    ),
                    ..._entries(
                      context,
                      'Geführter Fall / Sortieraufgabe',
                      Icons.account_tree_outlined,
                      modul.lernerlebnisse,
                    ),
                    ..._entries(
                      context,
                      'Visualisierung',
                      Icons.schema_outlined,
                      modul.visualisierungen,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _entries(
    BuildContext context,
    String label,
    IconData icon,
    List<Map<String, dynamic>> items,
  ) {
    final theme = Theme.of(context);
    return [
      for (final item in items)
        ListTile(
          key: ValueKey('neu-hier-${item['slug']}'),
          leading: Icon(icon, color: theme.colorScheme.onSurfaceVariant),
          title: Text(item['title'] as String),
          subtitle: Text(label),
        ),
    ];
  }
}
