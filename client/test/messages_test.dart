import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/messages_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/widgets/message_button.dart';
import 'package:pckaiser/widgets/message_reactions.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends ApiClient {
  _FakeApi() : super('http://localhost');

  int unread = 2;
  int groupUnread = 0;
  int inboxCalls = 0;
  bool blocked = false;
  bool offline = false;
  final List<Map<String, dynamic>> messages = [
    {
      'id': 1,
      'mine': false,
      'text': 'Hallo Anna',
      'at': '2026-12-03T10:00:00Z',
      'reactions': <Map<String, dynamic>>[],
    },
  ];
  final List<String> reports = [];
  final List<String> blocks = [];
  final List<String> sentTo = [];
  final List<Map<String, dynamic>> group = [
    {
      'id': 7,
      'mine': false,
      'text': 'Hallo alle',
      'at': '2026-12-03T09:00:00Z',
      'ref': 'r2',
      'name': 'Cora',
      'slot': 3,
      'reactions': [
        {
          'emoji': '🤝',
          'mine': false,
          'names': ['Berta', 'Dora'],
        },
      ],
    },
  ];
  final List<String> reacted = [];

  Map<String, dynamic> get _thread => {
    'blocked': blocked,
    'messages': [...messages],
  };

  @override
  Future<Map<String, dynamic>> inbox(String matchId, String playerId) async {
    inboxCalls++;
    if (offline) throw ApiError(0, 'offline', failure: ApiFailure.offline);
    return {
      'unread': unread + groupUnread,
      'group': {
        'ref': 'all',
        'players': 3,
        'unread': groupUnread,
        'last': 'Hallo alle',
        'last_at': '2026-12-03T09:00:00Z',
        'last_name': 'Cora',
      },
      // Cora wrote last and has unread messages, Berta comes first anyway.
      'contacts': [
        {
          'ref': 'r2',
          'name': 'Cora',
          'slot': 3,
          'order': 2,
          'unread': 4,
          'blocked': false,
          'last': 'Neu',
          'last_at': '2026-12-03T11:00:00Z',
        },
        {
          'ref': 'r1',
          'name': 'Berta',
          'slot': 2,
          'order': 1,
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
    if (ref == 'all') {
      groupUnread = 0;
      return {'blocked': false, 'group': true, 'players': 3, 'messages': group};
    }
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
    sentTo.add(ref);
    messages.add({
      'id': messages.length + 1,
      'mine': true,
      'text': text,
      'at': '2026-12-03T10:01:00Z',
    });
    return _thread;
  }

  @override
  Future<Map<String, dynamic>> reactToMessage({
    required String matchId,
    required String playerId,
    required String ref,
    required int messageId,
    required String? emoji,
  }) async {
    reacted.add('$ref/$messageId/$emoji');
    final list = ref == 'all' ? group : messages;
    list.singleWhere((m) => m['id'] == messageId)['reactions'] = [
      if (emoji != null) {'emoji': emoji, 'mine': true, 'names': <String>[]},
    ];
    return conversation(matchId, playerId, ref);
  }

  @override
  Future<Map<String, dynamic>> blockPlayer({
    required String matchId,
    required String playerId,
    required String ref,
    required bool blocked,
  }) async {
    blocks.add('$ref/$blocked');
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

  Future<void> openGroup(WidgetTester tester) async {
    await pumpButton(tester);
    await tester.tap(find.byType(MessageButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('messages.groupTitle', {'n': 3})));
    await tester.pumpAndSettle();
  }

  Future<void> chooseReason(WidgetTester tester, String reason) async {
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('messages.reason.$reason')).last);
    await tester.pumpAndSettle();
  }

  testWidgets('everyone on top, then the players in turn order', (
    tester,
  ) async {
    await pumpButton(tester);
    await tester.tap(find.byType(MessageButton));
    await tester.pumpAndSettle();
    final group = tester.getTopLeft(
      find.text(tr('messages.groupTitle', {'n': 3})),
    );
    final berta = tester.getTopLeft(find.textContaining('Berta ('));
    final cora = tester.getTopLeft(find.textContaining('Cora ('));
    expect(group.dy, lessThan(berta.dy));
    expect(berta.dy, lessThan(cora.dy));
    expect(find.text('Cora: Hallo alle'), findsOneWidget);
    // Cora's unread messages stay marked.
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('every button of a match shares one count and one poll', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              MessageButton(api: api, matchId: 'ABCDE', playerId: 'me'),
              MessageButton(api: api, matchId: 'ABCDE', playerId: 'me'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2'), findsNWidgets(2));
    final calls = api.inboxCalls;
    await tester.pump(const Duration(seconds: 21));
    await tester.pump();
    expect(api.inboxCalls, calls + 1);
    await tester.tap(find.byType(MessageButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Berta'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.mail_outline), findsNWidgets(2));
  });

  testWidgets('reading updates the count before going back', (tester) async {
    await openConversation(tester);
    final unread = UnreadMessages.acquire(api, 'ABCDE', 'me');
    expect(unread.value, 0);
    unread.release();
  });

  testWidgets('the group names the sender and realm of every message', (
    tester,
  ) async {
    api.groupUnread = 1;
    await openGroup(tester);
    expect(find.text(tr('messages.groupTitle', {'n': 3})), findsOneWidget);
    expect(find.text('Cora (${realmName(3)})'), findsOneWidget);
    expect(find.text('Hallo alle'), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsNothing);
    await tester.enterText(find.byType(TextField), 'Frieden für alle');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(api.sentTo, ['all']);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a group message reports or blocks its sender', (tester) async {
    await openGroup(tester);
    await tester.longPress(find.text('Hallo alle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('messages.report')));
    await tester.pumpAndSettle();
    expect(find.textContaining('„An alle“'), findsOneWidget);
    await chooseReason(tester, 'spam');
    await tester.tap(find.text(tr('messages.report')));
    await tester.pumpAndSettle();
    expect(api.reports, ['r2/spam/7']);
    await tester.longPress(find.text('Hallo alle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('messages.blockName', {'name': 'Cora'})));
    await tester.pumpAndSettle();
    expect(api.blocks, ['r2/true']);
  });

  testWidgets('a report needs a reason first', (tester) async {
    await openConversation(tester);
    await tester.longPress(find.text('Hallo Anna'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('messages.report')));
    await tester.pumpAndSettle();
    final send = find.widgetWithText(FilledButton, tr('messages.report'));
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await chooseReason(tester, 'other');
    expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
  });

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

  testWidgets('the rules stand in the chat and never block the send', (
    tester,
  ) async {
    await openConversation(tester);
    // Shown before typing, as a hint inside the chat — not a dialog.
    expect(find.text(tr('messages.rulesTitle')), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.enterText(find.byType(TextField), 'Frieden?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    // The first message goes out at once; sending agreed to the rules.
    expect(find.byType(AlertDialog), findsNothing);
    expect(api.messages.last['text'], 'Frieden?');
    expect(find.text('Frieden?'), findsOneWidget);
    expect(find.text(tr('messages.rulesTitle')), findsNothing);
  });

  testWidgets('"Verstanden" hides the rules and keeps the draft', (
    tester,
  ) async {
    await openConversation(tester);
    await tester.enterText(find.byType(TextField), 'Entwurf');
    await tester.tap(find.text(tr('uxl.rulesGotIt')));
    await tester.pumpAndSettle();
    expect(find.text(tr('messages.rulesTitle')), findsNothing);
    expect(find.widgetWithText(TextField, 'Entwurf'), findsOneWidget);
    expect(api.messages, hasLength(1));
  });

  testWidgets('the conversation names the recipient with the realm', (
    tester,
  ) async {
    await openConversation(tester);
    final recipient = 'Berta (${realmName(2)})';
    expect(find.text(tr('messages.to', {'name': recipient})), findsOneWidget);
    expect(find.text(tr('messages.hint', {'name': recipient})), findsOneWidget);
  });

  testWidgets('the rules allow threats inside the game', (tester) async {
    await openConversation(tester);
    expect(find.textContaining('Drohungen im Spiel sind erlaubt'), findsOne);
    expect(find.textContaining('echte Drohungen gegen Menschen'), findsOne);
  });

  testWidgets('a long press offers quick emojis; the same one takes it back', (
    tester,
  ) async {
    await openConversation(tester);
    await tester.longPress(find.text('Hallo Anna'));
    await tester.pumpAndSettle();
    for (final emoji in quickReactions) {
      expect(find.text(emoji), findsOneWidget);
    }
    await tester.tap(find.text('👑'));
    await tester.pumpAndSettle();
    expect(find.byType(QuickReactions), findsNothing);
    expect(find.text('👑'), findsOneWidget);
    await tester.tap(find.text('👑'));
    await tester.pumpAndSettle();
    expect(find.text('👑'), findsNothing);
    expect(api.reacted, ['r1/1/👑', 'r1/1/null']);
  });

  testWidgets('"+" opens every emoji with a German search', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await openConversation(tester);
    await tester.longPress(find.text('Hallo Anna'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(tr('messages.moreEmojis')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'drache');
    await tester.pumpAndSettle();
    await tester.tap(find.text('🐉'));
    await tester.pumpAndSettle();
    expect(api.reacted, ['r1/1/🐉']);
    expect(find.text('Hallo Anna'), findsOneWidget);
  });

  testWidgets('"An alle" counts reactions, a tap joins in', (tester) async {
    await openGroup(tester);
    expect(find.text('🤝 2'), findsOneWidget);
    expect(find.byTooltip('Berta, Dora'), findsOneWidget);
    await tester.tap(find.text('🤝 2'));
    await tester.pumpAndSettle();
    expect(api.reacted, ['all/7/🤝']);
  });

  testWidgets('own messages take reactions but no report', (tester) async {
    api.messages.first['mine'] = true;
    await openConversation(tester);
    await tester.longPress(find.text('Hallo Anna'));
    await tester.pumpAndSettle();
    expect(find.byType(QuickReactions), findsOneWidget);
    expect(find.text(tr('messages.report')), findsNothing);
  });

  testWidgets('a server without reactions only offers the report', (
    tester,
  ) async {
    api.messages.first.remove('reactions');
    await openConversation(tester);
    await tester.longPress(find.text('Hallo Anna'));
    await tester.pumpAndSettle();
    expect(find.byType(QuickReactions), findsNothing);
    expect(find.text(tr('messages.report')), findsOneWidget);
  });

  testWidgets('a long press reports that message', (tester) async {
    await openConversation(tester);
    await tester.longPress(find.text('Hallo Anna'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('messages.report')));
    await tester.pumpAndSettle();
    await chooseReason(tester, 'insult');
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
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(tr('uxl.rulesGotIt')));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Hallo Anna'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    SharedPreferences.setMockInitialValues({});
    await tester.tap(find.byTooltip(tr('messages.moreEmojis')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
