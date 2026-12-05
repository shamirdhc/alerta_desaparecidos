import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

Widget buildWebOrNativeImage({
  required String imageUrl,
  String? fallbackImageUrl,
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  BorderRadius? borderRadius,
  int memCacheWidth = 500,
  int? memCacheHeight = 650,
  FilterQuality filterQuality = FilterQuality.high,
  Widget? placeholder,
  Widget? errorWidget,
}) {
  return CachedNetworkImage(
    imageUrl: imageUrl,
    width: width,
    height: height,
    fit: fit,
    filterQuality: filterQuality,
    memCacheWidth: memCacheWidth,
    memCacheHeight: memCacheHeight,
    maxWidthDiskCache: memCacheWidth * 2,
    placeholder: (context, url) => placeholder ?? const SizedBox.shrink(),
    errorWidget: (context, url, err) {
      if (fallbackImageUrl != null &&
          fallbackImageUrl.isNotEmpty &&
          fallbackImageUrl != imageUrl) {
        return CachedNetworkImage(
          imageUrl: fallbackImageUrl,
          width: width,
          height: height,
          fit: fit,
          filterQuality: filterQuality,
          memCacheWidth: memCacheWidth,
          memCacheHeight: memCacheHeight,
          maxWidthDiskCache: memCacheWidth * 2,
          placeholder: (context, url) => placeholder ?? const SizedBox.shrink(),
          errorWidget: (context, url, e) => errorWidget ?? const SizedBox.shrink(),
        );
      }
      return errorWidget ?? const SizedBox.shrink();
    },
  );
}

