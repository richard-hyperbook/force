import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:vector_math/vector_math.dart' as vector;

import '../model/edge.dart';
import '../model/graph.dart';
import '../model/node.dart';
import 'edge_widget.dart';
import 'force_directed_graph_controller.dart';
import 'node_widget.dart';
import '../main.dart';

/// A builder that builds a node.
/// [context] is the build context.
/// [data] is the data of the node.
typedef NodeBuilder = Widget Function(BuildContext context, NodeContents data);

/// A builder that builds an edge.
/// [context] is the build context.
/// [a] is the data of the node at the start of the edge.
/// [b] is the data of the node at the end of the edge.
/// [distance] is the distance between the two nodes.
typedef EdgeBuilder =
    Widget Function(
      BuildContext context,
      NodeContents a,
      NodeContents b,
      double distance,
    );

/// A widget that displays a force-directed graph.
class ForceDirectedGraphWidget extends StatefulWidget {
  const ForceDirectedGraphWidget({
    super.key,
    required this.controller,
    this.cachePaintOffset = 50,
    this.edgeAlwaysUp = true,
    required this.nodesBuilder,
    required this.edgesBuilder,
    this.onDraggingStart,
    this.onDraggingUpdate,
    this.onDraggingEnd,
  }) : assert(cachePaintOffset >= 0);

  /// The controller of the graph.
  final ForceDirectedGraphController controller;

  /// Used to optimize drawing performance.
  /// When the center of the node is out of the screen by more than this offset,
  /// the drawing will stop.
  final double cachePaintOffset;

  /// Whether the edges are always up.
  final bool edgeAlwaysUp;

  /// The builder of the nodes.
  final NodeBuilder nodesBuilder;

  /// The builder of the edges.
  final EdgeBuilder edgesBuilder;

  /// Called when a node is start dragging.
  final void Function(NodeContents data)? onDraggingStart;

  /// Called when a node is dragging.
  final void Function(NodeContents data)? onDraggingUpdate;

  /// Called when a node is end dragging.
  final void Function(NodeContents data)? onDraggingEnd;

  @override
  State<ForceDirectedGraphWidget> createState() => _ForceDirectedGraphState();
}

class _ForceDirectedGraphState extends State<ForceDirectedGraphWidget>
    with SingleTickerProviderStateMixin {
  ForceDirectedGraphController get _controller => widget.controller;
  late Ticker _ticker;
  double _scale = 1.0;
  Rect paintBound = Rect.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _controller.addListener(_onControllerChange);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onControllerChange() {
    if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final isMoving = _controller.graph.updateAllNodes();
    if (!isMoving) {
      _ticker.stop();
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant ForceDirectedGraphWidget oldWidget) {
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.removeListener(_onControllerChange);
      widget.controller.addListener(_onControllerChange);

      if (_ticker.isActive) {
        _ticker.stop();
      }
    }
    super.didUpdateWidget(oldWidget);
  }

  bool _isLineIntersectsRect(Offset p1, Offset p2, Rect rect) {
    // Rect four corners
    Offset topLeft = rect.topLeft;
    Offset topRight = rect.topRight;
    Offset bottomLeft = rect.bottomLeft;
    Offset bottomRight = rect.bottomRight;

    // Check if the line segment intersects any of the sides of the Rect
    return _isLineIntersect(p1, p2, topLeft, topRight) ||
        _isLineIntersect(p1, p2, topLeft, bottomLeft) ||
        _isLineIntersect(p1, p2, topRight, bottomRight) ||
        _isLineIntersect(p1, p2, bottomLeft, bottomRight);
  }

  bool _isLineIntersect(Offset p1, Offset p2, Offset q1, Offset q2) {
    double cross1 = _crossProduct(p1, p2, q1);
    double cross2 = _crossProduct(p1, p2, q2);
    double cross3 = _crossProduct(q1, q2, p1);
    double cross4 = _crossProduct(q1, q2, p2);

    // If the two cross products have different signs,
    // then the line segments are on opposite sides of the rectangle,
    // so they must intersect.
    return (cross1 * cross2 < 0) && (cross3 * cross4 < 0);
  }

  double _crossProduct(Offset a, Offset b, Offset c) {
    // Calculate the cross product of vectors AB and AC
    double y1 = b.dy - a.dy;
    double x1 = b.dx - a.dx;
    double y2 = c.dy - a.dy;
    double x2 = c.dx - a.dx;

    return (x1 * y2) - (x2 * y1);
  }

  bool _inRect(Offset offset, Rect rect) {
    return offset.dx >= rect.left &&
        offset.dx <= rect.right &&
        offset.dy >= rect.top &&
        offset.dy <= rect.bottom;
  }

  @override
  Widget build(BuildContext context) {
    final nodes = _controller.graph.nodes
        .where((element) {
          final offset = Offset(element.position.x, element.position.y);
          return _inRect(offset, paintBound);
        })
        .map((e) {
          final child = widget.nodesBuilder(context, e.data);
          assert(child is! NodeWidget);
          return NodeWidget(node: e, child: child);
        });

    final edges = _controller.graph.edges
        .where((element) {
          // print(
          //   '(FF3001)${element.a.position.x},,,,${element.a.position.y},,,,${element.distance}....',
          // );
      Node? nodeA = getNodeFromUid(element.uidA);
      Node? nodeB = getNodeFromUid(element.uidB);
          final a = Offset(nodeA!.position.x, nodeA!.position.y);
          final b = Offset(nodeB!.position.x, nodeB!.position.y);
          //print('(FF3002)${a}...${b}');
          return _inRect(a, paintBound) ||
              _inRect(b, paintBound) ||
              _isLineIntersectsRect(a, b, paintBound);
        })
        .map((e) {
          final child = widget.edgesBuilder(
            context,
            e.getNodeFromUid(e.uidA)!.data,
            e.getNodeFromUid(e.uidB)!.data,
            e.distance,
          );
          assert(child is! EdgeWidget);
          //print('(FF3003)${e}...${child.toStringDeep()}');
          return EdgeWidget(edge: e, child: child);
        });

    return GestureDetector(
      onScaleStart: (details) {
        _scale = _controller.scale;
      },
      onScaleUpdate: (details) {
        final scale = (_scale * details.scale).clamp(
          _controller.minScale,
          _controller.maxScale,
        );
        _controller.scale = scale;
      },
      child: NotificationListener<PaintBoundChangeNotification>(
        onNotification: (notification) {
          paintBound = notification.paintBound;
          return true;
        },
        child: RepaintBoundary(
          child: ClipRect(
            child: ForceDirectedGraphBody(
              controller: _controller,
              cachePaintOffset: widget.cachePaintOffset,
              graph: _controller.graph,
              scale: _controller.scale,
              edgeAlwaysUp: widget.edgeAlwaysUp,
              nodes: nodes,
              edges: edges,
              onDraggingStart: (data) {
                widget.onDraggingStart?.call(data);
              },
              onDraggingEnd: (data) {
                widget.onDraggingEnd?.call(data);
              },
              onDraggingUpdate: (data) {
                widget.onDraggingUpdate?.call(data);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class ForceDirectedGraphBody extends MultiChildRenderObjectWidget {
  final ForceDirectedGraph graph;
  final ForceDirectedGraphController controller;
  final double scale;
  final double cachePaintOffset;
  final bool edgeAlwaysUp;
  final void Function(dynamic data) onDraggingStart;
  final void Function(dynamic data) onDraggingEnd;
  final void Function(dynamic data) onDraggingUpdate;

  ForceDirectedGraphBody({
    Key? key,
    required this.controller,
    required this.graph,
    required this.scale,
    required this.edgeAlwaysUp,
    required Iterable<NodeWidget> nodes,
    required Iterable<EdgeWidget> edges,
    required this.onDraggingUpdate,
    required this.onDraggingStart,
    required this.onDraggingEnd,
    required this.cachePaintOffset,
  }) : super(key: key, children: [...edges, ...nodes]);

  @override
  ForceDirectedGraphRenderObject createRenderObject(BuildContext context) {
    return ForceDirectedGraphRenderObject(
      graph: graph,
      scale: scale,
      cachePaintOffset: cachePaintOffset,
      edgeAlwaysUp: edgeAlwaysUp,
      controller: controller,
      onDraggingUpdate: onDraggingUpdate,
      onDraggingStart: onDraggingStart,
      onDraggingEnd: onDraggingEnd,
      onPaintBoundChange: (Rect rect) {
        PaintBoundChangeNotification(rect).dispatch(context);
      },
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    ForceDirectedGraphRenderObject renderObject,
  ) {
    renderObject
      ..graph = graph
      ..cachePaintOffset = cachePaintOffset
      ..edgeAlwaysUp = edgeAlwaysUp
      ..scale = scale;
  }
}

class ForceDirectedGraphRenderObject extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, ForceDirectedGraphParentData>,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          ForceDirectedGraphParentData
        > {
  ForceDirectedGraphRenderObject({
    required ForceDirectedGraph graph,
    required double cachePaintOffset,
    required double scale,
    required bool edgeAlwaysUp,
    required this.controller,
    required this.onDraggingUpdate,
    required this.onDraggingStart,
    required this.onDraggingEnd,
    required this.onPaintBoundChange,
  }) : _graph = graph,
       _cachePaintOffset = cachePaintOffset,
       _edgeAlwaysUp = edgeAlwaysUp,
       _scale = scale;

  final ForceDirectedGraphController controller;

  final void Function(dynamic data) onDraggingStart;
  final void Function(dynamic data) onDraggingUpdate;
  final void Function(dynamic data) onDraggingEnd;
  final void Function(Rect bound) onPaintBoundChange;

  ForceDirectedGraph _graph;

  set graph(ForceDirectedGraph value) {
    _graph = value;
    markNeedsPaint();
  }

  Rect _canPaintBound = Rect.zero;

  set canPaintBound(Rect value) {
    if (value == _canPaintBound) {
      return;
    }
    _canPaintBound = value;
    onPaintBoundChange(value);
  }

  double _scale;

  set scale(double value) {
    if (value == _scale) {
      return;
    }
    _scale = value;
    canPaintBound = Rect.fromLTRB(
      (-size.width / 2 - cachePaintOffset) / _scale,
      (-size.height / 2 - cachePaintOffset) / _scale,
      (size.width / 2 + cachePaintOffset) / _scale,
      (size.height / 2 + cachePaintOffset) / _scale,
    );
    markNeedsPaint();
  }

  double _cachePaintOffset;

  set cachePaintOffset(double value) {
    if (value == _cachePaintOffset) {
      return;
    }
    _cachePaintOffset = value;
    canPaintBound = Rect.fromLTRB(
      (-size.width / 2 - cachePaintOffset) / _scale,
      (-size.height / 2 - cachePaintOffset) / _scale,
      (size.width / 2 + cachePaintOffset) / _scale,
      (size.height / 2 + cachePaintOffset) / _scale,
    );
    markNeedsPaint();
  }

  double get cachePaintOffset => _cachePaintOffset;

  bool _edgeAlwaysUp;

  set edgeAlwaysUp(bool value) {
    if (value == _edgeAlwaysUp) {
      return;
    }
    _edgeAlwaysUp = value;
    markNeedsPaint();
  }

  bool get edgeAlwaysUp => _edgeAlwaysUp;

  // layout and paint logic ==============================================================

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! ForceDirectedGraphParentData) {
      child.parentData = ForceDirectedGraphParentData();
    }
  }

  @override
  void performLayout() {
    RenderBox? child = firstChild;
    while (child != null) {
      final parentData = child.parentData! as ForceDirectedGraphParentData;
      child.layout(const BoxConstraints());
      child = parentData.nextSibling;
    }
  }

  Size? _oldSize;

  @override
  void performResize() {
    super.performResize();
    if (_oldSize != size) {
      canPaintBound = Rect.fromLTRB(
        (-size.width / 2 - cachePaintOffset) / _scale,
        (-size.height / 2 - cachePaintOffset) / _scale,
        (size.width / 2 + cachePaintOffset) / _scale,
        (size.height / 2 + cachePaintOffset) / _scale,
      );
      _oldSize = size;
    }
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    final center = offset + size.center(Offset.zero);
    context.canvas.save();
    context.canvas.translate(center.dx, center.dy);
    context.canvas.scale(_scale, _scale);

    RenderBox? child = firstChild;
    while (child != null) {
      context.canvas.save();

      final parentData = child.parentData! as ForceDirectedGraphParentData;
      final childCenter = child.size.center(Offset.zero);

      if (parentData.node != null) {
        // paint node
        final node = parentData.node!;
        final moveOffset = Offset(node.position.x, -node.position.y);
        final finalOffset = -childCenter + moveOffset;
        print(
          '(FH1)${node.data.uid}....${moveOffset},,,,${finalOffset}++++${center.dx}****${center.dy}',
        );
        context.paintChild(child, finalOffset);
        print('(FH1B)');
        final childOffset = moveOffset + center - offset - childCenter;
        print('(FH1B)');

        parentData.transform
          ..setIdentity()
          ..translate(center.dx, center.dy)
          ..scale(_scale, _scale)
          ..translate(-center.dx, -center.dy)
          ..translate(childOffset.dx, childOffset.dy);
        print('(FH1C)');

      } else if (parentData.edge != null) {
        // paint edge
        final edge = parentData.edge!;
        Node? nodeA = getNodeFromUid(edge.uidA);
        Node? nodeB = getNodeFromUid(edge.uidB);
        final edgeCenter = (nodeA!.position + nodeB!.position) / 2;
        final moveOffset = Offset(edgeCenter.x, -edgeCenter.y);
        final finalOffset = -childCenter + moveOffset;
        print(
          '(FH2)${edge.uidA}>>>>${edge.uidB}....${moveOffset},,,,${finalOffset}++++${center.dx}****${center.dy}',
        );
        print('(FH1D)');

        final angle = edgeAlwaysUp ? edge.angle : edge.rawAngle;
        context.canvas
          ..translate(moveOffset.dx, moveOffset.dy)
          ..rotate(angle)
          ..translate(-moveOffset.dx, -moveOffset.dy);
        context.paintChild(child, finalOffset);
       //  context.paintChild(ChildType(), offset)
        print('(FFE50)${child.runtimeType}....${child}');

        final childOffset = moveOffset + center - offset - childCenter;

        parentData.transform
          ..setIdentity()
          ..translate(center.dx, center.dy)
          ..scale(_scale, _scale)
          ..translate(-center.dx, -center.dy)
          ..translate(
            childOffset.dx + childCenter.dx,
            childOffset.dy + childCenter.dy,
          )
          ..rotateZ(angle)
          ..translate(-childCenter.dx, -childCenter.dy);
        print('(FH1E)');
        // print(
        //   '(FF3010)${edge.a.data.uid}....${edge.b.data.uid},,,,${edgeCenter}====${angle}',
        // );
      } else {
        throw Exception('Unknown child'); // coverage:ignore-line
      }
      print('(FH1P)');
      context.canvas.restore();
      print('(FH1Q)');
      child = parentData.nextSibling;
      print('(FH1R)');
    }
    context.canvas.restore();
    print('(FH1S)');
  }

  // hit logic ================================================================

  Node? _hitNode;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var child = lastChild;
    while (child != null) {
      final childParentData = child.parentData! as ForceDirectedGraphParentData;
      final bool isHit = result.addWithPaintTransform(
        transform: childParentData.transform,
        position: position,
        hitTest: (BoxHitTestResult result, Offset transformed) {
          return child!.hitTest(result, position: transformed);
        },
      );
      if (isHit) {
        if (childParentData.node != null) {
          if (!_isDragging) {
            _hitNode = childParentData.node;
          }
        }
        return true;
      }
      child = childParentData.previousSibling;
    }
    if (!_isDragging) {
      _hitNode = null;
    }
    return false;
  }

  @override
  bool hitTestSelf(Offset position) => true;

  vector.Vector2? _downPosition;
  bool _isDragging = false;

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    assert(debugHandleEvent(event, entry));
    if (event is PointerDownEvent) {
      if (_hitNode != null) {
        _isDragging = true;
        onDraggingStart(_hitNode!.data);
        _downPosition = _hitNode!.position;
        _graph.unStaticAllNodes();
        _hitNode!.static();
      }
    } else if (event is PointerMoveEvent) {
      if (_hitNode != null && _isDragging) {
        // move node
        onDraggingUpdate(_hitNode!.data);
        _downPosition =
            _downPosition! +
            vector.Vector2(event.delta.dx / _scale, -event.delta.dy / _scale);
        _hitNode!.position = _downPosition!;
        markNeedsPaint();
        WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
          controller.needUpdate();
        });
      } else {
        // move graph
        for (final node in _graph.nodes) {
          node.position += vector.Vector2(
            event.delta.dx / _scale,
            -event.delta.dy / _scale,
          );
        }
        markNeedsPaint();
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _isDragging = false;
      if (_hitNode != null) {
        _hitNode?.unStatic();
        onDraggingEnd(_hitNode!.data);
        WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
          controller.needUpdate();
        });
      }
      _downPosition = null;
      _hitNode = null;
    }
  }
}

class PaintBoundChangeNotification extends Notification {
  final Rect paintBound;

  PaintBoundChangeNotification(this.paintBound);
}

class ForceDirectedGraphParentData extends ContainerBoxParentData<RenderBox> {
  Node? node;
  Edge? edge;
  final Matrix4 transform = Matrix4.zero();

  ForceDirectedGraphParentData();
}
/*

class CenteredColoredBox extends SingleChildRenderObjectWidget {
  const CenteredColoredBox({required this.color, Widget? child, Key? key})
      : assert(color != null),
        super(key: key, child: child);

  final Color color;

  @override
  RenderCenteredColoredBox createRenderObject(BuildContext context) {
    return RenderCenteredColoredBox(color: color);
  }

  @override
  void updateRenderObject(
      BuildContext context, RenderCenteredColoredBox renderObject) {
    renderObject.color = color;
  }
}

class RenderCenteredColoredBox extends RenderProxyBox {
  RenderCenteredColoredBox({required Color color, RenderBox? child})
      : _color = color,
        super(child);

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  Color get color => _color;
  Color _color;
  set color(Color value) {
    assert(value != null);
    if (value == _color) {
      return;
    }
    _color = value;
    markNeedsPaint();
  }

  @override
  void performLayout() {
    size = constraints.biggest;

    if (child != null) {
      child!.layout(constraints.loosen(), parentUsesSize: true);
      final childParentData = child!.parentData as BoxParentData;
      childParentData.offset = Alignment.center.alongOffset(size - child!.size as Offset);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.canvas.drawRect(offset & size, Paint()..color = color);
    if (child != null) {
      final childParentData = child!.parentData as BoxParentData;
      context.paintChild(child!, childParentData.offset + offset);
    }
  }
}

class ShirtWidget extends LeafRenderObjectWidget {
  final Color color;
  const ShirtWidget({
    Key? key,
    required this.color,
  }) : super(key: key);

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _ShirtRenderBox(color: color);
  }

  @override
  void updateRenderObject(
      BuildContext context, covariant _ShirtRenderBox renderObject) {
    renderObject.color = color;
  }
}

class _ShirtRenderBox extends RenderBox {
  Color _color;

  Color get color => _color;

  set color(Color value) {
    if (value == color) return;
    _color = color;
    markNeedsPaint();
  }

  _ShirtRenderBox({required Color color}) : _color = color;

  @override
  bool get sizedByParent => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;

    // DRAWiNG THE BACKGROUND
    canvas.drawRect(offset & size, Paint()..color = color);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    return Size(constraints.maxWidth, constraints.maxHeight);
  }
}

*/
