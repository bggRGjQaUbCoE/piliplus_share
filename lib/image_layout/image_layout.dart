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

// ignore_for_file: library_private_types_in_public_api

import 'package:flutter/rendering.dart' show BoxHitTestResult, BoxParentData;
import 'package:flutter/widgets.dart';

typedef PImagePlaceholderBuilder =
    Widget? Function(
      BuildContext context,
      int? frame,
      bool wasSynchronouslyLoaded,
    );

typedef PImageProgressBuilder =
    Widget? Function(
      BuildContext context,
      ImageChunkEvent? loadingProgress,
    );

enum _ImageLayoutType { progress, placeholder, image }

class ImageLayout
    extends SlottedMultiChildRenderObjectWidget<_ImageLayoutType, RenderBox> {
  const ImageLayout({
    super.key,
    this.image,
    this.placeholder,
    this.progress,
  });

  final Widget? image;
  final Widget? placeholder;
  final Widget? progress;

  @override
  Widget? childForSlot(_ImageLayoutType slot) => switch (slot) {
    .progress => progress,
    .placeholder => placeholder,
    .image => image,
  };

  @override
  RenderImageLayout createRenderObject(BuildContext context) {
    return RenderImageLayout();
  }

  @override
  Iterable<_ImageLayoutType> get slots => _ImageLayoutType.values;
}

class RenderImageLayout extends RenderBox
    with SlottedContainerRenderObjectMixin<_ImageLayoutType, RenderBox> {
  RenderBox? get image => childForSlot(.image);
  RenderBox? get placeholder => childForSlot(.placeholder);
  RenderBox? get progress => childForSlot(.progress);

  @override
  void performLayout() {
    final constraints = this.constraints;

    if (constraints.hasTightWidth && constraints.hasTightHeight) {
      final biggest = constraints.biggest;
      final childC = BoxConstraints.tight(biggest);
      final progress = this.progress;
      if (progress != null) {
        progress.layout(childC);
        setBoxOffset(progress, .zero);
      }

      final placeholder = this.placeholder;
      if (placeholder != null) {
        placeholder.layout(childC);
        setBoxOffset(placeholder, .zero);
      }

      final image = this.image;
      if (image != null) {
        image.layout(childC);
        setBoxOffset(image, .zero);
      }

      size = biggest;
    } else {
      final progress = this.progress;
      if (progress != null) {
        progress.layout(constraints);
        setBoxOffset(progress, .zero);
      }

      final placeholder = this.placeholder;
      if (placeholder != null) {
        placeholder.layout(constraints, parentUsesSize: true);
        setBoxOffset(placeholder, .zero);
      }

      final image = this.image;
      if (image != null) {
        image.layout(constraints, parentUsesSize: true);
        setBoxOffset(image, .zero);
        size = image.size;
      } else {
        size = placeholder?.size ?? constraints.smallest;
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    void doPaint(RenderBox? child) {
      if (child != null) {
        context.paintChild(child, getBoxOffset(child) + offset);
      }
    }

    doPaint(image);
    doPaint(placeholder);
    doPaint(progress);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final placeholder = this.placeholder;
    if (placeholder != null) {
      final isHit = onHitTestChild(placeholder, result, position: position);
      if (isHit) return true;
    }
    final image = this.image;
    if (image != null) {
      return onHitTestChild(image, result, position: position);
    }
    return false;
  }
}

Offset getBoxOffset(RenderBox child) {
  return (child.parentData as BoxParentData).offset;
}

void setBoxOffset(RenderBox child, Offset offset) {
  (child.parentData as BoxParentData).offset = offset;
}

bool onHitTestChild(
  RenderBox child,
  BoxHitTestResult result, {
  required Offset position,
}) {
  return result.addWithPaintOffset(
    offset: getBoxOffset(child),
    position: position,
    hitTest: (result, transformed) =>
        child.hitTest(result, position: transformed),
  );
}
