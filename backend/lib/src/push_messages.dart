/// Push notification texts (de/en), keyed like `api_messages.dart`.
const Map<String, Map<String, String>> pushMessages = {
  'de': {
    'push.yourTurn': 'Du bist am Zug !',
    'push.yourDecision': 'Eine Entscheidung wartet auf dich.',
    'push.warStarted': 'Krieg ! Dein Reich wird angegriffen.',
    'push.delegatedAgreed':
        'Dein Gegner lässt den Computer führen. Der Krieg beginnt zu deiner '
            'gewählten Zeit. Im Spiel kannst du ihn auch sofort beginnen.',
    'push.delegatedFallback':
        'Dein Gegner lässt den Computer führen. Der Krieg beginnt nach Ablauf '
            'der Vorbereitungsfrist. Im Spiel kannst du ihn auch sofort '
            'beginnen.',
    'push.agreedAttacker': 'Kriegstermin steht ! Der Verteidiger hat gewählt. '
        'Die Uhrzeit siehst du im Spiel.',
    'push.agreed': 'Kriegstermin steht ! Ihr habt euch auf eine Zeit geeinigt. '
        'Die Uhrzeit siehst du im Spiel.',
    'push.noTimeAttacker':
        'Der Verteidiger hat gewählt, aber es gibt keinen gemeinsamen '
            'Kriegstermin. Der Krieg beginnt nach Ablauf der '
            'Vorbereitungsfrist.',
    'push.noTime': 'Kein gemeinsamer Kriegstermin. Der Krieg beginnt nach '
        'Ablauf der Vorbereitungsfrist.',
    'push.warStartSoon': 'Dein Krieg beginnt in Kürze. Mach dich bereit !',
    'push.matchExpiring':
        'Eure Partie ruht seit langem und wird bald gelöscht. Spielt einen '
            'Zug, um sie zu behalten.',
    'push.message': 'Neue Nachricht von {name}',
    'push.championshipTitle': 'PCKaiser-Weltmeisterschaft',
    'push.championshipStarted':
        'Die Weltmeisterschaft hat begonnen. Viel Erfolg !',
  },
  'en': {
    'push.yourTurn': 'It is your turn!',
    'push.yourDecision': 'A decision is waiting for you.',
    'push.warStarted': 'War! Your realm is under attack.',
    'push.delegatedAgreed':
        'Your opponent lets the computer command. The war begins at the time '
            'you chose. You can also start it at once in the game.',
    'push.delegatedFallback':
        'Your opponent lets the computer command. The war begins when the '
            'preparation deadline expires. You can also start it at once in '
            'the game.',
    'push.agreedAttacker': 'War start fixed! The defender has chosen. '
        'You can see the time in the game.',
    'push.agreed': 'War start fixed! You have agreed on a time. '
        'You can see it in the game.',
    'push.noTimeAttacker':
        'The defender has chosen, but there is no shared time. The war begins '
            'when the preparation deadline expires.',
    'push.noTime': 'No shared time for the war. It begins when the '
        'preparation deadline expires.',
    'push.warStartSoon': 'Your war begins soon. Get ready!',
    'push.matchExpiring':
        'Your game has been idle for a long time and will soon be deleted. '
            'Play a turn to keep it.',
    'push.message': 'New message from {name}',
    'push.championshipTitle': 'PCKaiser World Championship',
    'push.championshipStarted': 'The World Championship has begun. Good luck!',
  },
};

/// [locale] null: a player whose app never reported one — German, as ever.
String pushText(String key, String? locale) =>
    (pushMessages[locale] ?? pushMessages['de']!)[key]!;
