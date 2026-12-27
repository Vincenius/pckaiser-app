import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../screens/messages_screen.dart';
import '../services/api_client.dart';
import '../theme/pk_theme.dart';
import 'message_button.dart' show UnreadMessages;

/// The match's messages as one row of the overview (design review
/// 2026-12-04, M05): the newest message and the unread count. Shares the
/// poll with every [MessageButton] of the match.
class LobbyMessagesRow extends StatefulWidget {
  const LobbyMessagesRow({
    super.key,
    required this.api,
    required this.matchId,
    required this.playerId,
    this.onOpenChanged,
  });

  final ApiClient api;
  final String matchId;
  final String playerId;

  /// The host pauses its own popups and polls while messages are open.
  final void Function(bool open)? onOpenChanged;

  @override
  State<LobbyMessagesRow> createState() => _LobbyMessagesRowState();
}

class _LobbyMessagesRowState extends State<LobbyMessagesRow> {
  late final UnreadMessages _unread = UnreadMessages.acquire(
    widget.api,
    widget.matchId,
    widget.playerId,
  );

  @override
  void dispose() {
    _unread.release();
    super.dispose();
  }

  Future<void> _open() async {
    widget.onOpenChanged?.call(true);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MessagesScreen(
          api: widget.api,
          matchId: widget.matchId,
          playerId: widget.playerId,
        ),
      ),
    );
    widget.onOpenChanged?.call(false);
    await _unread.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_unread, _unread.preview]),
      builder: (context, _) {
        final unread = _unread.value;
        final preview = _unread.preview.value;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _open,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
              child: Row(
                children: [
                  Icon(
                    unread > 0 ? Icons.mail : Icons.mail_outline,
                    color: unread > 0 ? pk.messing : pk.leinenMatt,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('messages.title'),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          preview ?? tr('uxl.noMessages'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (unread > 0)
                    Semantics(
                      label: tr('messages.unread', {'n': unread}),
                      excludeSemantics: true,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: pk.zinnober,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          unread > 99 ? '99+' : '$unread',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: pk.aufMessing,
                            fontFeatures: pkTabular,
                          ),
                        ),
                      ),
                    )
                  else
                    Icon(Icons.chevron_right, color: pk.leinenSchwach),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
