import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../navigation.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart';
import '../state/features_controller.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  Timer? _poll;

  ConversationDetail? _conversation;
  Negotiation? _negotiation;
  List<ChatMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load().then((_) => _startPolling());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _pollMessages());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<ApiClient>().getJson(
        '/conversations/${widget.conversationId}',
      );
      final conversation = ConversationDetail.fromJson(data);
      if (!mounted) return;
      setState(() {
        _conversation = conversation;
        _messages = conversation.messages;
        _loading = false;
      });
      _scrollToBottom();
      if (conversation.negotiationId != null) {
        _loadNegotiation(conversation.negotiationId!);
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

  Future<void> _loadNegotiation(String id) async {
    try {
      final data = await context.read<ApiClient>().getJson('/negotiations/$id');
      if (mounted) setState(() => _negotiation = Negotiation.fromJson(data));
    } catch (_) {
      // Negotiation is optional context.
    }
  }

  Future<void> _pollMessages() async {
    final current = _conversation;
    if (current == null || _loading || !mounted) return;
    final last = _messages.isEmpty ? null : _messages.last.createdAt;
    try {
      final data = await context.read<ApiClient>().getJson(
        '/conversations/${widget.conversationId}',
        query: last == null ? null : {'after': last.toIso8601String()},
      );
      final fresh = ConversationDetail.fromJson(data);
      final existing = _messages.map((m) => m.id).toSet();
      final additions = fresh.messages
          .where((m) => !existing.contains(m.id))
          .toList();
      if (!mounted) return;
      if (fresh.negotiationId != null) {
        setState(() => _conversation = fresh);
        _loadNegotiation(fresh.negotiationId!);
      }
      if (additions.isNotEmpty) {
        final atBottom =
            _scroll.hasClients &&
            _scroll.position.pixels >= _scroll.position.maxScrollExtent - 120;
        setState(() => _messages = [..._messages, ...additions]);
        if (atBottom) _scrollToBottom();
      }
    } catch (_) {
      // Keep polling silently.
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final data = await context.read<ApiClient>().post(
        '/conversations/${widget.conversationId}/messages',
        body: {'body': text},
      );
      final message = ChatMessage.fromJson(asMap(data));
      if (!mounted) return;
      setState(() => _messages = [..._messages, message]);
      _input.clear();
      _scrollToBottom();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _makeOffer() async {
    final product = _conversation?.product;
    if (product == null) return;
    final controller = TextEditingController();
    final amount = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Make an offer',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Listed at ${money(product.price)}',
              style: const TextStyle(fontSize: 12.5, color: Brand.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Your offer (₦)',
                prefixText: '₦ ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
            child: const Text('Send offer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (amount == null || amount.isEmpty || !mounted) return;
    try {
      final data = await context.read<ApiClient>().post(
        '/negotiations',
        body: {'product_id': product.id, 'amount': amount},
      );
      final negotiation = Negotiation.fromJson(asMap(data));
      if (!mounted) return;
      setState(() => _negotiation = negotiation);
      await _pollMessages();
      if (mounted) showSnack(context, 'Offer sent');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _respond(String action) async {
    final negotiation = _negotiation;
    final offer = negotiation?.pendingOffer;
    if (negotiation == null || offer == null) return;

    String? amount;
    if (action == 'counter') {
      final controller = TextEditingController();
      amount = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text(
            'Counter offer',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current offer: ${money(offer.amount)}',
                style: const TextStyle(fontSize: 12.5, color: Brand.muted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Your counter (₦)',
                  prefixText: '₦ ',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
              child: const Text('Send'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (amount == null || amount.isEmpty || !mounted) return;
    }

    try {
      final data = await context.read<ApiClient>().post(
        '/negotiations/${negotiation.id}/respond',
        body: {'offer_id': offer.id, 'action': action, 'amount': ?amount},
      );
      if (!mounted) return;
      setState(() => _negotiation = Negotiation.fromJson(asMap(data)));
      await _pollMessages();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _withdrawOffer() async {
    final negotiation = _negotiation;
    if (negotiation == null) return;
    if (!await showConfirm(
      context,
      title: 'Withdraw offer?',
      confirmLabel: 'Withdraw',
      destructive: true,
    )) {
      return;
    }
    if (!mounted) return;
    try {
      final data = await context.read<ApiClient>().post(
        '/negotiations/${negotiation.id}/withdraw',
      );
      if (!mounted) return;
      setState(() => _negotiation = Negotiation.fromJson(asMap(data)));
      await _pollMessages();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _buySafely() async {
    final product = _conversation?.product;
    if (product == null) return;
    try {
      final data = await context.read<ApiClient>().getJson(
        '/products/${product.slug}',
      );
      final detail = ProductDetail.fromJson(data);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CheckoutScreen(product: detail)),
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _checkoutAccepted() async {
    final product = _conversation?.product;
    final negotiation = _negotiation;
    if (product == null || negotiation == null) return;
    try {
      final data = await context.read<ApiClient>().getJson(
        '/products/${product.slug}',
      );
      final detail = ProductDetail.fromJson(data);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CheckoutScreen(product: detail)),
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final conversation = _conversation;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Brand.ink,
        surfaceTintColor: Colors.white,
        iconTheme: const IconThemeData(color: Brand.ink),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              conversation?.otherParty.name ?? 'Chat',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Brand.ink,
              ),
            ),
            if (conversation?.product != null)
              GestureDetector(
                onTap: () => openProduct(context, conversation!.product!.slug),
                child: Text(
                  '${conversation?.product?.title ?? ''} · ${money(conversation?.product?.price ?? '0')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                    color: Brand.brand700,
                  ),
                ),
              ),
          ],
        ),
        actions: [
          if (conversation?.otherParty.sellerSlug != null)
            IconButton(
              onPressed: () =>
                  openSeller(context, conversation!.otherParty.sellerSlug!),
              tooltip: 'Visit store',
              icon: const Icon(Icons.storefront_outlined, size: 21),
            ),
        ],
      ),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView(message: 'Loading chat…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final conversation = _conversation;
    if (conversation == null) {
      return const EmptyView(title: 'Conversation unavailable');
    }

    final product = conversation.product;
    final buyerCanAct =
        conversation.role == 'buyer' &&
        product != null &&
        product.status == 'active';
    return Column(
      children: [
        if (buyerCanAct)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              color: Brand.brand50,
              border: Border(bottom: BorderSide(color: Brand.line)),
            ),
            child: Row(
              children: [
                if (product.protectedCheckoutEnabled)
                  InkWell(
                    onTap: _buySafely,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Brand.brand700,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 15,
                            color: Colors.white,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Buy safely',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                if (_negotiation != null)
                  OutlinedButton.icon(
                    onPressed: _checkoutAccepted,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                    ),
                    icon: const Icon(Icons.handshake_outlined, size: 15),
                    label: const Text(
                      'View offer',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  )
                else if (product.negotiable &&
                    context.watch<FeaturesController>().isLive('checkout'))
                  OutlinedButton.icon(
                    onPressed: _makeOffer,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                    ),
                    icon: const Icon(Icons.handshake_outlined, size: 15),
                    label: const Text(
                      'Make offer',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
              ],
            ),
          ),
        if (_negotiation != null)
          _NegotiationPanel(
            negotiation: _negotiation!,
            onAccept: () => _respond('accept'),
            onDecline: () => _respond('decline'),
            onCounter: () => _respond('counter'),
            onWithdraw: _withdrawOffer,
            onCheckout: _checkoutAccepted,
          ),
        if (conversation.role == 'seller' && _negotiation != null)
          Container(
            width: double.infinity,
            color: Brand.amber50,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: const Text(
              'This buyer made an offer — respond from the negotiation panel above.',
              style: TextStyle(fontSize: 12.5, color: Brand.amber900),
            ),
          ),
        Expanded(
          child: _messages.isEmpty
              ? const EmptyView(
                  title: 'Say hello',
                  subtitle: 'Start the conversation about this listing.',
                  icon: Icons.mode_comment_outlined,
                )
              : Container(
                  color: Brand.canvas,
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final message = _messages[i];
                      final mine =
                          message.senderId ==
                          context.read<AuthController>().user?.id;
                      return _MessageBubble(message: message, mine: mine);
                    },
                  ),
                ),
        ),
        Container(
          width: double.infinity,
          color: Brand.amber50,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            context.watch<FeaturesController>().comingSoon('checkout')
                ? 'Never pay in advance — inspect the item before you pay. Staff will never ask for your OTP.'
                : 'Never send money outside Goods.ng Protected Checkout. Staff will never ask for your OTP.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: Brand.amber900),
          ),
        ),
        _Composer(
          controller: _input,
          sending: _sending,
          onSend: _send,
          onOffer:
              conversation.product?.negotiable == true &&
                  conversation.role == 'buyer' &&
                  context.watch<FeaturesController>().isLive('checkout')
              ? _makeOffer
              : null,
        ),
      ],
    );
  }
}

class _NegotiationPanel extends StatelessWidget {
  const _NegotiationPanel({
    required this.negotiation,
    required this.onAccept,
    required this.onDecline,
    required this.onCounter,
    required this.onWithdraw,
    required this.onCheckout,
  });

  final Negotiation negotiation;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onCounter;
  final VoidCallback onWithdraw;
  final VoidCallback onCheckout;

  bool get _open => negotiation.status == 'open';
  bool get _accepted => negotiation.status == 'accepted';

  @override
  Widget build(BuildContext context) {
    final pending = negotiation.pendingOffer;
    final last = negotiation.offers.isNotEmpty ? negotiation.offers.last : null;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _accepted ? const Color(0xFFEAF6EE) : Brand.brand50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _accepted ? const Color(0xFFBFE2C9) : Brand.brand200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _accepted
                    ? Icons.handshake_rounded
                    : Icons.local_offer_outlined,
                size: 16,
                color: _accepted ? Brand.success : Brand.brand600,
              ),
              const SizedBox(width: 6),
              Text(
                _accepted
                    ? 'Offer accepted'
                    : 'Negotiation · ${negotiationStatusLabel(negotiation.status)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _accepted ? Brand.success : Brand.brand700,
                ),
              ),
              const Spacer(),
              if (last != null)
                Text(
                  'Last: ${money(last.amount)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Brand.muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (_accepted)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Agreed at ${money(negotiation.agreedPrice)}. Complete checkout before it expires.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Brand.brand700,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: onCheckout,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(96, 38),
                  ),
                  child: const Text('Checkout'),
                ),
              ],
            )
          else if (_open) ...[
            if (pending != null) ...[
              Text(
                negotiation.yourTurn
                    ? '${pending.madeBy == 'seller' ? 'Seller' : 'Buyer'} offered ${money(pending.amount)} — your turn'
                    : 'You offered ${money(pending.amount)} — waiting for the other party',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Brand.brand700,
                  height: 1.35,
                ),
              ),
              if (negotiation.yourTurn) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: onAccept,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                        ),
                        child: const Text('Accept'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onCounter,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                        ),
                        child: const Text('Counter'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onDecline,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          foregroundColor: Brand.danger,
                          side: const BorderSide(color: Color(0xFFE7BDB9)),
                        ),
                        child: const Text('Decline'),
                      ),
                    ),
                  ],
                ),
              ] else if (pending.madeBy ==
                  (negotiation.role == 'buyer' ? 'buyer' : 'seller')) ...[
                TextButton(
                  onPressed: onWithdraw,
                  style: TextButton.styleFrom(
                    foregroundColor: Brand.danger,
                    minimumSize: const Size(0, 30),
                  ),
                  child: const Text('Withdraw offer'),
                ),
              ],
            ],
          ] else
            Text(
              'This negotiation is ${negotiationStatusLabel(negotiation.status).toLowerCase()}.',
              style: const TextStyle(fontSize: 11.5, color: Brand.muted),
            ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    if (message.isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              message.body,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: Brand.muted,
                height: 1.3,
              ),
            ),
          ),
        ),
      );
    }

    final isOffer = message.kind == 'offer';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
        decoration: BoxDecoration(
          color: mine ? Brand.brand700 : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
          border: mine
              ? null
              : Border.all(color: Brand.line.withValues(alpha: 0.6)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A09140D),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isOffer)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  'OFFER',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: mine ? Brand.accent400 : Brand.accent600,
                  ),
                ),
              ),
            Text(
              message.body,
              style: TextStyle(
                fontSize: 15,
                height: 1.35,
                color: mine ? Colors.white : Brand.ink,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  chatTime(message.createdAt),
                  style: TextStyle(
                    fontSize: 10,
                    color: mine
                        ? Colors.white.withValues(alpha: 0.7)
                        : Brand.muted,
                  ),
                ),
                if (mine) ...[
                  const SizedBox(width: 3),
                  Icon(
                    Icons.done_all_rounded,
                    size: 14,
                    color: message.readAt != null
                        ? Brand.accent400
                        : Colors.white.withValues(alpha: 0.7),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.onSend,
    this.onOffer,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback? onOffer;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Brand.line)),
      ),
      padding: EdgeInsets.fromLTRB(
        10,
        8,
        10,
        MediaQuery.paddingOf(context).bottom + 8,
      ),
      child: Row(
        children: [
          if (onOffer != null)
            IconButton(
              onPressed: onOffer,
              tooltip: 'Make an offer',
              icon: const Icon(
                Icons.local_offer_outlined,
                color: Brand.brand700,
              ),
            ),
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Write a message…',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                  borderSide: BorderSide(color: Brand.line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                  borderSide: BorderSide(color: Brand.line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                  borderSide: BorderSide(color: Brand.brand600, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: sending ? null : onSend,
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Brand.brand700,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.send_rounded,
                      size: 19,
                      color: Colors.white,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
