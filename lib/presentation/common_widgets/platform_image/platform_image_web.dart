// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

final Set<String> _registeredViews = {};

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
  // En Web, si la URL proviene del servidor policial PNP (sistemas.policia.gob.pe)
  // que no cuenta con cabeceras CORS, usamos el elemento <img> nativo del DOM.
  // Con pointer-events: none garantizamos que las interrupciones o toques táctiles
  // (zoom, gestos, carrusel PageView) pasen fluidamente al motor de Flutter.
  final isPoliceUrl = (imageUrl.contains('sistemas.policia.gob.pe') ||
          imageUrl.contains('desaparecidosenperu.policia.gob.pe')) &&
      !imageUrl.contains('firebasestorage.googleapis.com') &&
      !imageUrl.contains('storage.googleapis.com');

  if (isPoliceUrl) {
    final viewType =
        'pnp-img-${imageUrl.hashCode.abs()}-${fallbackImageUrl?.hashCode.abs() ?? 0}-${fit.name}';

    if (!_registeredViews.contains(viewType)) {
      if (_registeredViews.length > 500) {
        _registeredViews.clear();
      }
      _registeredViews.add(viewType);
      ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
        final img = html.ImageElement()
          ..src = imageUrl
          ..style.width = '100%'
          ..style.height = '100%'
          ..style.objectFit = fit == BoxFit.contain ? 'contain' : 'cover'
          ..style.border = 'none'
          ..style.display = 'block'
          ..style.pointerEvents = 'none';

        if (borderRadius != null) {
          img.style.borderRadius = '${borderRadius.topLeft.x}px';
        }

        if (fallbackImageUrl != null &&
            fallbackImageUrl.isNotEmpty &&
            fallbackImageUrl != imageUrl) {
          var fallbackApplied = false;
          img.onError.listen((_) {
            if (fallbackApplied) {
              img.style.display = 'none';
              return;
            }
            fallbackApplied = true;
            img.src = fallbackImageUrl;
          });
        }

        return img;
      });
    }

    return IgnorePointer(
      ignoring: true,
      child: SizedBox(
        width: width ?? double.infinity,
        height: height ?? double.infinity,
        child: HtmlElementView(viewType: viewType),
      ),
    );
  }

  // Para otras URLs estándar en Web con soporte CORS:
  return CachedNetworkImage(
    imageUrl: imageUrl,
    width: width,
    height: height,
    fit: fit,
    filterQuality: filterQuality,
    memCacheWidth: memCacheWidth,
    memCacheHeight: memCacheHeight,
    placeholder: (context, url) => placeholder ?? const SizedBox.shrink(),
    errorWidget: (context, url, err) {
      if (fallbackImageUrl != null &&
          fallbackImageUrl.isNotEmpty &&
          fallbackImageUrl != imageUrl) {
        return buildWebOrNativeImage(
          imageUrl: fallbackImageUrl,
          width: width,
          height: height,
          fit: fit,
          borderRadius: borderRadius,
          memCacheWidth: memCacheWidth,
          memCacheHeight: memCacheHeight,
          filterQuality: filterQuality,
          placeholder: placeholder,
          errorWidget: errorWidget,
        );
      }
      return errorWidget ?? const SizedBox.shrink();
    },
  );
}

