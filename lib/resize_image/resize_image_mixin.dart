/*
 * This file is part of PiliPlus
 *
 * PiliPlus is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * PiliPlus is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with PiliPlus.  If not, see <https://www.gnu.org/licenses/>.
 */

import 'dart:async' show Timer;

import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/widgets.dart';
import 'package:piliplus_share/resize_image/image.dart';
import 'package:piliplus_share/resize_image/resize_image_provider.dart';

typedef ResizedImageLayoutCallback = void Function(Size size);

class ResizedImageWrapper extends SingleChildRenderObjectWidget {
  const ResizedImageWrapper({
    super.key,
    required this.layoutCallback,
    required Widget super.child,
  });

  final ResizedImageLayoutCallback layoutCallback;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderResizedImageWrapper(layoutCallback: layoutCallback);
  }
}

class _RenderResizedImageWrapper extends RenderProxyBox {
  _RenderResizedImageWrapper({required this.layoutCallback});

  final ResizedImageLayoutCallback layoutCallback;

  @override
  void performLayout() {
    final constraints = this.constraints;
    // assert(constraints.hasTightWidth || constraints.hasTightHeight);
    final childSize = (child!..layout(constraints, parentUsesSize: true)).size;
    size = childSize;
    layoutCallback(childSize);
  }
}

mixin ResizedImageMixin<T extends ResizedImage> on State<T> {
  late ResizeImageExt resizeImage;

  Widget resizedImageWrapper({required Widget child}) =>
      ResizedImageWrapper(layoutCallback: resizeIfNeeded, child: child);

  void initImage(ImageProvider image) {
    resizeImage = ResizeImageExt(image);
    if (_imgSize != null) {
      _onSetCacheSize();
    } else if (widget.isCacheWidth) {
      final width = widget.width;
      if (width != null) {
        _imgSize = Size(width, 0);
        resizeImage.width = width;
      }
    } else {
      final height = widget.height;
      if (height != null) {
        _imgSize = Size(0, height);
        resizeImage.height = height;
      }
    }
  }

  Size? _imgSize;
  Size? get imgSize => _imgSize;
  bool _isSameSize(Size lastSize, Size size) {
    if (widget.isCacheWidth) {
      return lastSize.width == size.width;
    }
    return lastSize.height == size.height;
  }

  void resizeIfNeeded(Size size) {
    if (_imgSize == null) {
      _imgSize = size;
      WidgetsBinding.instance.scheduleFrameCallback(_onResize);
    } else {
      if (_isSameSize(_imgSize!, size)) {
        _imgSize = size;
        return;
      }
      _imgSize = size;
      _resizeTimer?.cancel();
      _resizeTimer = Timer(const Duration(milliseconds: 300), _onResize);
    }
  }

  void _onResize([_]) {
    if (!mounted) return;
    if (_onSetCacheSize()) return;
    onResolveImage();
  }

  void onResolveImage();

  bool _onSetCacheSize() {
    if (widget.isCacheWidth) {
      final width = _imgSize!.width;
      if (resizeImage.width == width || _isInvalidSize(width)) {
        return true;
      }
      resizeImage.width = width;
    } else {
      final height = _imgSize!.height;
      if (resizeImage.height == height || _isInvalidSize(height)) {
        return true;
      }
      resizeImage.height = height;
    }
    return false;
  }

  static bool _isInvalidSize(double dimension) {
    return dimension == 0 || dimension == .infinity;
  }

  Timer? _resizeTimer;
  void _stopResizeTimer() {
    _resizeTimer?.cancel();
    _resizeTimer = null;
  }

  @override
  void dispose() {
    _stopResizeTimer();
    super.dispose();
  }
}
