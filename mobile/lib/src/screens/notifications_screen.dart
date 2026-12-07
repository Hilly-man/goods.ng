import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../navigation.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'order_detail_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _items = const [];
  bool _loading = true;
  String? _error;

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
        '/notifications',
        query: {'limit': 50},
      );
      if (mounted) {
        setState(() {
          _items = asMapList(data).map(AppNotification.fromJson).toList();
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _markAll() async {
    try {
      await context.read<ApiClient>().post('/notifications/read-all');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _open(AppNotification notification) async {
    if (notification.isUnread) {
      try {
        await context.read<ApiClient>().post(
          '/notifications/${notification.id}/read',
        );
        if (mounted) {
          setState(() {
            _items = _items
                .map(
                  (n) => n.id == notification.id
                      ? AppNotification(
                          id: n.id,
                          title: n.title,
                          body: n.body,
                          eventType: n.eventType,
                          link: n.link,
                          readAt: DateTime.now(),
                          createdAt: n.createdAt,
                        )
                      : n,
                )
                .toList();
          });
        }
      } catch (_) {
        // Non-blocking.
      }
    }
    if (!mounted) return;
    final link = notification.link;
    if (link == null) return;
    if (link.startsWith('/messages/')) {
      await openChat(context, link.substring('/messages/'.length));
    } else if (link.startsWith('/orders/')) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              OrderDetailScreen(orderId: link.substring('/orders/'.length)),
        ),
      );
    } else if (link.startsWith('/item/')) {
      await openProduct(context, link.substring('/item/'.length));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (_items.any((n) => n.isUnread))
            TextButton(onPressed: _markAll, child: const Text('Mark all read')),
        ],
      ),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading notifications…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return const EmptyView(
        title: 'No notifications',
        subtitle: 'Order updates, messages and offers will appear here.',
        icon: Icons.notifications_none_rounded,
      );
    }
    return RefreshIndicator(
      color: Brand.brand600,
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) => _NotificationTile(
          notification: _items[i],
          onTap: () => _open(_items[i]),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  IconData get _icon => switch (notification.eventType) {
    'new_message' => Icons.mode_comment_outlined,
    'new_offer' || 'offer' => Icons.local_offer_outlined,
    'order' || 'order_update' => Icons.local_shipping_outlined,
    'payment' => Icons.payments_outlined,
    'review' => Icons.star_outline_rounded,
    'security' || 'login' => Icons.shield_outlined,
    _ => Icons.notifications_none_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final unread = notification.isUnread;
    return Material(
      color: unread ? Brand.brand50 : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: unread ? Brand.brand200 : Brand.line),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: unread ? Brand.brand100 : Brand.canvas,
                  shape: BoxShape.circle,
                ),
                child: Icon(_icon, size: 18, color: Brand.brand600),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: unread
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: Brand.brand600,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    if (notification.body != null &&
                        notification.body!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        notification.body!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Brand.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      timeAgo(notification.createdAt),
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Brand.muted,
                      ),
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
