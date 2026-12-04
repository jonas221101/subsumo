import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subsumo/api.dart';
import 'package:subsumo/pages/gefuehrter_fall_widget.dart';
import 'package:subsumo/pages/lernskript_page.dart';
import 'package:subsumo/pages/sortieraufgabe_widget.dart';
import 'package:subsumo/pages/thema_uebersicht_page.dart';
import 'package:subsumo/pages/visualisierung_widgets.dart';
import 'package:subsumo/state.dart';
import 'package:subsumo/theme.dart';

Map<String, dynamic> _topic(String slug) => {
      'slug': slug,
      'title': 'Thema $slug',
      'mastery': 0.0,
      'cards_total': 4,
      'cards_mature': 1,
      'relevance': 3,
    };

Future<void> _pump(WidgetTester tester, AppState state, String slug) =>
    tester.pumpWidget(AppScope(
      notifier: state,
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        home: ThemaUebersichtPage(topic: _topic(slug)),
      ),
    ));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Pilot-Thema zeigt "Neu hier?", Nicht-Pilot-Thema nicht',
      (tester) async {
    final state = AppState(
        api: ApiClient(
            client: MockClient((_) async => http.Response('[]', 200))))
      ..lernskripte = [
        {'slug': 's1', 'topic_slug': 'pilot', 'title': 'Skript Pilot'},
      ]
      ..visualisierungen = [
        {'slug': 'v1', 'topic_slug': 'pilot', 'title': 'Diagramm Pilot'},
      ];

    await _pump(tester, state, 'pilot');
    expect(find.text('Neu hier?'), findsOneWidget);
    expect(find.text('Skript Pilot'), findsOneWidget);
    expect(find.text('Diagramm Pilot'), findsOneWidget);

    await _pump(tester, state, 'anderes');
    await tester.pump();
    expect(find.text('Neu hier?'), findsNothing);
    expect(find.text('1 von 4 Karten reif'), findsOneWidget);
  });

  test(
      'syncLernContent speichert offline nutzbaren Cache und restoreSession liest ihn',
      () async {
    final online = AppState(
      api: ApiClient(
        client: MockClient((request) async {
          final body = request.url.path.endsWith('/lernskripte')
              ? [
                  {'slug': 's1', 'topic_slug': 'pilot', 'title': 'Skript'},
                ]
              : <Object>[];
          return http.Response(jsonEncode(body), 200,
              headers: {'content-type': 'application/json'});
        }),
      ),
    );
    expect(await online.syncLernContent(), isTrue);

    final offline = AppState(
      api: ApiClient(
          client:
              MockClient((_) async => throw http.ClientException('offline'))),
    );
    await offline.restoreSession();
    expect(offline.lernModulFor('pilot').lernskripte, hasLength(1));
    expect(offline.lernModulFor('anderes').isEmpty, isTrue);
    // Fehlgeschlagener Sync laesst den Cache unangetastet.
    expect(await offline.syncLernContent(), isFalse);
    expect(offline.lernskripte, hasLength(1));
  });

  testWidgets('Tap auf jeden der 6 Eintraege oeffnet das passende Widget',
      (tester) async {
    final state = AppState(
        api: ApiClient(
            client: MockClient((_) async => http.Response('[]', 200))))
      ..lernskripte = [
        {'slug': 's1', 'topic_slug': 'pilot', 'title': 'E-Skript', 'abschnitte': []},
      ]
      ..lernerlebnisse = [
        {
          'slug': 'f1',
          'topic_slug': 'pilot',
          'type': 'gefuehrter_fall',
          'title': 'E-Fall',
          'data': {
            'intro': 'Intro',
            'start': 'k1',
            'knoten': [
              {
                'id': 'k1',
                'frage': 'Frage?',
                'optionen': [
                  {'text': 'A', 'feedback': 'ok', 'naechster': 'k1'},
                ],
              },
            ],
          },
        },
        {
          'slug': 'so1',
          'topic_slug': 'pilot',
          'type': 'sortieraufgabe',
          'title': 'E-Sort',
          'data': {'schema_slug': 'sch', 'ebene': 1},
        },
      ]
      ..visualisierungen = [
        {'slug': 'v1', 'topic_slug': 'pilot', 'type': 'flussdiagramm', 'title': 'E-Fluss', 'schema_slug': 'sch', 'data': {}},
        {'slug': 'v2', 'topic_slug': 'pilot', 'type': 'baum', 'title': 'E-Baum', 'schema_slug': 'sch', 'data': {}},
        {
          'slug': 'v3',
          'topic_slug': 'pilot',
          'type': 'zeitstrahl',
          'title': 'E-Zeit',
          'data': {
            'punkte': [
              {'label': 'P1'},
              {'label': 'P2'},
            ],
          },
        },
      ];

    final expected = <String, Type>{
      'E-Skript': LernskriptPage,
      'E-Fall': GefuehrterFallWidget,
      'E-Sort': SortieraufgabeWidget,
      'E-Fluss': FlussdiagrammWidget,
      'E-Baum': AnspruchsaufbauBaumWidget,
      'E-Zeit': ZeitstrahlWidget,
    };
    for (final e in expected.entries) {
      await _pump(tester, state, 'pilot');
      await tester.ensureVisible(find.text(e.key));
      await tester.tap(find.text(e.key));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(e.value), findsOneWidget, reason: e.key);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
    }
  });

  test('Login loest Lern-Sync aus; Sync-Fehler behaelt Cache', () async {
    var lernCalls = 0;
    var fail = false;
    final state = AppState(
      api: ApiClient(
        client: MockClient((request) async {
          final path = request.url.path;
          if (path.contains('lernskripte')) {
            lernCalls++;
            if (fail) throw http.ClientException('offline');
            return http.Response(
                jsonEncode([
                  {'slug': 's1', 'topic_slug': 'pilot', 'title': 'Skript'},
                ]),
                200,
                headers: {'content-type': 'application/json'});
          }
          if (path.endsWith('/login') || path.endsWith('/register')) {
            return http.Response(jsonEncode({'access_token': 't'}), 200,
                headers: {'content-type': 'application/json'});
          }
          if (path.endsWith('/me')) {
            return http.Response(jsonEncode({'id': 1, 'email': 'a@b.de'}), 200,
                headers: {'content-type': 'application/json'});
          }
          return http.Response('[]', 200,
              headers: {'content-type': 'application/json'});
        }),
      ),
    );
    expect(await state.signIn('a@b.de', 'pw'), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(lernCalls, 1);
    expect(state.lernModulFor('pilot').lernskripte, hasLength(1));

    fail = true;
    expect(await state.syncLernContent(), isFalse);
    expect(state.lernModulFor('pilot').lernskripte, hasLength(1));
  });
}
