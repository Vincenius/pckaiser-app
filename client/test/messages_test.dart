import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/messages_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/widgets/message_button.dart';

class _FakeApi extends ApiClient {
  _FakeApi() : super('http://localhost');

  int unread = 2;
  bool blocked = false;
  bool offline = false;
  final List<Map<String, dynamic>> messages = [
    {
      'id': 1,
      'mine': false,
      'text': 'Hallo Anna',
      'at': '2026-12-03T10:00:00Z',
    },
  ];
  final List<String> reports = [];

  Map<String, dynamic> get _thread => {
    'blocked': blocked,
    'messages': [...messages],
  };

  @override
  Future<Map<String, dynamic>> inbox(String matchId, String playerId) async {
    if (offline) throw ApiError(0, 'offline', failure: ApiFailure.offline);
    return {
      'unread': unread,
      'contacts': [
        {
          'ref': 'r1',
          'name': 'Berta',
          'slot': 2,
          'unread': unread,
          'blocked': blocked,
          'last': 'Hallo Anna',
          'last_at': '2026-12-03T10:00:00Z',
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> conversation(
    String matchId,
    String playerId,
    String ref,
  ) async {
    unread = 0;
    return _thread;
  }

  @override
  Future<Map<String, dynamic>> sendMessage({
    required String matchId,
    required String playerId,
    required String ref,
    required String text,
  }) async {
    messages.add({
      'id': messages.length + 1,
      'mine': true,
      'text': text,
      'at': '2026-12-03T10:01:00Z',
    });
    return _thread;
  }

  @override
  Future<Map<String, dynamic>> blockPlayer({
    required String matchId,
    required String playerId,
    required String ref,
    required bool blocked,
  }) async {
    this.blocked = blocked;
    return _thread;
  }

  @override
  Future<Map<String, dynamic>> reportPlayer({
    required String matchId,
    required String playerId,
    required String ref,
    required String reason,
    required String comment,
    int? messageId,
  }) async {
    reports.add('$ref/$reason/$messageId');
    return {'reported': true};
  }
}

void main() {
  late _FakeApi api;

  setUp(() {
    appLocale.value = 'de';
    api = _FakeApi();
  });

  Future<void> pumpButton(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MessageButton(api: api, matchId: 'ABCDE', playerId: 'me'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openConversation(WidgetTester tester) async {
    await pumpButton(tester);
    await tester.tap(find.byType(MessageButton));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Berta'));
    await tester.pumpAndSettle();
  }

  testWidgets('the badge shows the unread count and clears after reading', (
    tester,
  ) async {
    await openConversation(tester);
    expect(find.text('Hallo Anna'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.mail_outline), findsOneWidget);
    expect(find.text('2'), findsNothing);
  });

  testWidgets('the badge updates by itself and survives being offline', (
    tester,
  ) async {
    await pumpButton(tester);
    expect(find.text('2'), findsOneWidget);
    api.offline = true;
    await tester.pump(const Duration(seconds: 21));
    expect(find.text('2'), findsOneWidget);
    api
      ..offline = false
      ..unread = 3;
    await tester.pump(const Duration(seconds: 21));
    await tester.pump();
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('sending asks for the rules first', (tester) async {
    await openConversation(tester);
    await tester.enterText(find.byType(TextField), 'Frieden?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(api.messages, hasLength(1));
    await tester.tap(find.text(tr('messages.rulesAccept')));
    await tester.pumpAndSettle();
    expect(api.messages.last['text'], 'Frieden?');
    expect(find.text('Frieden?'), findsOneWidget);
  });

  testWidgets('a long press reports that message', (tester) async {
    await openConversation(tester);
    await tester.longPress(find.text('Hallo Anna'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('messages.report')));
    await tester.pumpAndSettle();
    expect(api.reports, ['r1/insult/1']);
    expect(find.text(tr('messages.reported')), findsOneWidget);
  });

  testWidgets('blocking replaces the input field', (tester) async {
    await openConversation(tester);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('messages.block')));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text(tr('messages.unblock')));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.5),
          ),
          child: ConversationScreen(
            api: api,
            matchId: 'ABCDE',
            playerId: 'me',
            ref: 'r1',
            name: 'Berta',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Hallo Anna'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
