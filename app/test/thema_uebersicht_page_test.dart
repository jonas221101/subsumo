import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subsumo/api.dart';
import 'package:subsumo/pages/thema_uebersicht_page.dart';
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
}
