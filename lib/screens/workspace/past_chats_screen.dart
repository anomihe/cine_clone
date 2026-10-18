import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../api/models.dart';
import '../../api/televoris_api.dart';
import '../../widgets/common.dart';

/// Lists earlier chats; tapping one returns it to the workspace to continue.
class PastChatsScreen extends StatefulWidget {
  const PastChatsScreen({super.key});

  @override
  State<PastChatsScreen> createState() => _PastChatsScreenState();
}

class _PastChatsScreenState extends State<PastChatsScreen> {
  late Future<List<ChatSession>> _future = _load();

  Future<List<ChatSession>> _load() =>
      context.read<TelevorisApi>().chatSessions();

  Future<void> _refresh() async {
    final f = _load();
    setState(() => _future = f);
    await f.catchError((_) => <ChatSession>[]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Past chats')),
      body: FutureBuilder<List<ChatSession>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.wifi_off,
              title: 'Could not load chats',
              message: errorMessage(snap.error!),
              action: FilledButton(
                onPressed: _refresh,
                child: const Text('Try again'),
              ),
            );
          }
          final sessions = snap.data!;
          if (sessions.isEmpty) {
            return const EmptyState(
              icon: Icons.forum_outlined,
              title: 'No chats yet',
              message:
                  'Your conversations will appear here so you can pick them up later.',
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: sessions.length,
              separatorBuilder: (_, _) => const Divider(indent: 72),
              itemBuilder: (context, i) {
                final s = sessions[i];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.primaryContainer,
                    foregroundColor: Theme.of(
                      context,
                    ).colorScheme.onPrimaryContainer,
                    child: const Icon(Icons.chat_bubble_outline, size: 20),
                  ),
                  title: Text(
                    s.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(relativeTime(s.updatedAt)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).pop(s),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
