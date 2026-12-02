import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../state.dart';
import 'schemata_page.dart' show splitNumeral;

/// Normalisiert eine Freitext-Antwort fuer den Luecken-Vergleich.
String normalizeAntwort(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Lernskript-Seite (docs/34-lernmodul-neue-themen.md, Abschnitt 3.2).
///
/// Zeigt die Abschnitte sequenziell. Ein `checkpoint` (Luecke oder Frage)
/// erscheint inline; "Weiter" wird erst nach einer Antwort frei - eine
/// falsche Antwort sperrt nichts (Zweck ist Aktivierung, nicht Pruefung).
/// Erzeugt keinen Review-/Fortschrittseintrag (Abschnitt 3.3).
class LernskriptPage extends StatefulWidget {
  const LernskriptPage({
    required this.slug,
    this.skript,
    this.cards,
    this.schemata,
    super.key,
  });

  final String slug;

  /// Vorgeladene Daten (Tests, Offline-Cache); sonst ueber die API geladen.
  final Map<String, dynamic>? skript;
  final List<Map<String, dynamic>>? cards;
  final List<Map<String, dynamic>>? schemata;

  @override
  State<LernskriptPage> createState() => _LernskriptPageState();
}

class _LernskriptPageState extends State<LernskriptPage> {
  Map<String, dynamic>? _skript;
  List<Map<String, dynamic>>? _cards;
  List<Map<String, dynamic>>? _schemata;
  bool _loading = true;
  bool _failed = false;
  int _current = 0;
  final Set<int> _answered = {};

  @override
  void initState() {
    super.initState();
    _skript = widget.skript;
    _cards = widget.cards;
    _schemata = widget.schemata;
    if (_skript != null) {
      _loading = false;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final all = await AppScope.of(context).api.lernskripte();
      final hit = all.where((s) => s['slug'] == widget.slug);
      if (hit.isEmpty) throw StateError('Lernskript nicht gefunden');
      if (mounted) setState(() => _skript = hit.first);
    } on Object {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _abschnitte =>
      ((_skript?['abschnitte'] as List?) ?? const []).cast<Map<String, dynamic>>();

  Future<void> _openCard(String slug) async {
    try {
      _cards ??= await AppScope.of(context).api.contentCards();
    } on Object {
      _cards = null;
    }
    if (!mounted) return;
    final hit = _cards?.where((c) => c['slug'] == slug);
    final card = (hit == null || hit.isEmpty) ? null : hit.first;
    await _showSheet(
      title: card == null ? 'Karte nicht verfügbar' : 'Karte',
      children: card == null
          ? [const Text('Die Karte konnte nicht geladen werden.')]
          : [
              Text(card['front'] as String, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: Spacing.md),
              Text(card['back'] as String),
            ],
    );
  }

  Future<void> _openSchema(String slug) async {
    try {
      _schemata ??= await AppScope.of(context).api.schemata();
    } on Object {
      _schemata = null;
    }
    if (!mounted) return;
    final hit = _schemata?.where((s) => s['slug'] == slug);
    final schema = (hit == null || hit.isEmpty) ? null : hit.first;
    await _showSheet(
      title: schema == null ? 'Schema nicht verfügbar' : schema['title'] as String,
      children: schema == null
          ? [const Text('Das Schema konnte nicht geladen werden.')]
          : _stepWidgets(((schema['steps'] as List?) ?? const []).cast<Map<String, dynamic>>(), 0),
    );
  }

  List<Widget> _stepWidgets(List<Map<String, dynamic>> steps, int depth) {
    final out = <Widget>[];
    for (var i = 0; i < steps.length; i++) {
      final (numeral, label) = splitNumeral(steps[i]['label'] as String, depth: depth, index: i);
      out.add(Padding(
        padding: EdgeInsets.only(left: depth * Spacing.lg, top: Spacing.xs),
        child: Text('$numeral $label'),
      ));
      final children = (steps[i]['children'] as List?)?.cast<Map<String, dynamic>>();
      if (children != null) out.addAll(_stepWidgets(children, depth + 1));
    }
    return out;
  }

  Future<void> _showSheet({required String title, required List<Widget> children}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: Spacing.md),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = (_skript?['title'] as String?) ?? 'Lernskript';
    return Scaffold(
      appBar: AppBar(title: Text(title, overflow: TextOverflow.ellipsis)),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed || _skript == null) {
      return Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SubsumoFeedbackBlock(
              severity: FeedbackSeverity.negative,
              message: 'Das Lernskript konnte nicht geladen werden.',
              detail: 'Bitte versuche es erneut.',
            ),
            const SizedBox(height: Spacing.md),
            SubsumoButton.secondary(label: 'Erneut laden', onPressed: _load),
          ],
        ),
      );
    }
    final abschnitte = _abschnitte;
    final theme = Theme.of(context);
    final last = _current >= abschnitte.length - 1;
    return ListView(
      padding: const EdgeInsets.all(Spacing.lg),
      children: [
        for (var i = 0; i <= _current && i < abschnitte.length; i++)
          _AbschnittView(
            key: ValueKey('abschnitt-$i'),
            index: i,
            total: abschnitte.length,
            abschnitt: abschnitte[i],
            onCard: _openCard,
            onSchema: _openSchema,
            onAnswered: () => setState(() => _answered.add(i)),
          ),
        const SizedBox(height: Spacing.md),
        if (abschnitte.isEmpty)
          const Text('Dieses Lernskript hat noch keine Abschnitte.')
        else if (last)
          Text(
            _canAdvance ? 'Ende des Lernskripts.' : 'Beantworte die Frage, um fertig zu werden.',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: SubsumoButton.primary(
              label: 'Weiter',
              icon: Icons.arrow_downward,
              onPressed: _canAdvance ? () => setState(() => _current++) : null,
            ),
          ),
      ],
    );
  }

  bool get _canAdvance {
    final cp = _abschnitte.isEmpty ? null : _abschnitte[_current]['checkpoint'];
    return cp == null || _answered.contains(_current);
  }
}

class _AbschnittView extends StatelessWidget {
  const _AbschnittView({
    required this.index,
    required this.total,
    required this.abschnitt,
    required this.onCard,
    required this.onSchema,
    required this.onAnswered,
    super.key,
  });

  final int index;
  final int total;
  final Map<String, dynamic> abschnitt;
  final void Function(String) onCard;
  final void Function(String) onSchema;
  final VoidCallback onAnswered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardSlugs = ((abschnitt['card_slugs'] as List?) ?? const []).cast<String>();
    final schemaSlug = abschnitt['schema_slug'] as String?;
    final checkpoint = abschnitt['checkpoint'] as Map<String, dynamic>?;
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Abschnitt ${index + 1} von $total',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: Spacing.xs),
          Text(abschnitt['titel'] as String, style: theme.textTheme.titleLarge),
          const SizedBox(height: Spacing.md),
          for (final para in (abschnitt['text'] as String).split(RegExp(r'\n\s*\n')))
            if (para.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.sm),
                child: Text(para.trim().replaceAll(RegExp(r'\s*\n\s*'), ' ')),
              ),
          if (cardSlugs.isNotEmpty || schemaSlug != null) ...[
            const SizedBox(height: Spacing.sm),
            Wrap(
              spacing: Spacing.sm,
              runSpacing: Spacing.sm,
              children: [
                for (final c in cardSlugs)
                  SubsumoChip.action(
                    label: 'Karte: $c',
                    icon: Icons.style_outlined,
                    onPressed: () => onCard(c),
                  ),
                if (schemaSlug != null)
                  SubsumoChip.action(
                    label: 'Schema: $schemaSlug',
                    icon: Icons.account_tree_outlined,
                    onPressed: () => onSchema(schemaSlug),
                  ),
              ],
            ),
          ],
          if (checkpoint != null) ...[
            const SizedBox(height: Spacing.lg),
            CheckpointInlineWidget(checkpoint: checkpoint, onAnswered: onAnswered),
          ],
        ],
      ),
    );
  }
}

/// Inline-Checkpoint: `luecke` (Freitext gegen `antworten`) oder `frage`
/// (Auswahl, `optionen`/`richtig`). Jede Antwort schaltet "Weiter" frei;
/// falsche Antworten erhalten einen sachlichen Hinweis und sind beliebig
/// oft korrigierbar.
class CheckpointInlineWidget extends StatefulWidget {
  const CheckpointInlineWidget({required this.checkpoint, required this.onAnswered, super.key});

  final Map<String, dynamic> checkpoint;
  final VoidCallback onAnswered;

  @override
  State<CheckpointInlineWidget> createState() => _CheckpointInlineWidgetState();
}

class _CheckpointInlineWidgetState extends State<CheckpointInlineWidget> {
  final _controller = TextEditingController();
  bool? _correct; // null = noch nicht beantwortet
  int? _picked;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isLuecke => widget.checkpoint['type'] == 'luecke';

  void _submitLuecke() {
    final given = normalizeAntwort(_controller.text);
    if (given.isEmpty) return;
    final accepted = ((widget.checkpoint['antworten'] as List?) ?? const [])
        .cast<String>()
        .map(normalizeAntwort);
    setState(() => _correct = accepted.contains(given));
    widget.onAnswered();
  }

  void _pick(int i) {
    setState(() {
      _picked = i;
      _correct = i == widget.checkpoint['richtig'];
    });
    widget.onAnswered();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final frage = widget.checkpoint['frage'] as String;
    final correct = _correct;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kurz überlegt', style: theme.textTheme.labelLarge),
            const SizedBox(height: Spacing.sm),
            Text(frage),
            const SizedBox(height: Spacing.md),
            if (_isLuecke) ...[
              SubsumoTextField(
                label: 'Deine Antwort',
                controller: _controller,
                onFieldSubmitted: (_) => _submitLuecke(),
              ),
              const SizedBox(height: Spacing.sm),
              SubsumoButton.secondary(label: 'Prüfen', onPressed: _submitLuecke),
            ] else
              for (final (i, opt) in ((widget.checkpoint['optionen'] as List?) ?? const []).cast<String>().indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: Spacing.sm),
                  child: SizedBox(
                    width: double.infinity,
                    child: _picked == i
                        ? SubsumoButton.primary(label: opt, onPressed: () => _pick(i))
                        : SubsumoButton.secondary(label: opt, onPressed: () => _pick(i)),
                  ),
                ),
            if (correct != null) ...[
              const SizedBox(height: Spacing.md),
              SubsumoFeedbackBlock(
                severity: correct ? FeedbackSeverity.positive : FeedbackSeverity.hint,
                message: correct ? 'Richtig.' : 'Noch nicht ganz.',
                detail: correct ? null : _hint(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _hint() {
    if (_isLuecke) {
      final a = ((widget.checkpoint['antworten'] as List?) ?? const []).cast<String>();
      return a.isEmpty ? 'Lies den Abschnitt noch einmal.' : 'Gesucht war: ${a.first}. Du kannst trotzdem weiterlesen.';
    }
    final opts = ((widget.checkpoint['optionen'] as List?) ?? const []).cast<String>();
    final r = widget.checkpoint['richtig'];
    return r is int && r >= 0 && r < opts.length
        ? 'Richtig wäre: ${opts[r]}. Du kannst trotzdem weiterlesen.'
        : 'Du kannst trotzdem weiterlesen.';
  }
}
