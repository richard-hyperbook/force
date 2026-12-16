import 'dart:math';

import 'package:vector_math/vector_math.dart';

import 'node.dart';
import '../main.dart';

const String labelPrefix = 'x';

class EdgeExtra {

  //bool? isActive;
  String? label;
  EdgeExtra({bool? isActiveParam, String? labelParam}){
    // isActive = isActiveParam;
    if (labelParam == null){
      label = labelPrefix + labelMaster.toString();
      labelMaster++;
    } else {
      label = labelParam;
    }
  }

  Map<String, dynamic> toJson() {
    Map<String, dynamic> m = {
      // 'isActive': isActive,
      'label': label,
    };
    //print('(FF900)${this.isActive}////${m}');
    return m;
  }

  EdgeExtra.fromJson(Map<String, dynamic> json)
      : /*isActive = (json['isActive'] as bool),*/
       label = (json['label'] as String);
}

class Edge {
  // final Node a;
  // final Node b;
  int uidA;
  int uidB;
  final EdgeExtra edgeExtra;

  Edge(this.uidA, this.uidB, this.edgeExtra) {
    if (uidA == uidB) {
      throw Exception("Cannot create edge between the same node $uidA $uidB");
    }
  }

  Node? getNodeFromUid(int? uid) {
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (uid == forceController.graph.nodes[i].data.uid) {
        return forceController.graph.nodes[i];
      }
    }
    return null;
  }

  double get distance {
    Node? nodeA = getNodeFromUid(uidA);
    Vector2 positionA = nodeA!.position;
    Node? nodeB = getNodeFromUid(uidB);
    Vector2 positionB = nodeB!.position;
    return  positionA.distanceTo(positionB);
  }

  double get angle {
    Node? nodeA = getNodeFromUid(uidA);
    Vector2 positionA = nodeA!.position;
    Node? nodeB = getNodeFromUid(uidB);
    Vector2 positionB = nodeB!.position;
    final actualAngle = (positionA - positionB).angleToSigned(Vector2(0, -1));
    if (actualAngle >= 0 && actualAngle <= pi) {
      return actualAngle - pi / 2;
    } else {
      return actualAngle + pi / 2;
    }
  }

  double get rawAngle {
    Node? nodeA = getNodeFromUid(uidA);
    Vector2 positionA = nodeA!.position;
    Node? nodeB = getNodeFromUid(uidB);
    Vector2 positionB = nodeB!.position;
    return (positionA - positionB).angleToSigned(Vector2(1, 0));
  }

  /// Hooke's law calculates the elastic force
  double calculateAttractionForce({required double k, required double length}) {
    final distance = this.distance;
    final deformation = distance - length;
    return k * deformation;
  }

  /// Calculate the elastic force direction of node A
  Vector2 calculateAttractionForceDirectionA() {
    Node? nodeA = getNodeFromUid(uidA);
    Vector2 positionA = nodeA!.position;
    Node? nodeB = getNodeFromUid(uidB);
    Vector2 positionB = nodeB!.position;
    return (positionB - positionA).normalized();
  }

  /// Calculate the elastic force direction of node B
  Vector2 calculateAttractionForceDirectionB() {
    Node? nodeA = getNodeFromUid(uidA);
    Vector2 positionA = nodeA!.position;
    Node? nodeB = getNodeFromUid(uidB);
    Vector2 positionB = nodeB!.position;
    return (positionA - positionB).normalized();
  }

  @override
  String toString() {
    Node? nodeA = getNodeFromUid(uidA);
    print('(UU1)${uidA}....${nodeA},,,,${forceController.graph.nodes.length}');
    Vector2 positionA = nodeA!.position;
    Node? nodeB = getNodeFromUid(uidB);
    Vector2 positionB = nodeB!.position;
    return "Edge{a: ${uidA}, b: ${uidB}, distance: $distance, angle: $angle}";
  }

  @override
  bool operator ==(Object other) {
    if (other is Edge) {
      return (uidA == other.uidA && uidB == other.uidB) || (uidA == other.uidB && uidB == other.uidA);
    }
    return false;
  }

  @override
  int get hashCode {
    Node? nodeA = getNodeFromUid(uidA);
    Node? nodeB = getNodeFromUid(uidB);
    return nodeA.hashCode ^ nodeB.hashCode;}
}

Edge cloneEdge(Edge e){
  EdgeExtra eex = EdgeExtra(/*isActiveParam: e.edgeExtra.isActive,*/ labelParam: e.edgeExtra.label);
  Node? nodeA = getNodeFromUid(e.uidA);
  Node? nodeB = getNodeFromUid(e.uidB);
  Node a = cloneNode(nodeA!);
  Node b = cloneNode(nodeB!);
  Edge ee = Edge(a.data.uid!, b.data.uid!, eex);
  return ee;
}