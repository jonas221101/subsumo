import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:subsumo/pages/gefuehrter_fall_widget.dart';
import 'package:subsumo/design/design.dart';
import 'package:subsumo/theme.dart';

const _fall = <String, dynamic>{
  'slug': 'x',
  'type': 'gefuehrter_fall',
  'intro': 'Preisschild im Schaufenster.',
  'start': 'k1',
  'knoten': [
    {
      'id': 'k1',
      'frage': 'Ist das ein Angebot?',
      'optionen': [
        {'text': 'Ja', 'feedback': 'Nicht ganz.', 'naechster': 'k2'},
        {'text': 'Nein', 'feedback': 'Richtig.', 'naechster': 'ende_ok'},
      ],
    },
    {
      'id': 'k2',
      'frage': 'Muss er jedem verkaufen?',
      'optionen': [
        {'text': 'Ja', 'feedback': 'Eben nicht.', 'naechster': 'ende_neu'},
        {'text': 'Nein', 'feedback': 'Genau.', 'naechster': 'ende_ok'},
      ],
    },
  ],
  'ende': {
    'ende_ok': {'ergebnis': 'bestanden', 'text': 'Geschafft.'},
    'ende_neu': {'ergebnis': 'wiederholen', 'text': 'Versuch es erneut.'},
  },
};

Widget _host(void Function(String)? onFinished) => MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: SingleChildScrollView(
          child: GefuehrterFallWidget(erlebnis: _fall, onFinished: onFinished),
        ),
      ),
    );

void main() {
  _ohneFeedbackMain();
  testWidgets('Verzweigung: Feedback, Weiter, Endknoten bestanden', (tester) async {
    String? result;
    await tester.pumpWidget(_host((r) => result = r));
    expect(find.text('Preisschild im Schaufenster.'), findsOneWidget);
    expect(find.text('Weiter'), findsNothing);

    await tester.tap(find.text('Ja'));
    await tester.pump();
    expect(find.textContaining('Nicht ganz.'), findsOneWidget);

    await tester.tap(find.text('Weiter'));
    await tester.pump();
    expect(find.text('Muss er jedem verkaufen?'), findsOneWidget);
    expect(find.text('Preisschild im Schaufenster.'), findsNothing);

    await tester.tap(find.text('Nein'));
    await tester.pump();
    await tester.tap(find.text('Weiter'));
    await tester.pump();
    expect(find.textContaining('Geschafft.'), findsOneWidget);
    expect(result, 'bestanden');
  });

  testWidgets('Endknoten wiederholen bietet Neustart', (tester) async {
    String? result;
    await tester.pumpWidget(_host((r) => result = r));
    await tester.tap(find.text('Ja'));
    await tester.pump();
    await tester.tap(find.text('Weiter'));
    await tester.pump();
    await tester.tap(find.text('Ja'));
    await tester.pump();
    await tester.tap(find.text('Weiter'));
    await tester.pump();
    expect(result, 'wiederholen');
    await tester.tap(find.text('Nochmal von vorn'));
    await tester.pump();
    expect(find.text('Ist das ein Angebot?'), findsOneWidget);
  });
}

void _ohneFeedbackMain() {
  testWidgets('Option ohne feedback: kein Feedback-Block, Weiter funktioniert', (tester) async {
    const fall = <String, dynamic>{
      'slug': 'y',
      'type': 'gefuehrter_fall',
      'start': 'k1',
      'knoten': [
        {
          'id': 'k1',
          'frage': 'Frage?',
          'optionen': [
            {'text': 'Ja', 'naechster': 'ende_ok'},
            {'text': 'Nein', 'feedback': '', 'naechster': 'ende_ok'},
          ],
        },
      ],
      'ende': {
        'ende_ok': {'ergebnis': 'bestanden', 'text': 'Geschafft.'},
      },
    };
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const Scaffold(
        body: SingleChildScrollView(child: GefuehrterFallWidget(erlebnis: fall)),
      ),
    ));
    await tester.tap(find.text('Ja'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(SubsumoFeedbackBlock), findsNothing);
    await tester.tap(find.text('Weiter'));
    await tester.pump();
    expect(find.textContaining('Geschafft.'), findsOneWidget);
  });
}
