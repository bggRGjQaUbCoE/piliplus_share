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

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart'
    show RenderObjectVisitor, OpacityLayer, LayerHandle, BoxHitTestResult;
import 'package:flutter/widgets.dart';
import 'package:piliplus_share/image_layout/image_layout.dart';

class FadeImageLayout extends ImageLayout {
  const FadeImageLayout({
    super.key,
    super.image,
    super.placeholder,
    this.controller,
  });

  final AnimationController? controller;

  @override
  RenderImageLayout createRenderObject(BuildContext context) {
    return RenderFadeImageLayout(controller: controller);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderFadeImageLayout renderObject,
  ) {
    renderObject.controller = controller;
  }
}

class RenderFadeImageLayout extends RenderImageLayout {
  RenderFadeImageLayout({this._controller});

  AnimationController? _controller;
  set controller(AnimationController? value) {
    if (_controller == value) return;
    if (value != null) {
      _controller = value;
      _initAnim();
    } else {
      _cleanup();
    }
  }

  void _initAnim() {
    _imageLayer = LayerHandle<OpacityLayer>();
    _placeholderLayer = LayerHandle<OpacityLayer>();
    _controller!
      ..addListener(_updateOpacity)
      ..forward(from: 0).whenComplete(_onStopAnim);
  }

  int? _imageAlpha;
  int? _placeholderAlpha;
  LayerHandle<OpacityLayer>? _imageLayer;
  LayerHandle<OpacityLayer>? _placeholderLayer;

  void _onStopAnim() {
    if (!attached) return;
    _currentlyIsRepaintBoundary = null;
    markNeedsCompositingBitsUpdate();
    _cleanup();
  }

  void _cleanup() {
    _controller?.removeListener(_updateOpacity);
    _controller = null;
    _imageAlpha = null;
    _placeholderAlpha = null;
    _imageLayer?.layer = null;
    _imageLayer = null;
    _placeholderLayer?.layer = null;
    _placeholderLayer = null;
  }

  @override
  bool get isRepaintBoundary =>
      image != null && (_currentlyIsRepaintBoundary ?? false);
  bool? _currentlyIsRepaintBoundary;
  @override
  bool get alwaysNeedsCompositing => isRepaintBoundary;

  @override
  void detach() {
    _controller?.removeListener(_updateOpacity);
    super.detach();
  }

  void _updateOpacity() {
    if (!attached) return;
    final int? oldImageAlpha = _imageAlpha;
    final value = _controller!.value;
    _imageAlpha = ui.Color.getAlphaFromOpacity(Curves.easeIn.transform(value));
    _placeholderAlpha = ui.Color.getAlphaFromOpacity(
      Curves.easeOut.transform(1 - value),
    );
    if (oldImageAlpha != _imageAlpha) {
      final bool? wasRepaintBoundary = _currentlyIsRepaintBoundary;
      _currentlyIsRepaintBoundary = _imageAlpha != null;
      if (image != null && wasRepaintBoundary != _currentlyIsRepaintBoundary) {
        markNeedsCompositingBitsUpdate();
      }
      markNeedsPaint();
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final image = this.image;
    if (image != null) {
      return onHitTestChild(image, result, position: position);
    }
    return false;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final image = this.image;
    if (image != null) {
      final imageAlpha = _imageAlpha;
      final imageOffset = getBoxOffset(image) + offset;
      if (imageAlpha != null) {
        _imageLayer!.layer = context.pushOpacity(
          imageOffset,
          imageAlpha,
          (context, offset) => context.paintChild(image, offset),
          oldLayer: _imageLayer!.layer,
        );
      } else {
        _imageLayer?.layer = null;
        context.paintChild(image, imageOffset);
      }
    }
    final placeholder = this.placeholder;
    if (placeholder != null) {
      final placeholderAlpha = _placeholderAlpha;
      final placeholderOffset = getBoxOffset(placeholder) + offset;
      if (placeholderAlpha != null) {
        _placeholderLayer!.layer = context.pushOpacity(
          placeholderOffset,
          placeholderAlpha,
          (context, offset) => context.paintChild(placeholder, offset),
          oldLayer: _placeholderLayer!.layer,
        );
      } else {
        _placeholderLayer?.layer = null;
        if (image == null) {
          context.paintChild(placeholder, offset);
        }
      }
    }
  }

  @override
  void visitChildren(RenderObjectVisitor visitor) {
    final image = this.image;
    if (image != null && _imageAlpha != 0) {
      visitor(image);
    }
    final placeholder = this.placeholder;
    if (placeholder != null &&
        (image == null ||
            (_placeholderAlpha != null && _placeholderAlpha != 0))) {
      visitor(placeholder);
    }
  }

  @override
  void dispose() {
    _cleanup();
    super.dispose();
  }
}
