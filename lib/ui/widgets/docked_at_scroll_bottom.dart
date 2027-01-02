import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

enum _DockedSlot() {
  content,
  dock,
}

/// [content] in a vertical scroll view, with [dock] held at the bottom of the
/// view for as long as any of [content] is on screen. The dock takes its own
/// room after the content, so the end of the content scrolls clear of it.
///
/// The scroll view's padding below this widget must be [coveredBottom] alone,
/// so the dock comes to rest exactly where it was held.
class const DockedAtScrollBottom({
  super.key,
  required final Widget content,
  required final Widget dock,

  /// Height at the bottom of the scroll view that a tab bar covers; the dock
  /// sits on top of it.
  required final double coveredBottom,

  /// How far the dock reaches past the content on each side, over the scroll
  /// view's side padding. Taps there do not reach the dock, so its controls
  /// stay inside the content's width.
  final double sideOutset = 0,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _DockedLayout(
    content: content,
    dock: dock,
    coveredBottom: coveredBottom,
    sideOutset: sideOutset,
    scrollPosition: Scrollable.of(context).position,
  );
}

class const _DockedLayout({
  required final Widget content,
  required final Widget dock,
  required final double coveredBottom,
  required final double sideOutset,
  required final ScrollPosition scrollPosition,
}) extends SlottedMultiChildRenderObjectWidget<_DockedSlot, RenderBox> {
  @override
  Iterable<_DockedSlot> get slots => _DockedSlot.values;

  @override
  Widget childForSlot(_DockedSlot slot) => switch (slot) {
    _DockedSlot.content => content,
    _DockedSlot.dock => dock,
  };

  @override
  _RenderDocked createRenderObject(BuildContext context) =>
      _RenderDocked(coveredBottom, sideOutset, scrollPosition);

  @override
  void updateRenderObject(BuildContext context, _RenderDocked renderObject) =>
      renderObject
        ..coveredBottom = coveredBottom
        ..sideOutset = sideOutset
        ..scrollPosition = scrollPosition;
}

class _RenderDocked(
  var double _coveredBottom,
  var double _sideOutset,
  var ScrollPosition _scrollPosition,
) extends RenderBox
    with SlottedContainerRenderObjectMixin<_DockedSlot, RenderBox> {
  static const _gapAboveDock = 16.0;

  set coveredBottom(double height) {
    if (height == _coveredBottom) return;
    _coveredBottom = height;
    _moveDock();
  }

  set sideOutset(double outset) {
    if (outset == _sideOutset) return;
    _sideOutset = outset;
    markNeedsLayout();
  }

  set scrollPosition(ScrollPosition position) {
    if (position == _scrollPosition) return;
    if (attached) _scrollPosition.removeListener(_moveDock);
    _scrollPosition = position;
    if (attached) _scrollPosition.addListener(_moveDock);
    _moveDock();
  }

  RenderBox get _content => childForSlot(_DockedSlot.content)!;
  RenderBox get _dock => childForSlot(_DockedSlot.dock)!;

  void _moveDock() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scrollPosition.addListener(_moveDock);
  }

  @override
  void detach() {
    _scrollPosition.removeListener(_moveDock);
    super.detach();
  }

  @override
  void performLayout() {
    final double width = constraints.maxWidth;
    _content.layout(
      BoxConstraints.tightFor(width: width),
      parentUsesSize: true,
    );
    _dock.layout(
      BoxConstraints.tightFor(width: width + 2 * _sideOutset),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      Size(width, _content.size.height + _gapAboveDock + _dock.size.height),
    );
  }

  /// Read while painting and hit testing, never stored: scrolling moves the
  /// dock without a new layout.
  Offset get _dockOffset {
    final double lowest = size.height - _dock.size.height;
    final RenderAbstractViewport viewport = RenderAbstractViewport.of(this);
    final double viewBottom = globalToLocal(
      Offset(0, (viewport as RenderBox).size.height - _coveredBottom),
      ancestor: viewport,
    ).dy;
    final double held = viewBottom - _dock.size.height;
    return Offset(-_sideOutset, math.min(lowest, math.max(0, held)));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context
      ..paintChild(_content, offset)
      ..paintChild(_dock, offset + _dockOffset);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child != _dock) return;
    final Offset dockOffset = _dockOffset;
    transform.translateByDouble(dockOffset.dx, dockOffset.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: _dockOffset,
        position: position,
        hitTest: (result, dockPosition) =>
            _dock.hitTest(result, position: dockPosition),
      ) ||
      _content.hitTest(result, position: position);
}
