import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../state.dart';
import 'schemata_page.dart' show splitNumeral;

/// Breite ab der der Zeitstrahl horizontal statt vertikal gezeichnet wird.
const double zeitstrahlBreitAb = 720;

/// Laedt die Schritte eines Schemas (oberste Ebene mit Kindern) ueber die
/// bestehende `/content/schemata`-API, sofern [steps] nicht vorgegeben ist.
class _SchemaStepsLoader extends StatefulWidget {
  const _SchemaStepsLoader({required this.schemaSlug, required this.steps, required this.builder});

  final String schemaSlug;
  final List<Map<String, dynamic>>? steps;
  final Widget Function(BuildContext, List<Map<String, dynamic>>) builder;

  @override
  State<_SchemaStepsLoader> createState() => _SchemaStepsLoaderState();
}

class _SchemaStepsLoaderState extends State<_SchemaStepsLoader> {
  List<Map<String, dynamic>>? _steps;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _steps = widget.steps;
    if (_steps == null) WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final all = await AppScope.of(context).api.schemata();
      final schema = all.where((s) => s['slug'] == widget.schemaSlug);
      if (schema.isEmpty) throw StateError('Schema nicht gefunden');
      final steps = ((schema.first['steps'] as List?) ?? const []).cast<Map<String, dynamic>>();
      if (steps.isEmpty) throw StateError('Schema ohne Schritte');
      if (mounted) setState(() => _steps = steps);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const SubsumoFeedbackBlock(
        severity: FeedbackSeverity.negative,
        message: 'Die Visualisierung konnte nicht geladen werden.',
        detail: 'Bitte versuche es erneut.',
      );
    }
    final steps = _steps;
    if (steps == null) return const Center(child: CircularProgressIndicator());
    return widget.builder(context, steps);
  }
}

/// Flussdiagramm (docs/34, 3.2): nur die Hauptebene des Schemas als
/// Kastenkette von oben nach unten mit Pfeilen.
class FlussdiagrammWidget extends StatelessWidget {
  const FlussdiagrammWidget({required this.schemaSlug, this.steps, super.key});

  final String schemaSlug;
  final List<Map<String, dynamic>>? steps;

  @override
  Widget build(BuildContext context) => _SchemaStepsLoader(
        schemaSlug: schemaSlug,
        steps: steps,
        builder: (context, steps) {
          final theme = Theme.of(context);
          return Semantics(
            label: 'Flussdiagramm der Prüfschritte',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
                      child: Icon(Icons.arrow_downward, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  SubsumoCard(
                    child: Text(
                      _plainLabel(steps[i], i),
                      style: theme.textTheme.titleSmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );
}

String _plainLabel(Map<String, dynamic> step, int index) {
  final (numeral, text) = splitNumeral(step['label'] as String, depth: 0, index: index);
  return '$numeral $text';
}

/// Anspruchsaufbau-Baum (docs/34, 3.2): vollstaendig eingerueckte Gliederung
/// inklusive aller Unterpunkte und `hinweis`-Texte.
class AnspruchsaufbauBaumWidget extends StatelessWidget {
  const AnspruchsaufbauBaumWidget({required this.schemaSlug, this.steps, super.key});

  final String schemaSlug;
  final List<Map<String, dynamic>>? steps;

  @override
  Widget build(BuildContext context) => _SchemaStepsLoader(
        schemaSlug: schemaSlug,
        steps: steps,
        builder: (context, steps) => Semantics(
          label: 'Anspruchsaufbau als Baum',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _nodes(context, steps, 0),
          ),
        ),
      );

  List<Widget> _nodes(BuildContext context, List<Map<String, dynamic>> steps, int depth) {
    final theme = Theme.of(context);
    final out = <Widget>[];
    for (var i = 0; i < steps.length; i++) {
      final step = steps[i];
      final hinweis = step['hinweis'] as String?;
      final children = (step['children'] as List?)?.cast<Map<String, dynamic>>();
      final (numeral, label) = splitNumeral(step['label'] as String, depth: depth, index: i);
      out.add(
        Padding(
          padding: EdgeInsets.only(left: depth * Spacing.xl, top: Spacing.xs),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (depth > 0)
                  Container(
                    width: 2,
                    margin: const EdgeInsets.only(right: Spacing.sm),
                    color: theme.colorScheme.outlineVariant,
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$numeral $label',
                        style: depth == 0 ? theme.textTheme.titleSmall : theme.textTheme.bodyMedium,
                      ),
                      if (hinweis != null)
                        Text(
                          hinweis,
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (children != null) out.addAll(_nodes(context, children, depth + 1));
    }
    return out;
  }
}

/// Zeitstrahl (docs/34, 2.3/3.2): Reihenfolge und Fristenlogik, keine
/// Kalenderdaten. Horizontal ab [zeitstrahlBreitAb], sonst vertikal.
class ZeitstrahlWidget extends StatelessWidget {
  const ZeitstrahlWidget({required this.punkte, super.key});

  /// Eintraege mit `label` und optionalem `hinweis`.
  final List<Map<String, dynamic>> punkte;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final breit = constraints.maxWidth >= zeitstrahlBreitAb;
        Widget marker(int i) => Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: theme.colorScheme.primary, shape: BoxShape.circle),
              child: Text('${i + 1}', style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onPrimary)),
            );
        Widget text(int i, {required CrossAxisAlignment align}) => Column(
              crossAxisAlignment: align,
              children: [
                Text(punkte[i]['label'] as String, style: theme.textTheme.titleSmall),
                if (punkte[i]['hinweis'] != null)
                  Text(
                    punkte[i]['hinweis'] as String,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
              ],
            );
        final line = theme.colorScheme.outlineVariant;
        return Semantics(
          label: 'Zeitstrahl',
          child: breit
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < punkte.length; i++)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              marker(i),
                              Expanded(child: Container(height: 2, color: i < punkte.length - 1 ? line : Colors.transparent)),
                            ]),
                            const SizedBox(height: Spacing.sm),
                            Padding(
                              padding: const EdgeInsets.only(right: Spacing.md),
                              child: text(i, align: CrossAxisAlignment.start),
                            ),
                          ],
                        ),
                      ),
                  ],
                )
              : Column(
                  children: [
                    for (var i = 0; i < punkte.length; i++)
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Column(children: [
                              marker(i),
                              Expanded(child: Container(width: 2, color: i < punkte.length - 1 ? line : Colors.transparent)),
                            ]),
                            const SizedBox(width: Spacing.md),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: Spacing.lg),
                                child: text(i, align: CrossAxisAlignment.start),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}
