import 'dart:math';
import 'package:force/main.dart';

import 'node.dart';

class Group {
  String? name;
  List<int>? nodeUids;
  bool? isVisible;
  int? groupNodeUid;
  bool? isCollapsed;
  int? groupInstanceNumber;
  String? linkLabel;

  Group({
    this.name,
    this.nodeUids,
    this.isVisible,
    this.groupNodeUid,
    this.groupInstanceNumber,
    this.linkLabel,
  });

  Map<String, dynamic> toJson() {
    Map<String, dynamic> m = {
      'name': name,
      'nodeUids': getStringFromNodeUids(nodeUids!),
      'isVisible': isVisible,
      'groupNodeUid': groupNodeUid,
      'isCollapsed': isCollapsed,
      'groupInstanceNumber': groupInstanceNumber,
      'linkLabel': linkLabel,
    };
    print(
      '(FH84)${this.name}....${this.nodeUids},,,,${this.groupNodeUid}@@@@${m}^^^^${this.groupInstanceNumber}',
    );
    return m;
  }

  String? getStringFromNodeUids(List<int> ni) {
    String json = '[';
    for (int i = 0; i < ni.length; i++) {
      String separator = ',';
      if (i == 0) {
        separator = '';
      }
      json = json + separator + ni[i].toString();
    }
    return json + ']';
  }
}

Group cloneGroup(Group g) {
  List<int>? nu;
  if (g.nodeUids != null) {
    nu = List<int>.from(g.nodeUids!);
  }
  int? nextInstanceNumber = getNextGroupInstanceNumber(groupName: g.name!);
  Group gg = Group(
    name: g.name,
    nodeUids: nu,
    isVisible: g.isVisible,
    groupNodeUid: g.groupNodeUid,
    // incomingLabels: g.incomingLabels,
    // outgoingLabels: g.outgoingLabels,
    groupInstanceNumber: nextInstanceNumber,
    linkLabel: g.linkLabel,
  );
  return gg;
}


int? getNextGroupInstanceNumber({String groupName = ''}) {
  int maxNumber = 0;
  for (int i = 0; i < forceController.graph.groups.length; i++) {
    int g = forceController.graph.groups[i].groupInstanceNumber ?? 0;
    print('(GG3)${groupName}....${i},,,,${forceController.graph.groups[i].name}++++${forceController.graph.groups[i].groupInstanceNumber}>>>>${g}');
    if ((forceController.graph.groups[i].name == groupName) &&
        (g >= maxNumber)) {
      maxNumber = g + 1;
    }
  }
  if (maxNumber == 0) return null;
  return maxNumber;
}
