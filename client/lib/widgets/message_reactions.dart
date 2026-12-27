import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../theme/pk_theme.dart';

/// One tap away in the message menu: what rulers have to say to each other.
/// Every other emoji is behind the "+".
const List<String> quickReactions = [
  '👑', // hail
  '⚔️', // war
  '🤝', // deal
  '🗡️', // betrayal, assassination
  '💰', // money
  '👍',
  '😂',
  '😱',
  '😡',
  '💀',
  '🍻',
];

/// The emoji this player put on [message], or null.
String? myReaction(Map<String, dynamic> message) {
  for (final r in (message['reactions'] as List? ?? const []).cast<Map>()) {
    if (r['mine'] == true) return r['emoji'] as String;
  }
  return null;
}

/// The quick emojis plus "+" in two rows. [mine] is marked as chosen.
class QuickReactions extends StatelessWidget {
  const QuickReactions({
    super.key,
    required this.mine,
    required this.onSelected,
    required this.onMore,
  });

  final String? mine;
  final ValueChanged<String> onSelected;
  final VoidCallback onMore;

  static const int _columns = 6;

  @override
  Widget build(BuildContext context) {
    final cells = [
      for (final emoji in quickReactions)
        Semantics(
          button: true,
          selected: emoji == mine,
          child: InkResponse(
            onTap: () => onSelected(emoji),
            child: Container(
              alignment: Alignment.center,
              decoration: emoji == mine
                  ? BoxDecoration(
                      shape: BoxShape.circle,
                      color: context.pk.kobaltGrund,
                      border: Border.all(color: context.pk.messing),
                    )
                  : null,
              // The cell has a fixed size, so the glyph must not grow.
              child: Text(
                emoji,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(fontSize: 26, height: 1.2),
              ),
            ),
          ),
        ),
      IconButton(
        tooltip: tr('messages.moreEmojis'),
        onPressed: onMore,
        icon: const Icon(Icons.add_reaction_outlined),
      ),
    ];
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < cells.length; i += _columns)
                Row(
                  children: [
                    for (final cell in cells.skip(i).take(_columns))
                      Expanded(child: SizedBox(height: 48, child: cell)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The reactions under a message. A tap adds or takes back the own one; a
/// long press names who reacted.
class ReactionChips extends StatelessWidget {
  const ReactionChips({super.key, required this.reactions, this.onTap});

  final List<Map<String, dynamic>> reactions;

  /// Null while reacting is not possible.
  final void Function(String emoji, bool mine)? onTap;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    return Wrap(
      spacing: 4,
      children: [for (final r in reactions) _chip(context, pk, r)],
    );
  }

  Widget _chip(BuildContext context, PkColors pk, Map<String, dynamic> r) {
    final emoji = r['emoji'] as String;
    final mine = r['mine'] == true;
    final names = [
      if (mine) tr('messages.reactionYou'),
      ...(r['names'] as List? ?? const []).cast<String>(),
    ];
    return Tooltip(
      message: names.join(', '),
      child: Semantics(
        button: onTap != null,
        selected: mine,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap == null ? null : () => onTap!(emoji, mine),
          // 40 high to touch, the pill itself stays small.
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Container(
              constraints: const BoxConstraints(minWidth: 40, minHeight: 28),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: mine ? pk.kobaltGrund : pk.eicheHell,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: mine ? pk.messing : pk.fuge),
              ),
              child: Text(
                names.length > 1 ? '$emoji ${names.length}' : emoji,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: pk.leinen),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Every emoji by category, with a search in the app language. Returns the
/// chosen one or null.
Future<String?> pickEmoji(BuildContext context) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  builder: (_) => const _EmojiSheet(),
);

class _EmojiSheet extends StatefulWidget {
  const _EmojiSheet();

  @override
  State<_EmojiSheet> createState() => _EmojiSheetState();
}

class _EmojiSheetState extends State<_EmojiSheet> {
  bool _done = false;

  /// A second tap while the sheet closes must not close the chat too.
  void _pick(String emoji) {
    if (_done) return;
    _done = true;
    Navigator.pop(context, emoji);
  }

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final size = MediaQuery.sizeOf(context);
    return Padding(
      // The search field stays above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: EmojiPicker(
          // The package has a stray space in at least one entry.
          onEmojiSelected: (_, emoji) => _pick(emoji.emoji.trim()),
          config: Config(
            height: (size.height * 0.5).clamp(200.0, 420.0),
            locale: Locale(appLocale.value),
            // The default is English only. The package's all-locale set
            // would bundle every language (about 2 MB).
            emojiSet: (locale) => locale.languageCode == 'de'
                ? emojiSetGerman
                : emojiSetEnglish,
            emojiViewConfig: EmojiViewConfig(
              // About 48 px per emoji on phones and tablets alike.
              columns: (size.width / 48).floor().clamp(6, 14),
              backgroundColor: pk.eiche,
              noRecents: Text(
                tr('messages.noRecentEmojis'),
                style: TextStyle(color: pk.leinenMatt),
                textAlign: TextAlign.center,
              ),
              loadingIndicator: const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
            skinToneConfig: SkinToneConfig(
              dialogBackgroundColor: pk.eicheHell,
              indicatorColor: pk.leinenMatt,
            ),
            categoryViewConfig: CategoryViewConfig(
              initCategory: Category.SMILEYS,
              backgroundColor: pk.eiche,
              indicatorColor: pk.messing,
              iconColor: pk.leinenMatt,
              iconColorSelected: pk.messing,
              dividerColor: pk.fuge,
            ),
            bottomActionBarConfig: BottomActionBarConfig(
              showBackspaceButton: false,
              backgroundColor: pk.eiche,
              buttonColor: pk.eiche,
              buttonIconColor: pk.leinen,
            ),
            searchViewConfig: SearchViewConfig(
              backgroundColor: pk.eiche,
              buttonIconColor: pk.leinen,
              inputTextStyle: TextStyle(color: pk.leinen),
              hintText: tr('messages.searchEmoji'),
              hintTextStyle: TextStyle(color: pk.leinenMatt),
            ),
          ),
        ),
      ),
    );
  }
}
