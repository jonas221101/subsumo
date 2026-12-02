import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../state.dart';
import 'schemata_page.dart' show splitNumeral;

/// Mischt [original] so, dass das Ergebnis (bei mehr als einem Element) nie
/// der Originalreihenfolge entspricht.
List<T> shuffleDifferent<T>(List<T> original, Random random) {
  final list = List<T>.of(original);
  if (list.length < 2) return list;
  for (var attempt = 0; attempt < 20; attempt++) {
    list.shuffle(random);
    if (!_sameOrder(list, original)) return list;
  }
  // Deterministischer Fallback: um eins rotieren.
  return [...original.skip(1), original.first];
}

bool _sameOrder<T>(List<T> a, List<T> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Sortieraufgabe (docs/34-lernmodul-neue-themen.md, Abschnitt 3.2): Die
/// Schritte der obersten Ebene eines Schemas werden gemischt und per Drag
/// oder Auf-/Ab-Buttons in die richtige Reihenfolge gebracht.
///
/// Bewusst nur nach [schemaSlug] parametrisiert, damit der spaetere
/// Reihenfolge-Drill (docs/03-roadmap.md, M2) dieselbe Komponente fuer
/// beliebige Schemata nutzen kann. Ohne [steps] wird das Schema ueber die
/// bestehende `/content/schemata`-API geladen.
///
/// Kein Druck durch Design: Eine falsche Reihenfolge ist ein sachlicher
/// Hinweis (welche Positionen stimmen), keine Sperre; beliebig oft pruefbar.
class SortieraufgabeWidget extends StatefulWidget {
  const SortieraufgabeWidget({
    required this.schemaSlug,
    this.steps,
    this.random,
    this.onSolved,
    super.key,
  });

  final String schemaSlug;

  /// Vorgeladene Schritte der obersten Ebene (Tests, Offline-Cache).
  final List<Map<String, dynamic>>? steps;

  /// Injizierbar fuer deterministische Tests.
  final Random? random;

  final VoidCallback? onSolved;

  @override
  State<SortieraufgabeWidget> createState() => _SortieraufgabeWidgetState();
}

class _SortieraufgabeWidgetState extends State<SortieraufgabeWidget> {
  List<String> _correct = [];
  List<String> _order = [];
  bool _loading = true;
  bool _failed = false;
  List<bool>? _result; // pro Position richtig/falsch nach dem Pruefen

  late final Random _random = widget.random ?? Random();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      var steps = widget.steps;
      if (steps == null) {
        final all = await AppScope.of(context).api.schemata();
        final schema = all.where((s) => s['slug'] == widget.schemaSlug);
        if (schema.isEmpty) throw StateError('Schema nicht gefunden');
        steps = ((schema.first['steps'] as List?) ?? const []).cast<Map<String, dynamic>>();
      }
      final labels = [for (final s in steps) s['label'] as String];
      if (labels.isEmpty) throw StateError('Schema ohne Schritte');
      if (mounted) {
        setState(() {
          _correct = labels;
          _order = shuffleDifferent(labels, _random);
          _result = null;
        });
      }
    } on Object {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _move(int from, int to) {
    if (to < 0 || to >= _order.length) return;
    setState(() {
      final item = _order.removeAt(from);
      _order.insert(to, item);
      _result = null;
    });
  }

  void _check() {
    final result = [for (var i = 0; i < _order.length; i++) _order[i] == _correct[i]];
    setState(() => _result = result);
    if (result.every((r) => r)) widget.onSolved?.call();
  }

  void _reshuffle() => setState(() {
        _order = shuffleDifferent(_correct, _random);
        _result = null;
      });

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return const SubsumoFeedbackBlock(
        severity: FeedbackSeverity.negative,
        message: 'Die Sortieraufgabe konnte nicht geladen werden.',
        detail: 'Bitte versuche es erneut.',
      );
    }
    final result = _result;
    final solved = result != null && result.every((r) => r);
    final correctCount = result?.where((r) => r).length ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Bring die Prüfschritte in die richtige Reihenfolge. '
          'Ziehe sie oder nutze die Pfeil-Buttons.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: Spacing.lg),
        Flexible(
          child: ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: _order.length,
            onReorderItem: (oldIndex, newIndex) => _move(oldIndex, newIndex),
            itemBuilder: (context, i) => _StepTile(
              key: ValueKey(_order[i]),
              index: i,
              label: _order[i],
              correct: result?[i],
              isFirst: i == 0,
              isLast: i == _order.length - 1,
              onUp: () => _move(i, i - 1),
              onDown: () => _move(i, i + 1),
            ),
          ),
        ),
        const SizedBox(height: Spacing.lg),
        if (result != null) ...[
          SubsumoFeedbackBlock(
            severity: solved ? FeedbackSeverity.positive : FeedbackSeverity.hint,
            message: solved
                ? 'Richtig – das ist die Reihenfolge der Prüfung.'
                : '$correctCount von ${_order.length} Schritten stehen an der richtigen Stelle.',
            detail: solved ? null : 'Die übrigen sind markiert. Du kannst beliebig oft neu prüfen.',
          ),
          const SizedBox(height: Spacing.lg),
        ],
        Wrap(
          spacing: Spacing.md,
          runSpacing: Spacing.sm,
          children: [
            SubsumoButton.primary(label: 'Prüfen', onPressed: solved ? null : _check),
            SubsumoButton.secondary(label: 'Neu mischen', onPressed: _reshuffle),
          ],
        ),
      ],
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.index,
    required this.label,
    required this.correct,
    required this.isFirst,
    required this.isLast,
    required this.onUp,
    required this.onDown,
    super.key,
  });

  final int index;
  final String label;
  final bool? correct;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onUp;
  final VoidCallback onDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Original-Nummerierung ("I. ...") wuerde die Loesung verraten.
    final (_, text) = splitNumeral(label, depth: 0, index: index);
    final status = switch (correct) {
      true => (Icons.check_circle_outline, theme.colorScheme.primary, 'richtige Position'),
      false => (Icons.error_outline, theme.colorScheme.error, 'falsche Position'),
      null => null,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: SubsumoCard(
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.all(Spacing.sm),
                child: Icon(Icons.drag_indicator),
              ),
            ),
            if (status != null) ...[
              Icon(status.$1, color: status.$2, semanticLabel: status.$3),
              const SizedBox(width: Spacing.sm),
            ],
            Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
            IconButton(
              tooltip: 'Nach oben: $text',
              icon: const Icon(Icons.arrow_upward),
              onPressed: isFirst ? null : onUp,
            ),
            IconButton(
              tooltip: 'Nach unten: $text',
              icon: const Icon(Icons.arrow_downward),
              onPressed: isLast ? null : onDown,
            ),
          ],
        ),
      ),
    );
  }
}
