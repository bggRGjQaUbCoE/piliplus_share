// Copyright 2014 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async' show scheduleMicrotask, Completer;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kReleaseMode, SynchronousFuture;
import 'package:flutter/painting.dart'
    show
        ResizeImagePolicy,
        ImageProvider,
        ImageStreamCompleter,
        // ignore: deprecated_member_use
        DecoderBufferCallback,
        ImageDecoderCallback,
        ImageConfiguration,
        PaintingBinding;

class ResizeImageExtKey {
  const ResizeImageExtKey._(
    this._providerCacheKey,
    this._policy,
    this._width,
    this._height,
    this._allowUpscaling,
  );

  final Object _providerCacheKey;
  final ResizeImagePolicy _policy;
  final int? _width;
  final int? _height;
  final bool _allowUpscaling;

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is ResizeImageExtKey &&
        other._providerCacheKey == _providerCacheKey &&
        other._policy == _policy &&
        other._width == _width &&
        other._height == _height &&
        other._allowUpscaling == _allowUpscaling;
  }

  @override
  int get hashCode =>
      Object.hash(_providerCacheKey, _policy, _width, _height, _allowUpscaling);
}

class ResizeImageExt extends ImageProvider<ResizeImageExtKey> {
  ResizeImageExt(
    this.imageProvider, {
    this._width,
    this._height,
    this.policy = .exact,
    this.allowUpscaling = false,
  });

  final ImageProvider imageProvider;

  double? _width;
  double? get width => _width;
  set width(double? value) {
    if (value != null && _isInvalidSize(value)) value = null;
    _width = value;
  }

  double? _height;
  double? get height => _height;
  set height(double? value) {
    if (value != null && _isInvalidSize(value)) value = null;
    _height = value;
  }

  static bool _isInvalidSize(double dimension) {
    return dimension == 0 || dimension == .infinity;
  }

  final ResizeImagePolicy policy;

  final bool allowUpscaling;

  @override
  @Deprecated(
    'Implement loadImage for image loading. '
    'This feature was deprecated after v3.7.0-1.4.pre.',
  )
  ImageStreamCompleter loadBuffer(
    ResizeImageExtKey key,
    DecoderBufferCallback decode,
  ) {
    Future<ui.Codec> decodeResize(
      ui.ImmutableBuffer buffer, {
      int? cacheWidth,
      int? cacheHeight,
      bool? allowUpscaling,
    }) {
      assert(
        cacheWidth == null && cacheHeight == null && allowUpscaling == null,
        'ResizeImage cannot be composed with another ImageProvider that applies '
        'cacheWidth, cacheHeight, or allowUpscaling.',
      );
      return decode(
        buffer,
        cacheWidth: key._width,
        cacheHeight: key._height,
        allowUpscaling: this.allowUpscaling,
      );
    }

    final ImageStreamCompleter completer = imageProvider.loadBuffer(
      key._providerCacheKey,
      decodeResize,
    );
    if (!kReleaseMode) {
      completer.debugLabel =
          '${completer.debugLabel} - Resized(${key._width}×${key._height})';
    }
    _configureErrorListener(completer, key);
    return completer;
  }

  @override
  ImageStreamCompleter loadImage(
    ResizeImageExtKey key,
    ImageDecoderCallback decode,
  ) {
    final int? effectiveWidth = key._width;
    final int? effectiveHeight = key._height;

    Future<ui.Codec> decodeResize(
      ui.ImmutableBuffer buffer, {
      ui.TargetImageSizeCallback? getTargetSize,
    }) {
      assert(
        getTargetSize == null,
        'ResizeImage cannot be composed with another ImageProvider that applies '
        'getTargetSize.',
      );
      return decode(
        buffer,
        getTargetSize: (int intrinsicWidth, int intrinsicHeight) {
          switch (policy) {
            case ResizeImagePolicy.exact:
              var targetWidth = effectiveWidth;
              var targetHeight = effectiveHeight;

              if (!allowUpscaling) {
                if (targetWidth != null && targetWidth > intrinsicWidth) {
                  targetWidth = intrinsicWidth;
                }
                if (targetHeight != null && targetHeight > intrinsicHeight) {
                  targetHeight = intrinsicHeight;
                }
              }

              return ui.TargetImageSize(
                width: targetWidth,
                height: targetHeight,
              );
            case ResizeImagePolicy.fit:
              final double aspectRatio = intrinsicWidth / intrinsicHeight;
              final int maxWidth = effectiveWidth ?? intrinsicWidth;
              final int maxHeight = effectiveHeight ?? intrinsicHeight;
              var targetWidth = intrinsicWidth;
              var targetHeight = intrinsicHeight;

              if (targetWidth > maxWidth) {
                targetWidth = maxWidth;
                targetHeight = targetWidth ~/ aspectRatio;
              }

              if (targetHeight > maxHeight) {
                targetHeight = maxHeight;
                targetWidth = (targetHeight * aspectRatio).floor();
              }

              if (allowUpscaling) {
                if (effectiveWidth == null) {
                  assert(effectiveHeight != null);
                  targetHeight = effectiveHeight!;
                  targetWidth = (targetHeight * aspectRatio).floor();
                } else if (effectiveHeight == null) {
                  targetWidth = effectiveWidth;
                  targetHeight = targetWidth ~/ aspectRatio;
                } else {
                  final int derivedMaxWidth = (maxHeight * aspectRatio).floor();
                  final int derivedMaxHeight = maxWidth ~/ aspectRatio;
                  targetWidth = math.min(maxWidth, derivedMaxWidth);
                  targetHeight = math.min(maxHeight, derivedMaxHeight);
                }
              }

              return ui.TargetImageSize(
                width: targetWidth,
                height: targetHeight,
              );
          }
        },
      );
    }

    final ImageStreamCompleter completer = imageProvider.loadImage(
      key._providerCacheKey,
      decodeResize,
    );
    if (!kReleaseMode) {
      completer.debugLabel =
          '${completer.debugLabel} - Resized(${key._width}×${key._height})';
    }
    _configureErrorListener(completer, key);
    return completer;
  }

  void _configureErrorListener(
    ImageStreamCompleter completer,
    ResizeImageExtKey key,
  ) {
    completer.addEphemeralErrorListener((
      Object exception,
      StackTrace? stackTrace,
    ) {
      scheduleMicrotask(() {
        PaintingBinding.instance.imageCache.evict(key);
      });
    });
  }

  @override
  Future<ResizeImageExtKey> obtainKey(ImageConfiguration configuration) {
    final double devicePixelRatio = (configuration.devicePixelRatio ?? 1.0);
    final int? effectiveWidth = width != null
        ? (width! * devicePixelRatio).ceil()
        : null;
    final int? effectiveHeight = height != null
        ? (height! * devicePixelRatio).ceil()
        : null;
    Completer<ResizeImageExtKey>? completer;

    SynchronousFuture<ResizeImageExtKey>? result;
    imageProvider.obtainKey(configuration).then((Object key) {
      if (completer == null) {
        result = SynchronousFuture<ResizeImageExtKey>(
          ResizeImageExtKey._(
            key,
            policy,
            effectiveWidth,
            effectiveHeight,
            allowUpscaling,
          ),
        );
      } else {
        completer.complete(
          ResizeImageExtKey._(
            key,
            policy,
            effectiveWidth,
            effectiveHeight,
            allowUpscaling,
          ),
        );
      }
    });
    if (result != null) {
      return result!;
    }

    completer = Completer<ResizeImageExtKey>();
    return completer.future;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is ResizeImageExt &&
        imageProvider == other.imageProvider &&
        width == other.width &&
        height == other.height &&
        policy == other.policy &&
        allowUpscaling == other.allowUpscaling;
  }

  @override
  int get hashCode =>
      Object.hash(imageProvider, width, height, policy, allowUpscaling);
}
