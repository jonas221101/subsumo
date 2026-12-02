import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:subsumo/pages/visualisierung_widgets.dart';
import 'package:subsumo/theme.dart';

const _steps = [
  {
    'label': 'I. Anspruch entstanden',
    'children': [
      {'label': 'Einigung', 'hinweis': 'Angebot und Annahme'},
    ],
  },
  {'label': 'II. Anspruch durchsetzbar'},
];

const _punkte = [
  {'label': 'Erlass', 'hinweis': 'Bekanntgabe'},
  {'label': 'Widerspruch'},
  {'label': 'Klage'},
];

Widget _host(Widget child, {double width = 400}) => MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: Center(child: SizedBox(width: width, child: SingleChildScrollView(child: child))),
      ),
    );

void main() {
  testWidgets('Flussdiagramm zeigt nur die Hauptebene mit Pfeilen', (tester) async {
    await tester.pumpWidget(_host(const FlussdiagrammWidget(schemaSlug: 'x', steps: _steps)));
    expect(find.text('I. Anspruch entstanden'), findsOneWidget);
    expect(find.text('II. Anspruch durchsetzbar'), findsOneWidget);
    expect(find.text('Einigung'), findsNothing);
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
  });

  testWidgets('Baum zeigt Unterpunkte und Hinweise', (tester) async {
    await tester.pumpWidget(_host(const AnspruchsaufbauBaumWidget(schemaSlug: 'x', steps: _steps)));
    expect(find.text('I. Anspruch entstanden'), findsOneWidget);
    expect(find.text('1. Einigung'), findsOneWidget);
    expect(find.text('Angebot und Annahme'), findsOneWidget);
  });

  testWidgets('Zeitstrahl vertikal (schmal) und horizontal (breit)', (tester) async {
    for (final width in [400.0, 1000.0]) {
      await tester.pumpWidget(_host(const ZeitstrahlWidget(punkte: _punkte), width: width));
      expect(find.text('Erlass'), findsOneWidget);
      expect(find.text('Bekanntgabe'), findsOneWidget);
      final a = tester.getTopLeft(find.text('Erlass'));
      final b = tester.getTopLeft(find.text('Klage'));
      if (width < zeitstrahlBreitAb) {
        expect(b.dy, greaterThan(a.dy));
        expect(b.dx, a.dx);
      } else {
        expect(b.dx, greaterThan(a.dx));
        expect(b.dy, a.dy);
      }
    }
  });
}
