import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/app_image.dart';
import '../widgets/common.dart';
import 'chat_screen.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({
    super.key,
    this.onUnreadChanged,
    this.embedded = false,
  });

  final ValueChanged<int>? onUnreadChanged;
  final bool embedded;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  List<ConversationSummary> _conversations = const [];
  bool _loading = true;
  String? _error;
  String _role = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().get(
        '/conversations',
        query: {'role': _role.isEmpty ? null : _role},
      );
      final items = asMapList(data).map(ConversationSummary.fromJson).toList();
      if (!mounted) return;
      setState(() {
        _conversations = items;
        _loading = false;
      });
      widget.onUnreadChanged?.call(items.fold(0, (sum, c) => sum + c.unread));
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = RefreshIndicator(
      color: Brand.brand700,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
        children: [
          const Text(
            'Messages',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 10),
          _Tabs(
            role: _role,
            onChanged: (role) {
              setState(() => _role = role);
              _load();
            },
          ),
          const SizedBox(height: 10),
          Container(
            decoration: webCard(),
            clipBehavior: Clip.antiAlias,
            child: _body(),
          ),
        ],
      ),
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: body,
    );
  }

  Widget _body() {
    if (_loading) {
      return const SizedBox(
        height: 280,
        child: LoadingView(message: 'Loading conversations…'),
      );
    }
    if (_error != null) {
      return SizedBox(
        height: 280,
        child: ErrorView(message: _error!, onRetry: _load),
      );
    }
    if (_conversations.isEmpty) {
      return const EmptyView(
        title: 'No conversations yet',
        subtitle: 'Chat with a seller from any listing page.',
        icon: Icons.mode_comment_outlined,
      );
    }
    return Column(
      children: [
        for (var i = 0; i < _conversations.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 76),
          _ConversationTile(
            conversation: _conversations[i],
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      ChatScreen(conversationId: _conversations[i].id),
                ),
              );
              _load();
            },
          ),
        ],
      ],
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.role, required this.onChanged});

  final String role;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    const tabs = [('', 'All'), ('buyer', 'Buying'), ('seller', 'Selling')];
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Brand.line)),
      ),
      child: Row(
        children: [
          for (final tab in tabs)
            InkWell(
              onTap: () => onChanged(tab.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: role == tab.$1
                          ? Brand.brand700
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Text(
                  tab.$2,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: role == tab.$1 ? Brand.brand800 : Brand.muted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.conversation, required this.onTap});

  final ConversationSummary conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = conversation.unread > 0;
    return Material(
      color: unread ? Brand.brand50.withValues(alpha: 0.5) : Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: AppImage(
                        url: conversation.product?.thumbUrl,
                        width: 56,
                        height: 56,
                      ),
                    ),
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: SellerAvatar(
                          name: conversation.otherParty.name,
                          logoUrl: conversation.otherParty.avatarUrl,
                          size: 28,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.otherParty.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          timeAgo(conversation.lastMessageAt),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Brand.muted,
                          ),
                        ),
                      ],
                    ),
                    if (conversation.product != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        '${conversation.product!.title} · ${money(conversation.product!.price)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Brand.brand700,
                        ),
                      ),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.lastMessagePreview ??
                                'No messages yet',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Brand.muted,
                            ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 6),
                          Container(
                            constraints: const BoxConstraints(minWidth: 20),
                            height: 20,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: Brand.brand700,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${conversation.unread}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
