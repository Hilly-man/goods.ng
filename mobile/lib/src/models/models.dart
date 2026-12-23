Map<String, dynamic> asMap(dynamic value) =>
    value is Map ? value.cast<String, dynamic>() : <String, dynamic>{};

List<Map<String, dynamic>> asMapList(dynamic value) => value is List
    ? value.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
    : <Map<String, dynamic>>[];

String? asString(dynamic value) => value?.toString();

bool asBool(dynamic value, [bool fallback = false]) =>
    value is bool ? value : fallback;

int asInt(dynamic value, [int fallback = 0]) =>
    value is int ? value : int.tryParse('${value ?? ''}') ?? fallback;

DateTime? asDate(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString());

class CategoryRef {
  const CategoryRef({required this.id, required this.name, required this.slug});

  final String id;
  final String name;
  final String slug;

  factory CategoryRef.fromJson(Map<String, dynamic> json) => CategoryRef(
    id: asString(json['id']) ?? '',
    name: asString(json['name']) ?? '',
    slug: asString(json['slug']) ?? '',
  );
}

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.slug,
    this.icon,
    this.imageUrl,
    this.listingCount = 0,
    this.children = const [],
  });

  final String id;
  final String name;
  final String slug;
  final String? icon;
  final String? imageUrl;
  final int listingCount;
  final List<Category> children;

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: asString(json['id']) ?? '',
    name: asString(json['name']) ?? '',
    slug: asString(json['slug']) ?? '',
    icon: asString(json['icon']),
    imageUrl: asString(json['image_url']),
    listingCount: asInt(json['listing_count']),
    children: asMapList(json['children']).map(Category.fromJson).toList(),
  );
}

class SellerCard {
  const SellerCard({
    required this.id,
    required this.storeName,
    required this.slug,
    this.logoUrl,
    this.verificationLevel = 'unverified',
    this.isPremium = false,
    this.ratingAvg = '0',
    this.ratingCount = 0,
    this.state,
    this.city,
    this.memberSince,
    this.completedSales = 0,
    this.whatsappAvailable = false,
    this.phoneAvailable = false,
  });

  final String id;
  final String storeName;
  final String slug;
  final String? logoUrl;
  final String verificationLevel;
  final bool isPremium;
  final String ratingAvg;
  final int ratingCount;
  final String? state;
  final String? city;
  final DateTime? memberSince;
  final int completedSales;
  final bool whatsappAvailable;
  final bool phoneAvailable;

  bool get verified =>
      verificationLevel == 'identity_verified' ||
      verificationLevel == 'business_verified';

  factory SellerCard.fromJson(Map<String, dynamic> json) => SellerCard(
    id: asString(json['id']) ?? '',
    storeName: asString(json['store_name']) ?? 'Seller',
    slug: asString(json['slug']) ?? '',
    logoUrl: asString(json['logo_url']),
    verificationLevel: asString(json['verification_level']) ?? 'unverified',
    isPremium: asBool(json['is_premium']),
    ratingAvg: asString(json['rating_avg']) ?? '0',
    ratingCount: asInt(json['rating_count']),
    state: asString(json['state']),
    city: asString(json['city']),
    memberSince: asDate(json['member_since']),
    completedSales: asInt(json['completed_sales']),
    whatsappAvailable: asBool(json['whatsapp_available']),
    phoneAvailable: asBool(json['phone_available']),
  );
}

class SellerSummary {
  const SellerSummary({
    required this.id,
    required this.storeName,
    required this.slug,
    this.verificationLevel = 'unverified',
    this.isPremium = false,
  });

  final String id;
  final String storeName;
  final String slug;
  final String verificationLevel;
  final bool isPremium;

  factory SellerSummary.fromJson(Map<String, dynamic> json) => SellerSummary(
    id: asString(json['id']) ?? '',
    storeName: asString(json['store_name']) ?? '',
    slug: asString(json['slug']) ?? '',
    verificationLevel: asString(json['verification_level']) ?? 'unverified',
    isPremium: asBool(json['is_premium']),
  );
}

class ProductCard {
  const ProductCard({
    required this.id,
    required this.slug,
    required this.title,
    required this.price,
    this.compareAtPrice,
    this.discountPercent,
    required this.condition,
    required this.state,
    required this.city,
    this.currency = 'NGN',
    this.negotiable = false,
    this.thumbUrl,
    this.imageCount = 0,
    this.isFeatured = false,
    this.promotedTier,
    this.createdAt,
    required this.seller,
    required this.category,
    this.protectedCheckoutEnabled = false,
    this.bnplEnabled = false,
    this.isFavourite = false,
    this.sponsored = false,
    this.snippet,
    this.imageWidth,
    this.imageHeight,
  });

  final String id;
  final String slug;
  final String title;
  final String price;

  /// Price before a price slash (shown struck through), when the seller has cut the price.
  final String? compareAtPrice;
  final int? discountPercent;
  final String currency;
  final bool negotiable;
  final String condition;
  final String state;
  final String city;
  final String? thumbUrl;
  final int imageCount;
  final bool isFeatured;
  final String? promotedTier;
  final DateTime? createdAt;
  final SellerCard seller;
  final CategoryRef category;
  final bool protectedCheckoutEnabled;
  final bool bnplEnabled;
  final bool isFavourite;
  final bool sponsored;
  final String? snippet;
  final int? imageWidth;
  final int? imageHeight;

  ProductCard copyWith({bool? isFavourite}) => ProductCard(
    id: id,
    slug: slug,
    title: title,
    price: price,
    compareAtPrice: compareAtPrice,
    discountPercent: discountPercent,
    currency: currency,
    negotiable: negotiable,
    condition: condition,
    state: state,
    city: city,
    thumbUrl: thumbUrl,
    imageCount: imageCount,
    isFeatured: isFeatured,
    promotedTier: promotedTier,
    createdAt: createdAt,
    seller: seller,
    category: category,
    protectedCheckoutEnabled: protectedCheckoutEnabled,
    bnplEnabled: bnplEnabled,
    isFavourite: isFavourite ?? this.isFavourite,
    sponsored: sponsored,
    snippet: snippet,
    imageWidth: imageWidth,
    imageHeight: imageHeight,
  );

  factory ProductCard.fromJson(Map<String, dynamic> json) => ProductCard(
    id: asString(json['id']) ?? '',
    slug: asString(json['slug']) ?? '',
    title: asString(json['title']) ?? '',
    price: asString(json['price']) ?? '0',
    compareAtPrice: asString(json['compare_at_price']),
    discountPercent: json['discount_percent'] is num
        ? (json['discount_percent'] as num).round()
        : null,
    currency: asString(json['currency']) ?? 'NGN',
    negotiable: asBool(json['negotiable']),
    condition: asString(json['condition']) ?? 'used',
    state: asString(json['state']) ?? '',
    city: asString(json['city']) ?? '',
    thumbUrl: asString(json['thumb_url']),
    imageCount: asInt(json['image_count']),
    isFeatured: asBool(json['is_featured']),
    promotedTier: asString(json['promoted_tier']),
    createdAt: asDate(json['created_at']),
    seller: SellerCard.fromJson(asMap(json['seller'])),
    category: CategoryRef.fromJson(asMap(json['category'])),
    protectedCheckoutEnabled: asBool(json['protected_checkout_enabled']),
    bnplEnabled: asBool(json['bnpl_enabled']),
    isFavourite: asBool(json['is_favourite']),
    sponsored: asBool(json['sponsored']),
    snippet: asString(json['snippet']),
    imageWidth: json['image_width'] is int ? json['image_width'] as int : null,
    imageHeight: json['image_height'] is int
        ? json['image_height'] as int
        : null,
  );
}

class ProductImage {
  const ProductImage({
    required this.id,
    required this.url,
    required this.thumbUrl,
    this.width = 0,
    this.height = 0,
  });

  final String id;
  final String url;
  final String thumbUrl;
  final int width;
  final int height;

  double get aspectRatio => width > 0 && height > 0 ? width / height : 4 / 3;

  factory ProductImage.fromJson(Map<String, dynamic> json) => ProductImage(
    id: asString(json['id']) ?? '',
    url: asString(json['url']) ?? '',
    thumbUrl: asString(json['thumb_url']) ?? asString(json['url']) ?? '',
    width: asInt(json['width']),
    height: asInt(json['height']),
  );
}

class DeliveryOption {
  const DeliveryOption({
    required this.type,
    required this.label,
    required this.fee,
    required this.etaDays,
  });

  final String type;
  final String label;
  final String fee;
  final int etaDays;

  factory DeliveryOption.fromJson(Map<String, dynamic> json) => DeliveryOption(
    type: asString(json['type']) ?? 'pickup',
    label: asString(json['label']) ?? 'Delivery',
    fee: asString(json['fee']) ?? '0',
    etaDays: asInt(json['eta_days']),
  );
}

class ProductDetail {
  const ProductDetail({
    required this.id,
    required this.slug,
    required this.title,
    required this.price,
    this.compareAtPrice,
    this.discountPercent,
    required this.condition,
    required this.state,
    required this.city,
    required this.description,
    required this.seller,
    required this.category,
    this.currency = 'NGN',
    this.negotiable = false,
    this.thumbUrl,
    this.isFeatured = false,
    this.promotedTier,
    this.createdAt,
    this.brand,
    this.model,
    this.quantity = 1,
    this.status = 'active',
    this.images = const [],
    this.deliveryOptions = const [],
    this.viewsCount = 0,
    this.favouritesCount = 0,
    this.protectedCheckoutEnabled = false,
    this.bnplEnabled = false,
    this.isFavourite = false,
    this.sponsored = false,
    this.snippet,
  });

  final String id;
  final String slug;
  final String title;
  final String price;

  /// Price before a price slash (shown struck through), when the seller has cut the price.
  final String? compareAtPrice;
  final int? discountPercent;
  final String currency;
  final bool negotiable;
  final String condition;
  final String state;
  final String city;
  final String description;
  final SellerCard seller;
  final CategoryRef category;
  final String? thumbUrl;
  final bool isFeatured;
  final String? promotedTier;
  final DateTime? createdAt;
  final String? brand;
  final String? model;
  final int quantity;
  final String status;
  final List<ProductImage> images;
  final List<DeliveryOption> deliveryOptions;
  final int viewsCount;
  final int favouritesCount;
  final bool protectedCheckoutEnabled;
  final bool bnplEnabled;
  final bool isFavourite;
  final bool sponsored;
  final String? snippet;

  ProductDetail copyWith({bool? isFavourite}) => ProductDetail(
    id: id,
    slug: slug,
    title: title,
    price: price,
    compareAtPrice: compareAtPrice,
    discountPercent: discountPercent,
    currency: currency,
    negotiable: negotiable,
    condition: condition,
    state: state,
    city: city,
    description: description,
    seller: seller,
    category: category,
    thumbUrl: thumbUrl,
    isFeatured: isFeatured,
    promotedTier: promotedTier,
    createdAt: createdAt,
    brand: brand,
    model: model,
    quantity: quantity,
    status: status,
    images: images,
    deliveryOptions: deliveryOptions,
    viewsCount: viewsCount,
    favouritesCount: favouritesCount,
    protectedCheckoutEnabled: protectedCheckoutEnabled,
    bnplEnabled: bnplEnabled,
    isFavourite: isFavourite ?? this.isFavourite,
    sponsored: sponsored,
    snippet: snippet,
  );

  factory ProductDetail.fromJson(Map<String, dynamic> json) => ProductDetail(
    id: asString(json['id']) ?? '',
    slug: asString(json['slug']) ?? '',
    title: asString(json['title']) ?? '',
    price: asString(json['price']) ?? '0',
    compareAtPrice: asString(json['compare_at_price']),
    discountPercent: json['discount_percent'] is num
        ? (json['discount_percent'] as num).round()
        : null,
    currency: asString(json['currency']) ?? 'NGN',
    negotiable: asBool(json['negotiable']),
    condition: asString(json['condition']) ?? 'used',
    state: asString(json['state']) ?? '',
    city: asString(json['city']) ?? '',
    description: asString(json['description']) ?? '',
    seller: SellerCard.fromJson(asMap(json['seller'])),
    category: CategoryRef.fromJson(asMap(json['category'])),
    thumbUrl: asString(json['thumb_url']),
    isFeatured: asBool(json['is_featured']),
    promotedTier: asString(json['promoted_tier']),
    createdAt: asDate(json['created_at']),
    brand: asString(json['brand']),
    model: asString(json['model']),
    quantity: asInt(json['quantity'], 1),
    status: asString(json['status']) ?? 'active',
    images: asMapList(json['images']).map(ProductImage.fromJson).toList(),
    deliveryOptions: asMapList(
      json['delivery_options'],
    ).map(DeliveryOption.fromJson).toList(),
    viewsCount: asInt(json['views_count']),
    favouritesCount: asInt(json['favourites_count']),
    protectedCheckoutEnabled: asBool(json['protected_checkout_enabled']),
    bnplEnabled: asBool(json['bnpl_enabled']),
    isFavourite: asBool(json['is_favourite']),
    sponsored: asBool(json['sponsored']),
    snippet: asString(json['snippet']),
  );
}

class HomeFeed {
  const HomeFeed({
    this.featured = const [],
    this.trending = const [],
    this.recent = const [],
    this.premium = const [],
    this.verifiedSellers = const [],
    this.premiumSellers = const [],
  });

  final List<ProductCard> featured;
  final List<ProductCard> trending;
  final List<ProductCard> recent;
  final List<ProductCard> premium;
  final List<SellerCard> verifiedSellers;
  final List<SellerCard> premiumSellers;

  bool get isEmpty =>
      featured.isEmpty && trending.isEmpty && recent.isEmpty && premium.isEmpty;

  factory HomeFeed.fromJson(Map<String, dynamic> json) => HomeFeed(
    featured: asMapList(json['featured']).map(ProductCard.fromJson).toList(),
    trending: asMapList(json['trending']).map(ProductCard.fromJson).toList(),
    recent: asMapList(json['recent']).map(ProductCard.fromJson).toList(),
    premium: asMapList(json['premium']).map(ProductCard.fromJson).toList(),
    verifiedSellers: asMapList(
      json['verified_sellers'],
    ).map(SellerCard.fromJson).toList(),
    premiumSellers: asMapList(
      json['premium_sellers'],
    ).map(SellerCard.fromJson).toList(),
  );
}

class PageResult<T> {
  const PageResult({
    required this.items,
    this.total = 0,
    this.page = 1,
    this.pageSize = 24,
    this.pages = 1,
  });

  final List<T> items;
  final int total;
  final int page;
  final int pageSize;
  final int pages;

  bool get hasMore => page < pages;

  static PageResult<T> fromJson<T>(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) mapper,
  ) => PageResult<T>(
    items: asMapList(json['items']).map(mapper).toList(),
    total: asInt(json['total']),
    page: asInt(json['page'], 1),
    pageSize: asInt(json['page_size'], 24),
    pages: asInt(json['pages'], 1),
  );
}

class User {
  const User({
    required this.id,
    required this.email,
    required this.fullName,
    this.phone,
    this.role = 'customer',
    this.accountType = 'customer',
    this.avatarUrl,
    this.seller,
    this.state,
    this.city,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.twoFactorEnabled = false,
    this.createdAt,
  });

  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final String role;
  final String accountType;
  final String? avatarUrl;
  final SellerSummary? seller;
  final String? state;
  final String? city;
  final bool emailVerified;
  final bool phoneVerified;
  final bool twoFactorEnabled;
  final DateTime? createdAt;

  bool get isSeller => seller != null;

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: asString(json['id']) ?? '',
    email: asString(json['email']) ?? '',
    fullName: asString(json['full_name']) ?? '',
    phone: asString(json['phone']),
    role: asString(json['role']) ?? 'customer',
    accountType: asString(json['account_type']) ?? 'customer',
    avatarUrl: asString(json['avatar_url']),
    seller: json['seller'] is Map
        ? SellerSummary.fromJson(asMap(json['seller']))
        : null,
    state: asString(json['state']),
    city: asString(json['city']),
    emailVerified: asBool(json['email_verified']),
    phoneVerified: asBool(json['phone_verified']),
    twoFactorEnabled: asBool(json['two_factor_enabled']),
    createdAt: asDate(json['created_at']),
  );
}

class AuthSession {
  const AuthSession({required this.accessToken, required this.user});
  final String accessToken;
  final User user;
}

class OtherParty {
  const OtherParty({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.sellerSlug,
  });
  final String id;
  final String name;
  final String? avatarUrl;
  final String? sellerSlug;

  factory OtherParty.fromJson(Map<String, dynamic> json) => OtherParty(
    id: asString(json['id']) ?? '',
    name: asString(json['name']) ?? 'Goods.ng user',
    avatarUrl: asString(json['avatar_url']),
    sellerSlug: asString(json['seller_slug']),
  );
}

class ConversationProduct {
  const ConversationProduct({
    required this.id,
    required this.title,
    required this.slug,
    required this.price,
    this.thumbUrl,
    this.negotiable = false,
    this.status,
    this.sellerId,
    this.protectedCheckoutEnabled = false,
  });

  final String id;
  final String title;
  final String slug;
  final String price;
  final String? thumbUrl;
  final bool negotiable;
  final String? status;
  final String? sellerId;
  final bool protectedCheckoutEnabled;

  factory ConversationProduct.fromJson(Map<String, dynamic> json) =>
      ConversationProduct(
        id: asString(json['id']) ?? '',
        title: asString(json['title']) ?? '',
        slug: asString(json['slug']) ?? '',
        price: asString(json['price']) ?? '0',
        thumbUrl: asString(json['thumb_url']),
        negotiable: asBool(json['negotiable']),
        status: asString(json['status']),
        sellerId: asString(json['seller_id']),
        protectedCheckoutEnabled: asBool(json['protected_checkout_enabled']),
      );
}

class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.role,
    required this.otherParty,
    this.product,
    this.lastMessageAt,
    this.lastMessagePreview,
    this.unread = 0,
  });

  final String id;
  final String role;
  final OtherParty otherParty;
  final ConversationProduct? product;
  final DateTime? lastMessageAt;
  final String? lastMessagePreview;
  final int unread;

  factory ConversationSummary.fromJson(Map<String, dynamic> json) =>
      ConversationSummary(
        id: asString(json['id']) ?? '',
        role: asString(json['role']) ?? 'buyer',
        otherParty: OtherParty.fromJson(asMap(json['other_party'])),
        product: json['product'] is Map
            ? ConversationProduct.fromJson(asMap(json['product']))
            : null,
        lastMessageAt: asDate(json['last_message_at']),
        lastMessagePreview: asString(json['last_message_preview']),
        unread: asInt(json['unread']),
      );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    this.kind = 'text',
    this.offerId,
    this.readAt,
    this.createdAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final String kind;
  final String? offerId;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isSystem => kind == 'system';

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: asString(json['id']) ?? '',
    conversationId: asString(json['conversation_id']) ?? '',
    senderId: asString(json['sender_id']) ?? '',
    body: asString(json['body']) ?? '',
    kind: asString(json['kind']) ?? 'text',
    offerId: asString(json['offer_id']),
    readAt: asDate(json['read_at']),
    createdAt: asDate(json['created_at']),
  );
}

class ConversationDetail {
  const ConversationDetail({
    required this.id,
    required this.role,
    required this.otherParty,
    this.product,
    this.negotiationId,
    this.messages = const [],
  });

  final String id;
  final String role;
  final OtherParty otherParty;
  final ConversationProduct? product;
  final String? negotiationId;
  final List<ChatMessage> messages;

  factory ConversationDetail.fromJson(Map<String, dynamic> json) =>
      ConversationDetail(
        id: asString(json['id']) ?? '',
        role: asString(json['role']) ?? 'buyer',
        otherParty: OtherParty.fromJson(asMap(json['other_party'])),
        product: json['product'] is Map
            ? ConversationProduct.fromJson(asMap(json['product']))
            : null,
        negotiationId: asString(json['negotiation_id']),
        messages: asMapList(
          json['messages'],
        ).map(ChatMessage.fromJson).toList(),
      );
}

class Offer {
  const Offer({
    required this.id,
    required this.madeBy,
    required this.amount,
    this.note,
    this.status = 'pending',
    this.expiresAt,
    this.createdAt,
  });

  final String id;
  final String madeBy;
  final String amount;
  final String? note;
  final String status;
  final DateTime? expiresAt;
  final DateTime? createdAt;

  factory Offer.fromJson(Map<String, dynamic> json) => Offer(
    id: asString(json['id']) ?? '',
    madeBy: asString(json['made_by']) ?? 'buyer',
    amount: asString(json['amount']) ?? '0',
    note: asString(json['note']),
    status: asString(json['status']) ?? 'pending',
    expiresAt: asDate(json['expires_at']),
    createdAt: asDate(json['created_at']),
  );
}

class Negotiation {
  const Negotiation({
    required this.id,
    required this.status,
    required this.role,
    required this.product,
    required this.seller,
    required this.listedPrice,
    this.agreedPrice,
    this.conversationId,
    this.awaiting,
    this.yourTurn = false,
    this.offers = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String status;
  final String role;
  final ConversationProduct product;
  final SellerSummary seller;
  final String listedPrice;
  final String? agreedPrice;
  final String? conversationId;
  final String? awaiting;
  final bool yourTurn;
  final List<Offer> offers;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Offer? get pendingOffer {
    for (final offer in offers) {
      if (offer.status == 'pending') return offer;
    }
    return null;
  }

  factory Negotiation.fromJson(Map<String, dynamic> json) => Negotiation(
    id: asString(json['id']) ?? '',
    status: asString(json['status']) ?? 'open',
    role: asString(json['role']) ?? 'buyer',
    product: ConversationProduct.fromJson(asMap(json['product'])),
    seller: SellerSummary.fromJson(asMap(json['seller'])),
    listedPrice: asString(json['listed_price']) ?? '0',
    agreedPrice: asString(json['agreed_price']),
    conversationId: asString(json['conversation_id']),
    awaiting: asString(json['awaiting']),
    yourTurn: asBool(json['your_turn']),
    offers: asMapList(json['offers']).map(Offer.fromJson).toList(),
    createdAt: asDate(json['created_at']),
    updatedAt: asDate(json['updated_at']),
  );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    this.body,
    this.eventType,
    this.link,
    this.readAt,
    this.createdAt,
  });

  final String id;
  final String title;
  final String? body;
  final String? eventType;
  final String? link;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isUnread => readAt == null;

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: asString(json['id']) ?? '',
        title: asString(json['title']) ?? 'Notification',
        body: asString(json['body']),
        eventType: asString(json['event_type']),
        link: asString(json['link']),
        readAt: asDate(json['read_at']),
        createdAt: asDate(json['created_at']),
      );
}

class OrderItem {
  const OrderItem({
    required this.productId,
    required this.title,
    this.imageUrl,
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
  });

  final String productId;
  final String title;
  final String? imageUrl;
  final String unitPrice;
  final int quantity;
  final String lineTotal;

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
    productId: asString(json['product_id']) ?? '',
    title: asString(json['title']) ?? '',
    imageUrl: asString(json['image_url']),
    unitPrice: asString(json['unit_price']) ?? '0',
    quantity: asInt(json['quantity'], 1),
    lineTotal: asString(json['line_total']) ?? '0',
  );
}

class Order {
  const Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.role,
    required this.total,
    this.paymentMethod,
    this.currency = 'NGN',
    this.subtotal = '0',
    this.deliveryFee = '0',
    this.protectionFee = '0',
    this.items = const [],
    this.sellerName = '',
    this.buyerName = '',
    this.createdAt,
    this.paidAt,
    this.completedAt,
    this.negotiated = false,
    this.actions = const [],
    this.deliveryAddress,
    this.deliveryStatus,
    this.trackingReference,
    this.deliveryPin,
    this.escrowStatus,
    this.escrowTimeline = const [],
    this.paymentStatus,
    this.cancellationReason,
  });

  final String id;
  final String orderNumber;
  final String status;
  final String role;
  final String total;
  final String? paymentMethod;
  final String currency;
  final String subtotal;
  final String deliveryFee;
  final String protectionFee;
  final List<OrderItem> items;
  final String sellerName;
  final String buyerName;
  final DateTime? createdAt;
  final DateTime? paidAt;
  final DateTime? completedAt;
  final bool negotiated;
  final List<String> actions;
  final String? deliveryAddress;
  final String? deliveryStatus;
  final String? trackingReference;
  final String? deliveryPin;
  final String? escrowStatus;
  final List<EscrowEvent> escrowTimeline;
  final String? paymentStatus;
  final String? cancellationReason;

  bool hasAction(String action) => actions.contains(action);

  factory Order.fromJson(Map<String, dynamic> json) {
    final delivery = asMap(json['delivery']);
    final escrow = asMap(json['escrow']);
    final payment = asMap(json['payment']);
    final address = asMap(json['delivery_address']);
    final addressText = address.isEmpty
        ? null
        : [
            asString(address['street']),
            asString(address['city']),
            asString(address['state']),
          ].whereType<String>().where((v) => v.isNotEmpty).join(', ');
    return Order(
      id: asString(json['id']) ?? '',
      orderNumber: asString(json['order_number']) ?? '',
      status: asString(json['status']) ?? '',
      role: asString(json['role']) ?? 'buyer',
      total: asString(json['total']) ?? '0',
      paymentMethod: asString(json['payment_method']),
      currency: asString(json['currency']) ?? 'NGN',
      subtotal: asString(json['subtotal']) ?? '0',
      deliveryFee: asString(json['delivery_fee']) ?? '0',
      protectionFee: asString(json['protection_fee']) ?? '0',
      items: asMapList(json['items']).map(OrderItem.fromJson).toList(),
      sellerName: asString(asMap(json['seller'])['store_name']) ?? '',
      buyerName: asString(asMap(json['buyer'])['name']) ?? '',
      createdAt: asDate(json['created_at']),
      paidAt: asDate(json['paid_at']),
      completedAt: asDate(json['completed_at']),
      negotiated: asBool(json['negotiated']),
      actions: (json['actions'] is List)
          ? (json['actions'] as List).map((e) => e.toString()).toList()
          : const [],
      deliveryAddress: addressText,
      deliveryStatus: asString(delivery['status']),
      trackingReference: asString(delivery['tracking_reference']),
      deliveryPin: asString(delivery['delivery_pin']),
      escrowStatus: asString(escrow['status']),
      escrowTimeline: asMapList(
        escrow['timeline'],
      ).map(EscrowEvent.fromJson).toList(),
      paymentStatus: asString(payment['status']),
      cancellationReason: asString(json['cancellation_reason']),
    );
  }
}

class EscrowEvent {
  const EscrowEvent({this.from, this.to, this.actor, this.note, this.at});
  final String? from;
  final String? to;
  final String? actor;
  final String? note;
  final DateTime? at;

  factory EscrowEvent.fromJson(Map<String, dynamic> json) => EscrowEvent(
    from: asString(json['from']),
    to: asString(json['to']),
    actor: asString(json['actor']),
    note: asString(json['note']),
    at: asDate(json['at']),
  );
}

class CheckoutQuote {
  const CheckoutQuote({
    required this.unitPrice,
    required this.quantity,
    required this.subtotal,
    required this.deliveryFee,
    required this.protectionFee,
    required this.total,
    this.deliveryOption,
    this.negotiated = false,
  });

  final String unitPrice;
  final int quantity;
  final String subtotal;
  final String deliveryFee;
  final String protectionFee;
  final String total;
  final DeliveryOption? deliveryOption;
  final bool negotiated;

  factory CheckoutQuote.fromJson(Map<String, dynamic> json) => CheckoutQuote(
    unitPrice: asString(json['unit_price']) ?? '0',
    quantity: asInt(json['quantity'], 1),
    subtotal: asString(json['subtotal']) ?? '0',
    deliveryFee: asString(json['delivery_fee']) ?? '0',
    protectionFee: asString(json['protection_fee']) ?? '0',
    total: asString(json['total']) ?? '0',
    deliveryOption:
        json['delivery_option'] is Map &&
            (json['delivery_option'] as Map).isNotEmpty
        ? DeliveryOption.fromJson(asMap(json['delivery_option']))
        : null,
    negotiated: asBool(json['negotiated']),
  );
}
