import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../theme.dart';

class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 0,
    this.placeholderIcon = Icons.image_outlined,
    this.placeholderUrl,
  });

  final String? url;
  final String? placeholderUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final resolved = AppConfig.media(url);
    final borderRadius = BorderRadius.circular(radius);

    if (resolved.isEmpty) {
      return _placeholder(borderRadius);
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: CachedNetworkImage(
        imageUrl: resolved,
        width: width,
        height: height,
        fit: fit,
        fadeInDuration: const Duration(milliseconds: 180),
        placeholder: (_, _) => placeholderUrl == null || placeholderUrl!.isEmpty
            ? _placeholder(borderRadius, showSpinner: true)
            : AppImage(
                url: placeholderUrl,
                width: width,
                height: height,
                fit: fit,
                radius: radius,
              ),
        errorWidget: (_, _, _) => _placeholder(borderRadius),
      ),
    );
  }

  Widget _placeholder(BorderRadius borderRadius, {bool showSpinner = false}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Brand.brand50,
        borderRadius: borderRadius,
      ),
      alignment: Alignment.center,
      child: showSpinner
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Brand.brand400,
              ),
            )
          : Icon(placeholderIcon, color: Brand.brand300, size: 32),
    );
  }
}
