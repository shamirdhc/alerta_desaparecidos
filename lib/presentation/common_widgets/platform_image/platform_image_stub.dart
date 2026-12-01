import 'package:flutter/material.dart';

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
  throw UnsupportedError('Platform not supported');
}

