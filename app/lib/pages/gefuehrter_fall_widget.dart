import 'package:material_ui/material_ui.dart';

import '../design/design.dart';

/// Gefuehrter Mini-Fall (docs/34-lernmodul-neue-themen.md, Abschnitt 2.2 b1 /
/// 3.2): Knoten-fuer-Knoten-Player mit Buttons statt Freitext. Nach jeder
/// Wahl erscheint das Feedback der Option als [SubsumoFeedbackBlock]; erst
/// dann geht es per "Weiter" zum naechsten Knoten oder Endknoten.
///
/// Kein Druck durch Design: Jede Option fuehrt weiter, der Endknoten
/// `wiederholen` ist ein sachlicher Hinweis mit Neustart-Button.
class GefuehrterFallWidget extends StatefulWidget {
  const GefuehrterFallWidget({required this.erlebnis, this.onFinished, super.key});

  /// Ein `lernerlebnisse`-Eintrag mit `type: gefuehrter_fall`.
  final Map<String, dynamic> erlebnis;

  /// Wird mit dem `ergebnis` des Endknotens (`bestanden`/`wiederholen`) gerufen.
  final void Function(String ergebnis)? onFinished;

  @override
  State<GefuehrterFallWidget> createState() => _GefuehrterFallWidgetState();
}

class _GefuehrterFallWidgetState extends State<GefuehrterFallWidget> {
  late String _current;
  Map<String, dynamic>? _chosen; // gewaehlte Option des aktuellen Knotens

  Map<String, dynamic> get _knoten =>
      {for (final k in (widget.erlebnis['knoten'] as List).cast<Map<String, dynamic>>()) k['id'] as String: k};

  Map<String, dynamic> get _ende => ((widget.erlebnis['ende'] as Map?) ?? const {}).cast<String, dynamic>();

  @override
  void initState() {
    super.initState();
    _current = widget.erlebnis['start'] as String;
  }

  void _restart() => setState(() {
        _current = widget.erlebnis['start'] as String;
        _chosen = null;
      });

  void _next() {
    final target = _chosen!['naechster'] as String;
    setState(() {
      _current = target;
      _chosen = null;
    });
    final end = _ende[target];
    if (end is Map) widget.onFinished?.call(end['ergebnis'] as String);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final end = _ende[_current];
    final knoten = _knoten[_current];
    final children = <Widget>[];

    if (_current == widget.erlebnis['start']) {
      final intro = widget.erlebnis['intro'] as String?;
      if (intro != null) {
        children.add(Text(intro, style: theme.textTheme.bodyMedium));
        children.add(const SizedBox(height: Spacing.lg));
      }
    }

    if (end is Map) {
      final bestanden = end['ergebnis'] == 'bestanden';
      children
        ..add(SubsumoFeedbackBlock(
          severity: bestanden ? FeedbackSeverity.positive : FeedbackSeverity.hint,
          message: end['text'] as String,
        ))
        ..add(const SizedBox(height: Spacing.lg))
        ..add(Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(onPressed: _restart, child: const Text('Nochmal von vorn')),
        ));
    } else if (knoten != null) {
      final optionen = (knoten['optionen'] as List).cast<Map<String, dynamic>>();
      children.add(Text(knoten['frage'] as String, style: theme.textTheme.titleMedium));
      children.add(const SizedBox(height: Spacing.md));
      for (final o in optionen) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: Spacing.sm),
          child: OutlinedButton(
            onPressed: _chosen == null ? () => setState(() => _chosen = o) : null,
            child: Align(alignment: Alignment.centerLeft, child: Text(o['text'] as String)),
          ),
        ));
      }
      final chosen = _chosen;
      if (chosen != null) {
        final feedback = (chosen['feedback'] as String?)?.trim() ?? '';
        children
          ..addAll(feedback.isEmpty
              ? const <Widget>[]
              : <Widget>[
                  const SizedBox(height: Spacing.sm),
                  SubsumoFeedbackBlock(
                    severity: FeedbackSeverity.neutral,
                    message: feedback,
                  ),
                ])
          ..add(const SizedBox(height: Spacing.md))
          ..add(Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(onPressed: _next, child: const Text('Weiter')),
          ));
      }
    } else {
      children.add(const SubsumoFeedbackBlock(
        severity: FeedbackSeverity.negative,
        message: 'Dieser Fall konnte nicht dargestellt werden.',
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }
}
