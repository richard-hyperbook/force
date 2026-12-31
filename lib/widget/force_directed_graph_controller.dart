import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';
import 'package:vector_math/vector_math.dart';

import '../model/edge.dart';
import '../model/graph.dart';
import '../model/node.dart';
import '../main.dart';

class ForceDirectedGraphController extends ChangeNotifier {
  final ForceDirectedGraph _graph;

  void saveSystem(){
    //pushSystem();
  }

  /// Set graph.
  set graph(ForceDirectedGraph graph) {
    _graph.nodes.clear();
    _graph.edges.clear();
    _graph.nodes.addAll(graph.nodes);
    _graph.edges.addAll(graph.edges);
   /* saveSystem();*/ notifyListeners();
  }

  /// Get graph.
  ForceDirectedGraph get graph => _graph;

  ForceDirectedGraphController({
    ForceDirectedGraph? graph,
    double minScale = 0.1,
    double maxScale = 2.0,
  }) : _graph = graph ?? ForceDirectedGraph(),
       assert(minScale <= maxScale),
       assert(minScale > 0),
       assert(maxScale > 0),
       _minScale = minScale,
       _maxScale = maxScale;

  /// Min scale of the graph.
  double _minScale;

  /// Max scale of the graph.
  double _maxScale;

  double get minScale => _minScale;

  double get maxScale => _maxScale;

  set minScale(double minScale) {
    assert(minScale <= _maxScale);
    assert(minScale > 0);
    _minScale = minScale;
  }

  set maxScale(double maxScale) {
    assert(maxScale >= _minScale);
    assert(maxScale > 0);
    _maxScale = maxScale;
  }

  double _scale = 1.0;

  /// Scale of the graph. Clamped between [minScale] and [maxScale].
  set scale(double scale) {
    _scale = scale.clamp(minScale, maxScale);
    _onScaleChange?.call(_scale);
   /* saveSystem();*/ notifyListeners();
  }

  Function(double scale)? _onScaleChange;

  void setOnScaleChange(Function(double scale) onScaleChange) {
    _onScaleChange = onScaleChange;
  }

  /// Scale of the graph. Clamped between [minScale] and [maxScale].
  double get scale => _scale;

  /// Center the graph.
  void center() {
    Vector2 sum = Vector2.zero();
    for (final node in _graph.nodes) {
      sum.add(node.position);
    }
    sum.scale(1.0 / _graph.nodes.length);
    locateToPosition(sum.x, sum.y);
   /* saveSystem();*/ notifyListeners();
  }

  /// Locate to the given position.
  void locateToPosition(double x, double y) {
    final position = Vector2(x, y);
    for (final node in _graph.nodes) {
      node.position -= position;
    }
    /*saveSystem();*/ notifyListeners();
  }

  /// Locate to the node with the given data.
  void locateTo(NodeContents data) {
    final located = _graph.nodes
        .firstWhereOrNull((element) => element.data == data)
        ?.position;
    if (located != null) {
      locateToPosition(located.x, located.y);
      /*saveSystem();*/ notifyListeners();
    }
  }

  /// Add node. Returns the added node.
  Node addNode(NodeContents data) {
    final node = Node(data);
    _graph.addNode(node);
    saveSystem(); notifyListeners();
    return node;
  }

  /// Add edge by node.
  void addEdgeByNode(Node a, Node b, EdgeExtra edgeExtra) {
    _graph.addEdge(a.connect(b, edgeExtra));
    saveSystem(); notifyListeners();
  }

  /// Add edge by data. If the node is not found, add it.
  void addEdgeByData(NodeContents a, NodeContents b, EdgeExtra? edgeExtra) {
    print('(UU300)${a.uid}....${b.uid}////${edgeExtra!.label}');
    final nodeA = _graph.nodes.firstWhere(
      (element) => element.data == a,
      orElse: () => addNode(a),
    );
    final nodeB = _graph.nodes.firstWhere(
      (element) => element.data == b,
      orElse: () => addNode(b),
    );
    addEdgeByNode(nodeA, nodeB, edgeExtra!);
    print('(UU301)${nodeA.data.uid}....${nodeB.data.uid}////${edgeExtra!.label}');
  }

  /// Delete node. If the node is not found, do nothing.
  void deleteNode(Node node) {
    _graph.nodes.remove(node);
    _graph.edges.removeWhere(
      (element) => element.uidA == node.data.uid || element.uidB == node.data.uid,
    );
    saveSystem(); notifyListeners();
  }

  /// Delete node by data. If the node is not found, do nothing.
  void deleteNodeByData(NodeContents data) {
    final node = _graph.nodes.firstWhereOrNull(
      (element) => element.data == data,
    );
    if (node != null) {
      deleteNode(node);
    }
  }

  /// Delete edge. If the edge is not found, do nothing.
  void deleteEdge(Edge edge) {
    print('(UU304}');
    _graph.edges.remove(edge);
    saveSystem(); notifyListeners();
  }

  /// Delete edge by data. If the edge is not found, do nothing.
  void deleteEdgeByData(NodeContents a, NodeContents b) {
    print('(UU308)');
    final nodeA = _graph.nodes.firstWhereOrNull((element) => element.data == a);
    final nodeB = _graph.nodes.firstWhereOrNull((element) => element.data == b);
    if (nodeA != null && nodeB != null) {
      final edge = _graph.edges.firstWhereOrNull(
        (element) => element.uidA == nodeA.data.uid && element.uidB == nodeB.data.uid,
      );
      if (edge != null) {
        deleteEdge(edge);
      }
    }
  }

  /// Notifies listeners that they should update.
  void needUpdate() {
   /* saveSystem();*/ notifyListeners();
  }

  /// Serialize to json.
  String toJson() {
    return _graph.toJson();
  }

  String groupToJson({required String groupName}) {
    return _graph.groupToJson(groupName: groupName);
  }

  List<String> graphStack = [];
  int stackIndex = 0;

  void pushSystem() {
    String graphAsJson = toJson();
    // print('(UN3)${graphAsJson}');
    if (stackIndex >= graphStack.length) {
      graphStack.add(graphAsJson);
      stackIndex = graphStack.length;
    } else {
      graphStack[stackIndex] = graphAsJson;
      stackIndex++;
    }
    print('(UN2push)${stackIndex}....${graphStack.length}');
    // if ((graphStack.length > 0)) {
    //   print('(UN5)${graphStack.last}');
    // }
  }
/*
  void popSystem() {



setState(() {
graph =
ForceDirectedGraph.fromJson(
        graphStack.last,
        deserializeData3:
        deserializeNodeContents, //as NodeDataDeserializer<NodeContents>,
      ),
    );
  }
  */
}

