import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:subsumo/pages/sortieraufgabe_widget.dart';
import 'package:subsumo/theme.dart';

const _steps = [
  {'label': 'I. Zulässigkeit'},
  {'label': 'II. Begründetheit'},
  {'label': 'III. Ergebnis'},
];

Widget _host({VoidCallback? onSolved}) => MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: SingleChildScrollView(
          child: SortieraufgabeWidget(
            schemaSlug: 'x',
            steps: _steps,
            random: Random(1),
            onSolved: onSolved,
          ),
        ),
      ),
    );

List<String> _shown(WidgetTester t) => [
      for (final s in ['Zulässigkeit', 'Begründetheit', 'Ergebnis'])
        if (find.text(s).evaluate().isNotEmpty) s
    ]..sort((a, b) => t.getTopLeft(find.text(a)).dy.compareTo(t.getTopLeft(find.text(b)).dy));

void main() {
  test('shuffleDifferent liefert nie die Originalreihenfolge', () {
    for (var seed = 0; seed < 50; seed++) {
      expect(shuffleDifferent([1, 2, 3], Random(seed)), isNot([1, 2, 3]));
    }
    expect(shuffleDifferent([1], Random(0)), [1]);
  });

  testWidgets('Prüfen mit falscher Reihenfolge gibt Hinweis, Umsortieren löst', (tester) async {
    var solved = false;
    await tester.pumpWidget(_host(onSolved: () => solved = true));
    await tester.pumpAndSettle();

    expect(_shown(tester), isNot(['Zulässigkeit', 'Begründetheit', 'Ergebnis']));
    await tester.tap(find.text('Prüfen'));
    await tester.pump();
    expect(find.textContaining('an der richtigen Stelle'), findsOneWidget);
    expect(solved, isFalse);

    // Per Auf-Buttons in Sollreihenfolge bringen (Bubble-Sort).
    const target = ['Zulässigkeit', 'Begründetheit', 'Ergebnis'];
    for (var guard = 0; guard < 10; guard++) {
      final now = _shown(tester);
      final i = [for (var k = 0; k < 3; k++) if (now[k] != target[k]) k];
      if (i.isEmpty) break;
      final pos = now.indexOf(target[i.first]);
      await tester.tap(find.byTooltip('Nach oben: ${target[i.first]}'));
      await tester.pump();
      expect(now.indexOf(target[i.first]), pos);
    }
    expect(_shown(tester), target);
    await tester.tap(find.text('Prüfen'));
    await tester.pump();
    expect(find.textContaining('Richtig'), findsOneWidget);
    expect(solved, isTrue);
  });

  testWidgets('Originalnummerierung verrät die Lösung nicht', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    expect(find.textContaining('I. '), findsNothing);
  });
}
