import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:subsumo/pages/lernskript_page.dart';
import 'package:subsumo/theme.dart';

const _skript = {
  'slug': 's',
  'title': 'Testskript',
  'abschnitte': [
    {
      'titel': 'Eins',
      'text': 'Erster Absatz.\n\nZweiter Absatz.',
      'card_slugs': ['k1'],
      'checkpoint': {
        'type': 'luecke',
        'frage': 'Eine ___ Erklärung.',
        'antworten': ['private', 'privaten'],
      },
    },
    {
      'titel': 'Zwei',
      'text': 'Text zwei.',
      'checkpoint': {
        'type': 'frage',
        'frage': 'Angebot?',
        'optionen': ['Ja', 'Nein'],
        'richtig': 1,
      },
    },
    {'titel': 'Drei', 'text': 'Text drei.'},
  ],
};

const _cards = [
  {'slug': 'k1', 'front': 'Vorderseite K1', 'back': 'Rückseite K1'},
];

Widget _host() => MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const LernskriptPage(slug: 's', skript: _skript, cards: _cards, schemata: []),
    );

bool _weiterEnabled(WidgetTester t) =>
    t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Weiter', skipOffstage: false)).onPressed != null;

void main() {
  test('normalizeAntwort ignoriert Gross-/Kleinschreibung und Leerraum', () {
    expect(normalizeAntwort('  PriVate \n'), 'private');
  });

  testWidgets('Weiter ist bis zur Antwort gesperrt, falsche Antwort entsperrt trotzdem', (t) async {
    await t.pumpWidget(_host());
    expect(find.text('Eins'), findsOneWidget);
    expect(find.text('Zwei'), findsNothing);
    expect(_weiterEnabled(t), isFalse);

    await t.enterText(find.byType(TextFormField), 'falsch');
    await t.tap(find.text('Prüfen'));
    await t.pump();
    expect(find.text('Noch nicht ganz.'), findsOneWidget);
    expect(_weiterEnabled(t), isTrue);

    await t.enterText(find.byType(TextFormField), ' Private ');
    await t.tap(find.text('Prüfen'));
    await t.pump();
    expect(find.text('Richtig.'), findsOneWidget);
  });

  testWidgets('Sequenz: Weiter blendet naechsten Abschnitt ein, Frage-Checkpoint', (t) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_host());
    await t.enterText(find.byType(TextFormField), 'private');
    await t.tap(find.text('Prüfen'));
    await t.pump();
    await t.ensureVisible(find.text('Weiter'));
    await t.tap(find.text('Weiter'));
    await t.pumpAndSettle();
    expect(find.text('Zwei'), findsOneWidget);
    expect(_weiterEnabled(t), isFalse);

    await t.ensureVisible(find.text('Ja'));
    await t.tap(find.text('Ja'));
    await t.pump();
    expect(find.text('Noch nicht ganz.'), findsOneWidget);
    expect(_weiterEnabled(t), isTrue);
    await t.ensureVisible(find.text('Weiter'));
    await t.tap(find.text('Weiter'));
    await t.pumpAndSettle();
    expect(find.text('Drei'), findsOneWidget);
    expect(find.text('Ende des Lernskripts.'), findsOneWidget);
  });

  testWidgets('Karten-Chip oeffnet die Karte', (t) async {
    await t.pumpWidget(_host());
    await t.tap(find.text('Karte: k1'));
    await t.pumpAndSettle();
    expect(find.text('Vorderseite K1'), findsOneWidget);
    expect(find.text('Rückseite K1'), findsOneWidget);
  });
}
