import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../navigation.dart';
import '../screens/notifications_screen.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import 'brand_mark.dart';

/// Sticky site header mirrored from the web: forest bar with logo + bell,
/// then the mobile search field underneath.
class WebHeader extends StatefulWidget {
  const WebHeader({
    super.key,
    this.showSearch = true,
    this.showBack = false,
    this.initialQuery = '',
    this.onSearchSubmitted,
    this.onSearchTap,
    this.notificationUnread = 0,
  });

  final bool showSearch;
  final bool showBack;
  final String initialQuery;
  final ValueChanged<String>? onSearchSubmitted;
  final VoidCallback? onSearchTap;
  final int notificationUnread;

  @override
  State<WebHeader> createState() => _WebHeaderState();
}

class _WebHeaderState extends State<WebHeader> {
  late final TextEditingController _search = TextEditingController(
    text: widget.initialQuery,
  );

  @override
  void didUpdateWidget(covariant WebHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != oldWidget.initialQuery &&
        widget.initialQuery != _search.text) {
      _search.text = widget.initialQuery;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _submit() {
    final q = _search.text.trim();
    widget.onSearchSubmitted?.call(q);
    if (widget.onSearchSubmitted == null) {
      openSearch(context, query: q);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return Container(
      color: Brand.brand800,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    if (widget.showBack)
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                      ),
                    const SizedBox(width: 4),
                    const BrandWordmark(onDark: true, size: 20),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Notifications',
                      onPressed: () {
                        if (auth.isLoggedIn) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const NotificationsScreen(),
                            ),
                          );
                        } else {
                          openLogin(context);
                        }
                      },
                      icon: Badge(
                        isLabelVisible:
                            auth.isLoggedIn && widget.notificationUnread > 0,
                        backgroundColor: Brand.accent500,
                        label: Text(
                          widget.notificationUnread > 99
                              ? '99+'
                              : '${widget.notificationUnread}',
                          style: const TextStyle(
                            color: Brand.ink,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          color: Colors.white,
                          size: 23,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.showSearch)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x08000000),
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    children: [
                      Expanded(
                        child: widget.onSearchSubmitted != null
                            ? TextField(
                                controller: _search,
                                textInputAction: TextInputAction.search,
                                onSubmitted: (_) => _submit(),
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: Brand.ink,
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'I am looking for…',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                ),
                              )
                            : InkWell(
                                onTap:
                                    widget.onSearchTap ??
                                    () => openSearch(context),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'I am looking for…',
                                      style: TextStyle(
                                        fontSize: 15,
                                        color: Color(0xB355635A),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      InkWell(
                        onTap: _submit,
                        child: Container(
                          width: 48,
                          height: 44,
                          color: Brand.accent500,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.search_rounded,
                            color: Brand.ink,
                            size: 21,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
