import 'package:flutter/material.dart';

import 'screens/auth/login_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/create_listing_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/product_detail_screen.dart';
import 'screens/search_screen.dart';
import 'screens/seller_store_screen.dart';

Future<void> openProduct(BuildContext context, String slug) {
  return Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: slug)));
}

Future<void> openSeller(BuildContext context, String slug) {
  return Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => SellerStoreScreen(slug: slug)));
}

Future<void> openChat(BuildContext context, String conversationId) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChatScreen(conversationId: conversationId),
    ),
  );
}

Future<void> openSearch(
  BuildContext context, {
  String query = '',
  String? state,
  String? city,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SearchScreen(
        initialQuery: query,
        initialState: state,
        initialCity: city,
      ),
    ),
  );
}

Future<void> openOrders(BuildContext context, {bool seller = false}) {
  return Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => OrdersScreen(seller: seller)));
}

Future<void> openCreateListing(BuildContext context) {
  return Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const CreateListingScreen()));
}

Future<void> openLogin(BuildContext context) {
  return Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
}
