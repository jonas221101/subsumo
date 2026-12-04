import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../state.dart';
import '../theme.dart';
import 'gefuehrter_fall_widget.dart';
import 'lernskript_page.dart';
import 'sortieraufgabe_widget.dart';
import 'visualisierung_widgets.dart';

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
                      _openSkript,
                    ),
                    ..._entries(
                      context,
                      'Geführter Fall / Sortieraufgabe',
                      Icons.account_tree_outlined,
                      modul.lernerlebnisse,
                      _openErlebnis,
                    ),
                    ..._entries(
                      context,
                      'Visualisierung',
                      Icons.schema_outlined,
                      modul.visualisierungen,
                      _openVisualisierung,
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
    Widget? Function(Map<String, dynamic> item) target,
  ) {
    final theme = Theme.of(context);
    return [
      for (final item in items)
        ListTile(
          key: ValueKey('neu-hier-${item['slug']}'),
          leading: Icon(icon, color: theme.colorScheme.onSurfaceVariant),
          title: Text(item['title'] as String),
          subtitle: Text(label),
          onTap: () {
            final page = target(item);
            if (page == null) return;
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
          },
        ),
    ];
  }

  static Widget _scaffold(Map<String, dynamic> item, Widget body) => Scaffold(
        appBar: AppBar(title: Text(item['title'] as String)),
        body: ReadableWidth(
          maxWidth: 860,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Spacing.xl),
            child: body,
          ),
        ),
      );

  static Map<String, dynamic> _data(Map<String, dynamic> item) =>
      {if (item['data'] is Map) ...Map<String, dynamic>.from(item['data'] as Map)};

  static Widget? _openSkript(Map<String, dynamic> item) =>
      LernskriptPage(slug: item['slug'] as String, skript: item);

  static Widget? _openErlebnis(Map<String, dynamic> item) {
    final data = _data(item);
    switch (item['type']) {
      case 'gefuehrter_fall':
        return _scaffold(
          item,
          GefuehrterFallWidget(erlebnis: {...data, 'slug': item['slug']}),
        );
      case 'sortieraufgabe':
        final schema = (data['schema_slug'] ?? item['schema_slug']) as String?;
        if (schema == null) return null;
        return _scaffold(item, SortieraufgabeWidget(schemaSlug: schema));
    }
    return null;
  }

  static Widget? _openVisualisierung(Map<String, dynamic> item) {
    final data = _data(item);
    final schema = item['schema_slug'] as String?;
    switch (item['type']) {
      case 'flussdiagramm':
        if (schema == null) return null;
        return _scaffold(item, FlussdiagrammWidget(schemaSlug: schema));
      case 'baum':
        if (schema == null) return null;
        return _scaffold(item, AnspruchsaufbauBaumWidget(schemaSlug: schema));
      case 'zeitstrahl':
        final punkte = data['punkte'];
        if (punkte is! List) return null;
        return _scaffold(
          item,
          ZeitstrahlWidget(punkte: punkte.cast<Map<String, dynamic>>()),
        );
    }
    return null;
  }
}
