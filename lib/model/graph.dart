import 'dart:convert';
import 'dart:math';
import '../main.dart';

import 'package:vector_math/vector_math.dart';
import 'package:flutter/material.dart';
import 'config.dart';
import 'edge.dart';
import 'kd_tree.dart';
import 'node.dart';
import 'group.dart';

typedef NodeDataSerializer = dynamic Function(NodeContents data);
typedef NodeDataDeserializer = NodeContents Function(dynamic data);

class ForceDirectedGraph {
  final List<Node> nodes = [];
  final List<Edge> edges = [];
  final List<Group> groups = [];
  final GraphConfig config;

  /// Create an empty graph.
  ForceDirectedGraph({this.config = const GraphConfig()});

  /// Generate a random tree graph.
  /// [nodeCount] is the max node count.
  /// [maxDepth] is the max depth of the tree.
  /// [n] is the max children count of a node.
  /// [generator] is the generator of the node data. Make sure the data is unique.
  ForceDirectedGraph.generateNTree({
    required int nodeCount,
    required int maxDepth,
    required int n,
    required NodeContents Function() generator,
    this.config = const GraphConfig(),
  }) {
    Random random = Random();
    final root = Node(generator());
    nodes.add(root);
    _createNTree(root, nodeCount - 1, maxDepth - 1, n, random, generator);
  }

  /// Generate a graph with n nodes, no edges.
  /// [nodeCount] is the node count.
  /// [generator] is the generator of the node data. Make sure the data is unique.
  ForceDirectedGraph.generateNNodes({
    required int nodeCount,
    required NodeContents Function() generator,
    this.config = const GraphConfig(),
  }) {
    for (int i = 0; i < nodeCount; i++) {
      final node = Node(generator());
      nodes.add(node);
    }
  }

  NodeContents nodeDataFromMap(
    Map<String, dynamic> nd,
    NodeDataDeserializer? deserializeData1,
  ) {
    NodeContents nc = deserializeData1!(nd);
    //print('(FF1010)${nc}');
    return nc;
  }

  Node nodeFromMap(
    Map<String, dynamic> nodeComplete,
    NodeDataDeserializer? deserializeData2,
  ) {
    final nd = nodeComplete['data'];
    final pd = nodeComplete['position'];
    // print(
    //   '(FF1002)${nd}....${nodeComplete}>>>>${deserializeData2.runtimeType}',
    // );
    Node node = Node(
      nodeDataFromMap(nd, deserializeData2),
      Vector2(pd['x'], pd['y']),
    );
    return node;
  }

  Node? getNodeFromUidLocal(int? uid) {
    //print('(FF4020)${uid}....${nodes.length}');
    for (int i = 0; i < nodes.length; i++) {
      //print('(FF4021)${uid}....${nodes[i].data.uid},,,,${nodes[i]}');
      if (uid == nodes[i].data.uid) {
        return nodes[i];
      }
    }
    return null;
  }

  /// Create a graph from json.
  /// [resetPosition] will reset the position of the nodes.
  ForceDirectedGraph.fromJson(
    String json, {
    NodeDataDeserializer? deserializeData3,
    bool resetPosition = false,
    this.config = const GraphConfig(),
  }) {
    final Map<String, dynamic> decodedJson = jsonDecode(json);
    // print(
    //   '(FF1001)${json}....${decodedJson}>>>>${deserializeData3.runtimeType}',
    // );

    for (final nodeData in decodedJson['nodes']) {
      Node node = nodeFromMap(nodeData, deserializeData3);
      nodes.add(node);
      print('(FF1003A)${forceController.graph.nodes.length}%%%%${nodes.length}++++${node}....${node.data.uid},,,,${node.data.kind}----${node.data.doubleResult}');
      // print(
      //   '(FF1003B)${nodes.length}<<<<${node}....${(node.data as NodeContents).uid},,,,${node.position}',
      // );
    }
    //The argument type 'NodeDataDeserializer<T>?' can't be assigned to the parameter type 'NodeDataDeserializer<Node<dynamic>>?'.
    for (final edgeData in decodedJson['edges']) {
      // Node nodeAFromMap = nodeFromMap(edgeData['a'], deserializeData3);
      // Node nodeBFromMap = nodeFromMap(edgeData['b'], deserializeData3);
      int uidA = edgeData['uidA'];
      int uidB = edgeData['uidB'];
      EdgeExtra ee = EdgeExtra(
        isActiveParam: edgeData['edgeExtra']['isActive'],
        labelParam: edgeData['edgeExtra']['label'],
      );
      print('(FF1004)${edgeData}>>>>${uidA}????${uidB}----${ee}');
      // Node nodeA = getNodeFromUidLocal(uidA)!;
      // Node nodeB = getNodeFromUidLocal(uidB)!;
      Edge edge = Edge(uidA, uidB, ee);
      edges.add(edge);
      //print('(FF1005)${edge}');
    }
    if (decodedJson.keys.contains('groups')) {
      for (final groupData in decodedJson['groups']) {
        Group group = groupFromMap(groupData);
        groups.add(group);
        print(
          '(FH85)${groups.length}<<<<${group}....${group.name},,,,${group.nodeUids}',
        );
      }
    }
  }

  int addToGraphfromJson(
    String json, {
    NodeDataDeserializer? deserializeData3,
    int localUidMaster = 0,
  }) {
    final Map<String, dynamic> decodedJson = jsonDecode(json);
    print('(FS1)${json}....${decodedJson}>>>>${deserializeData3.runtimeType}');

    for (final nodeData in decodedJson['nodes']) {
      Node node = nodeFromMap(nodeData, deserializeData3);
      nodes.add(node);
      // //print('(FF1003A)${node}....${node.data!.uid},,,,${node.data.kind}----${node.data.doubleResult}');
      // print(
      //   '(FS2)${nodes.length}<<<<${node}....${(node.data as NodeContents).uid},,,,${node.position}',
      // );
    }
    //The argument type 'NodeDataDeserializer<T>?' can't be assigned to the parameter type 'NodeDataDeserializer<Node<dynamic>>?'.
    for (final edgeData in decodedJson['edges']) {
      Node nodeAFromMap = nodeFromMap(edgeData['a'], deserializeData3);
      Node nodeBFromMap = nodeFromMap(edgeData['b'], deserializeData3);
      EdgeExtra ee = EdgeExtra(
        isActiveParam: edgeData['edgeExtra']['isActive'],
        labelParam: edgeData['edgeExtra']['label'],
      );
      print('(FS3)${edgeData}>>>>${deserializeData3.runtimeType}????${ee}');
      Node nodeA = getNodeFromUidLocal(nodeAFromMap.data.uid)!;
      Node nodeB = getNodeFromUidLocal(nodeBFromMap.data.uid)!;
      Edge edge = Edge(nodeA.data.uid!, nodeB.data.uid!, ee);
      edges.add(edge);
      print('(FS4)${nodeA}....${nodeB},,,,${edge}');
    }
    if (decodedJson.keys.contains('groups')) {
      for (final groupData in decodedJson['groups']) {
        Group group = groupFromMap(groupData);
        // for (int i = 0; i < groups.length; i++) {
        //   if (groups[i].name == group.name) {
        //     group.name = group.name! + '_' + '${groups[i].groupInstanceNumber}';
        //   }
        // }
        groups.add(group);
        print(
          '(FS5)${groups.length}<<<<${group}....${group.name},,,,${group.nodeUids}',
        );
      }
    }

    Map<int, int> uidMap = {};
    for (var node in nodes) {
      if (node.data.uid! < 0) {
        int oldUid = node.data.uid!;
        debugPrint('(FT9)${oldUid}');
        uidMap[oldUid] = localUidMaster;
        localUidMaster++;
      }
    }
    for (var node in nodes) {
      if (node.data.uid! < 0) {
        node.data.uid = uidMap[node.data.uid];
      }
    }
    for (var edge in edges) {
      if (edge.uidA < 0) {
        edge.uidA = uidMap[edge.uidA]!;
      }
      if (edge.uidB < 0) {
        edge.uidB = uidMap[edge.uidB]!;
      }
    }
    for (var group in groups) {
      for (int i = 0; i < group.nodeUids!.length; i++) {
        if (group.nodeUids![i] < 0) {
          group.nodeUids![i] = uidMap[group.nodeUids![i]]!;
        }
      }
      if (group.groupNodeUid! < 0) {
        group.groupNodeUid = uidMap[group.groupNodeUid]!;
      }
    }
    return localUidMaster;
  }

  void _createNTree(
    Node node,
    int remainingNodes,
    int remainingDepth,
    int n,
    Random random,
    Function() generator,
  ) {
    if (remainingNodes <= 0 || remainingDepth == 0) {
      return;
    }

    int nodesAtThisLevel = min(n, remainingNodes);
    final children = [];
    for (int i = 0; i < nodesAtThisLevel; i++) {
      final newNode = Node(generator());
      children.add(newNode);
      addNode(newNode);
      addEdge(
        Edge(node.data.uid!, newNode.data.uid!, EdgeExtra(isActiveParam: true)),
      ); //TOD handle edgextra
      remainingNodes--;
    }

    for (final childNode in children) {
      if (remainingNodes <= 0) {
        break;
      }
      int childNodeCount = random.nextInt(remainingNodes + 1);
      _createNTree(
        childNode,
        childNodeCount,
        remainingDepth - 1,
        n,
        random,
        generator,
      );
      remainingNodes -= childNodeCount;
    }
  }

  void addNode(Node node) {
    if (nodes.contains(node)) {
      throw Exception('Node already exists');
    }
    nodes.add(node);
  }

  void addEdge(Edge edge) {
    if (edges.contains(edge)) {
      print('(FV1)Multiple edges between nodes');
      // throw Exception('Edge already exists');
      int? edgeIndex = getEdgeIntegerFromNodeUids(
        uidA: edge.uidA,
        uidB: edge.uidB,
      )!;
      edges[edgeIndex].edgeExtra.label =
          ((edges[edgeIndex].edgeExtra.label) ?? '') +
          kLabelSplitCharacter +
          ((edge.edgeExtra.label) ?? '');
    } else {
      dumpGraph();
      edges.add(edge);
      print('(FV2)${edge.angle}');
      dumpGraph();

    }
  }

  void deleteNode(Node node) {
    nodes.remove(node);
    edges.removeWhere((edge) => edge.uidA == node.data.uid || edge.uidB == node.data.uid);
  }

  void deleteEdge(Edge edge) {
    edges.remove(edge);
  }

  bool updateAllNodes() {
    final kdTree = KDTree.fromNode(nodes);
    for (final node in nodes) {
      final others = kdTree.findNeighbors(node.position, config.repulsionRange);
      for (final other in others) {
        if (node == other) continue;
        final repulsionForce = node.calculateRepulsionForce(
          other,
          k: config.repulsion,
        );
        print(
          '(FJ71)${repulsionForce}....${node.data.uid},,,,${other.data.uid}',
        );
        node.applyForce(repulsionForce);
      }
    }
    for (final edge in edges) {
      final attractionForce = edge.calculateAttractionForce(
        k: config.elasticity,
        length: config.length,
      );
      final attractionForceDirectionA = edge
          .calculateAttractionForceDirectionA();
      final fa = attractionForceDirectionA * attractionForce;

      print(
        '(FJ72)${fa}....${attractionForceDirectionA},,,,${attractionForce}++++${edge.uidA}----${edge.uidB}}',
      );
      Node? nodeA = getNodeFromUid(edge.uidA);
      Node? nodeB = getNodeFromUid(edge.uidB);
      nodeA!.applyForce(fa);
      nodeB!.applyForce(-fa);
    }
    bool positionUpdated = false;
    for (final node in nodes) {
      positionUpdated |= node.updatePosition(
        scaling: config.scaling,
        minVelocity: config.minVelocity,
        maxStaticFriction: config.maxStaticFriction,
        damping: config.damping,
      );
    }
    return positionUpdated;
  }

  void unStaticAllNodes() {
    for (final node in nodes) {
      node.unStatic();
    }
  }

  @override
  String toString() {
    return "\nnodes:\n$nodes,\nedges:\n$edges";
  }

  String toJson({NodeDataSerializer? serializeData}) {
    //print('(FF2001)${serializeData}....${nodes},,,,${edges}');
    return jsonEncode({
      'nodes': nodes
          .map(
            (e) => {
              'data': serializeData == null ? e.data : serializeData(e.data),
              'position': {'x': e.position.x, 'y': e.position.y},
            },
          )
          .toList(),
      'edges': edges
          .map(
            (e) => {
              'uidA': e.uidA,
              // 'a': /*serializeData == null ? e.a.data :*/ /*serializeData(e.a.data)*/
              //     {
              //       'data': serializeData == null
              //           ? e.a.data
              //           : serializeData(e.a.data),
              //       'position': {'x': e.a.position.x, 'y': e.a.position.y},
              //     },
              'uidB': e.uidB,
              // 'b': /*serializeData == null ? e.b.data : */ /*serializeData(e.a.data)*/
              //     {
              //       'data': serializeData == null
              //           ? e.b.data
              //           : serializeData(e.b.data),
              //       'position': {'x': e.b.position.x, 'y': e.b.position.y},
              //     },
              //
              // 'b': serializeData == null ? e.b.data : serializeData(e.b.data),
              'edgeExtra': e.edgeExtra.toJson(),
            },
          )
          .toList(),
      'groups': groups.map((e) => e.toJson()).toList(),
    });
  }

  String groupToJson({
    NodeDataSerializer? serializeData,
    required String groupName,
  }) {

    Group? group = getGroupFromGroupName(groupName);
    print('(UU100)${group}%%%%${serializeData}....${nodes},,,,${edges}****${groupName}');
    List<Node> nodesOfGroup = [];
    for (int i = 0; i < nodes.length; i++) {
      if ((group!.nodeUids)!.contains(nodes[i].data.uid!)) {
        Node negatedNode = cloneNode(nodes[i]);
        negatedNode.data.uid = -negatedNode.data.uid!;
        nodesOfGroup.add(negatedNode);
      }
    }
    int groupNodeUid = getGroupNodeUidFromGroupName(groupName)!;
    //  Node groupNode = getNodeFromUid(groupNodeUid)!;
    // nodesOfGroup.add(groupNode);
    List<Edge> edgesOfGroup = [];
    for (int i = 0; i < edges.length; i++) {
      int? uidA = edges[i].uidA;
      int? uidB = edges[i].uidB;
      debugPrint('(FS22A)${i}....${uidA},,,,${uidB}++++${group!.nodeUids}');
      if (((group!.nodeUids)!.contains(uidA)) &&
          ((group.nodeUids)!.contains(uidB))) {
        Edge negatedEdge = cloneEdge(edges[i]);
        negatedEdge.uidB = -negatedEdge.uidA!;
        negatedEdge.uidB = -negatedEdge.uidB!;
        edgesOfGroup.add(negatedEdge);
        debugPrint(
          '(FS22B)${i}....${edgesOfGroup.length},,,,${negatedEdge}++++${group.name}',
        );
      }
    }
    Group negatedGroup = cloneGroup(group!);
    for (int i = 0; i < group!.nodeUids!.length; i++) {
      negatedGroup.nodeUids![i] = -negatedGroup.nodeUids![i];
    }
    negatedGroup.groupNodeUid = -negatedGroup.groupNodeUid!;
    negatedGroup.name = (negatedGroup.name)!.toUpperCase();

    return jsonEncode({
      'nodes': nodesOfGroup
          .map(
            (e) => {
              'data': serializeData == null ? e.data : serializeData(e.data),
              'position': {'x': e.position.x, 'y': e.position.y},
            },
          )
          .toList(),
      'edges': edgesOfGroup
          .map(
            (e) => {
              'uidA' : e.uidA,
              // 'a': /*serializeData == null ? e.a.data :*/ /*serializeData(e.a.data)*/
              //     {
              //       'data': serializeData == null
              //           ? e.a.data
              //           : serializeData(e.a.data),
              //       'position': {'x': e.a.position.x, 'y': e.a.position.y},
              //     },
              'uidB': e.uidB,
              // 'b': /*serializeData == null ? e.b.data : */ /*serializeData(e.a.data)*/
              //     {
              //       'data': serializeData == null
              //           ? e.b.data
              //           : serializeData(e.b.data),
              //       'position': {'x': e.b.position.x, 'y': e.b.position.y},
              //     },
              //
              // 'b': serializeData == null ? e.b.data : serializeData(e.b.data),
              'edgeExtra': e.edgeExtra.toJson(),
            },
          )
          .toList(),
      'groups': [negatedGroup].map((e) => e.toJson()).toList(),
    });
  }


}
