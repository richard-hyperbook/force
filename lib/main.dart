import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
// import 'package:flutter_force_directed_graph/flutter_force_directed_graph.dart';
import 'package:matrix4_transform/matrix4_transform.dart';
import 'package:intl/intl.dart';
import 'package:toastification/toastification.dart';
import 'package:vector_math/vector_math.dart' as vector;
import 'flutter_force_directed_graph.dart';
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as models;
import 'dart:io';
import 'dart:convert';
import 'package:function_tree/function_tree.dart';
import 'package:expressions/expressions.dart';

const buildNumber = 32;
const double arrowHeight = 5;
const double arrowWidth = 15;
const double lineWidth = 2;
const double boxHeight = 10;
const double chainYincrement = boxHeight + 10;
const double charWidth = 10;
const double boxPadding = 5;
//NodeContents? edgeStartNodeContents;
const String kLabelSplitCharacter = '|';
const int kChainOffset = 20;

NodeContents? edgeInputNodeContentsA;
NodeContents? edgeCommonNodeContentsA;
NodeContents? edgeOutputNodeContentsA;
NodeContents? edgeInputNodeContentsB;
NodeContents? edgeCommonNodeContentsB;
NodeContents? edgeOutputNodeContentsB;
bool _running = true;

const kEndpoint = 'https://fra.cloud.appwrite.io/v1';
const kProjectID = '696ddda6001b28f2352e';
const kDevKey =
    '4de99514ee3d5a8fb3cdf236ba66a91e9bdb37c8397f9f98542530bd2f6a71797d93b068276fc23c0aba27cbd1e41912d4362456a9a167150bc5a2d66265b86a94229cfaf7d63181b173898e5f322b28f4d1c9a6c3470fa129f933062428ceb4806c26ca5bfa8e91d7e88f8dcbc430d1eb864016906a31d0dd78bf6a9450794d';
const kBucketID = '6a37881000326addb17a';
const kDatabaseID = '6a37a61700206fef051a';
const kSpreadsheets = 'spreadsheets';
const kGroups = 'groups';
const kColumnFilename = 'filename';
const kColumnJson = 'json';
const imageFilenameHead = kEndpoint + '/storage/buckets';
Group chosenGroup = nullGroup;
// NodeFunction chosenNodeFunction = NodeFunction.add;

Client? client;
Databases? appwriteDatabases;
Account? account;
Storage? storage;
Databases? databases;
TextEditingController filenameTextEditingController = TextEditingController(
  text: '',
);
TextEditingController dataEntryTextEditingController = TextEditingController(
  text: '',
);
TextEditingController groupNameTextEditingController = TextEditingController(
  text: '',
);

void moveNodesInGroupWithGroupNode(int groupNodeUid) {
  print('(FJ7)${groupNodeUid}');
  if (forceController.graph.groups.length < 1) return;
  Group? group;
  for (int i = 0; i < forceController.graph.groups.length; i++) {
    if (forceController.graph.groups[i].groupNodeUid == groupNodeUid) {
      group = forceController.graph.groups[i];
      break;
    }
  }
  Node groupNode = getNodeFromUid(groupNodeUid)!;
  vector.Vector2 groupNodePosition = groupNode.position!;
  if (group == null) return;
  for (int i = 0; i < forceController.graph.nodes.length; i++) {
    int nodeUid = forceController.graph.nodes[i].data.uid!;
    print(
      '(FJ6)${i}....${nodeUid},,,,${group.nodeUids}<<<<${groupNodePosition}',
    );
    if (group.nodeUids!.indexOf(nodeUid) != -1) {
      forceController.graph.nodes[i].position = groupNodePosition;
    }
  }
}

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ToastificationWrapper(
      config: const ToastificationConfig(
        alignment: Alignment.center,
        itemWidth: 440,
        animationDuration: Duration(milliseconds: 500),
        blockBackgroundInteraction: false,
      ),
      child: MaterialApp(
        title: 'Visual Spreadsheet ${buildNumber}',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(primarySwatch: Colors.blue),
        home: const MyHomePage(title: 'Visual Spreadsheet ${buildNumber}'),
      ),
    );
  }
}

enum NodeKind { kindError, /*kindGroup,*/ kindDouble, kindDateTime, kindString }

const NodeKind ke = NodeKind.kindError;
// const NodeKind kg = NodeKind.kindGroup;
const NodeKind kd = NodeKind.kindDouble;
const NodeKind kt = NodeKind.kindDateTime;
const NodeKind ks = NodeKind.kindString;

NodeKind? getNodeKindFromString(String s) {
  switch (s) {
    case 'kindError':
      return ke;
    // case 'kindGroup':
    //   return kg;
    case 'kindDouble':
      return kd;
    case 'kindDateTime':
      return kt;
    case 'kindString':
      return ks;
    default:
      return null;
  }
}

bool isKg(int? uid) {
  if (uid == null) return false;
  for (int i = 0; i < forceController.graph.groups.length; i++) {
    if (forceController.graph.groups[i].groupNodeUid == uid) {
      return true;
    }
  }
  return false;
}

bool isKgNode(Node? node) {
  if (node == null) return false;
  return isKg(node.data.uid!);
}

String? getStringFromNodeKind(NodeKind? k) {
  switch (k) {
    case ke:
      return 'kindError';
    // case kg:
    //   return 'kindGroup';
    case kd:
      return 'kindDouble';
    case kt:
      return 'kindDateTime';
    case ks:
      return 'kindString';
    default:
      return null;
  }
}

enum NodeOperation {
  noop,
  illegal,
  functionDouble,
  functionDayToDate,
  latestDate,
  functionDoubleToString,
}

// enum NodeFunction { nof, add, multiply, reciprocate }
//
// const NodeFunction kNof = NodeFunction.nof;
// const NodeFunction kAdd = NodeFunction.add;
// const NodeFunction kMultiply = NodeFunction.multiply;
// const NodeFunction kReciprocate = NodeFunction.reciprocate;

class NodeContents {
  int? uid;
  NodeKind? kind;
  String? input;
  double? doubleResult;
  DateTime? dateTimeResult;
  String? stringResult;
  bool? isStartNode;
  bool? isEndNode;
  bool? isHighlight;
  bool? isDataEntry;
  String? defaultLabel;

  //TextEditingController? textEditingController = TextEditingController(
  // text: '',
  // );
  NodeContents({
    required this.uid,
    required this.kind,
    this.input,
    this.doubleResult,
    this.dateTimeResult,
    this.stringResult,
    this.isStartNode,
    this.isEndNode,
    this.isHighlight,
    required this.isDataEntry,
    required this.defaultLabel,
  });

  Map<String, dynamic> toJson() {
    Map<String, dynamic> m = {
      'uid': uid,
      'kind': getStringFromNodeKind(kind),
      'input': input,
      'doubleResult': doubleResult,
      'dateTimeResult': dateTimeResult?.toIso8601String(),
      'stringResult': stringResult,
      'isStartNode': isStartNode,
      'isEndNode': isEndNode,
      'isHighlight': isHighlight,
      'isDataEntry': isDataEntry,
      'defaultLabel': defaultLabel,
    };
    print('(FF750)${this.defaultLabel}----${this.uid}....${this.kind},,,,${m}');
    return m;
  }

  /*NodeContents.fromJson(Map<String, dynamic> json)
    : uid = (json['uid'] as num?)?.toInt(),
      //json['uid'] as int,
      kind = getNodeKindFromString(json['kind']),
      //json['kind'] as NodeKind,
      input = json['input'] as String,
      doubleResult = (json['doubleResult'] as num?)?.toDouble(),
      //json['doubleResult'] as double,
      dateTimeResult = DateTime.parse(json['dateTimeResult'] as String),
      //json['dateTimeResult'] as DateTime,
      stringResult = json['stringResul'] as String,
      isStartNode = json['isStartNode'] as bool,
      isEndNode = json['isEndNode'] as bool;*/

  factory NodeContents.fromJson(Map<String, dynamic> json) => NodeContents(
    uid: json["uid"] as int,
    kind: getNodeKindFromString(json['kind'])!,
    input: json["input"] as String,
    doubleResult: json["doubleResult"] as double,
    dateTimeResult: DateTime.parse(json['dateTimeResult'] as String),
    stringResult: json["stringResult"] as String,
    isStartNode: json["isStartNode"] as bool,
    isEndNode: json["isEndNode"] as bool,
    isHighlight: json['isHighlight'] as bool,
    isDataEntry: json['isDataEntry'] as bool,
    defaultLabel: json['defaultLabel'] as String,
  );

  /*LinkItem.fromJson(Map<String, dynamic> json)
      : name = json['n'],
        url = json['u'];

  Map<String, dynamic> toJson() {
    return {
      'n': name,
      'u': url,
    };
    */

  factory NodeContents.nodeContentsfromJson(Map<String, dynamic> json) {
    return NodeContents(
      uid: (json['uid'] as num?)?.toInt(), //json['uid'] as int,
      kind: getNodeKindFromString(json['kind']), //json['kind'] as NodeKind,
      input: json['input'] as String,
      doubleResult: (json['doubleResult'] as num?)
          ?.toDouble(), //json['doubleResult'] as double,
      dateTimeResult: DateTime.parse(
        json['dateTimeResult'] as String,
      ), //json['dateTimeResult'] as DateTime,
      stringResult: json['stringResul'] as String,
      isDataEntry: json['isDataEntry'] as bool,
      defaultLabel: json['defaultLabel'] as String,
    );
  }
}

//The argument type 'NodeContents Function(Map<String, dynamic>)' can't be assigned to the parameter type 'NodeDataDeserializer<NodeContents>?'.
NodeContents deserializeNodeContents(dynamic d) {
  //print('(FF1005A)${d.runtimeType}');
  //Map<String, dynamic> nd = d['data'];
  var dd = d as Map<String, dynamic>;
  var nd = dd['data'];
  //print('(FF1005B)${d}....${dd}----${nd}----');
  if (nd == null) {
    nd = dd;
  }
  //print('(FF1005C)${nd['uid']}++++${nd['kind']}');
  return NodeContents(
    uid: nd['uid'],
    kind: getNodeKindFromString(nd['kind']) ?? kd,
    input: nd['input'],
    doubleResult: nd['doubleResult'],
    dateTimeResult: DateTime.tryParse(nd['dateTimeResult'] ?? ''),
    stringResult: nd['stringResul'],
    isStartNode: nd['isStartNode'],
    isEndNode: nd['isEndNode'],
    isHighlight: nd['isHighlight'],
    isDataEntry: nd['isDataEntry'],
    defaultLabel: nd['defaultLabel'],
  );
}

Group deserializeGroupContents(dynamic d) {
  print('(FH1005A)${d.runtimeType}');
  //Map<String, dynamic> nd = d['data'];
  var dd = d as Map<String, dynamic>;
  print('(FH1005B)${d}....${dd}');

  return Group(
    name: dd['name'],
    nodeUids: getNodeUidsFromString(dd['nodeUids']),
    isVisible: dd['input'],
  );
}

class Spreadsheet {}

class Arguments {
  Map<String, dynamic> args = {};
  Arguments(this.args);
  Arguments.clear() {
    args.clear();
  }
  void add(String name, dynamic value) {
    this.args[name] = value;
  }

  List<dynamic> values() {
    List<dynamic> vv = [];
    for (var v in this.args.values) {
      vv.add(v);
    }
    return vv;
  }
}

List<int> getNodeUidsFromString(String s) {
  List<int> ni = [];
  List<String> ss = s.split(',');
  for (int i = 0; i < ss.length; i++) {
    int? uid = int.tryParse(ss[i]);
    if (uid != null) {
      ni.add(uid);
    }
  }
  return ni;
}

final Group nullGroup = Group(name: '', nodeUids: [], isVisible: false);

Group groupFromMap(Map<String, dynamic> groupMap) {
  // String nodeUidsString = groupMap['nodeUids'];
  //
  // List<String> nodeUidsStringList = nodeUidsString.split(',');
  // List<int> nodeUidsList = [];
  // for (int i = 0; i < nodeUidsStringList.length; i++) {
  //   nodeUidsList.add(int.tryParse(nodeUidsStringList[i]) ?? -1);
  // }
  String guid = groupMap['nodeUids'];
  guid = guid.replaceAll('[', '');
  guid = guid.replaceAll(']', '');
  List<String> guidList = guid.split(',');
  List<int> g = [];
  for (int i = 0; i < guidList.length; i++) {
    g.add((int.tryParse(guidList[i])) ?? 0);
  }
  debugPrint('(FH86)${groupMap}....${guid},,,${guidList}++++${g}');

  Group group = Group(
    name: groupMap['name'],
    nodeUids: g,
    isVisible: groupMap['isVisible'],
    groupNodeUid: groupMap['groupNodeUid'],
  );
  print('(FH1002)${groupMap}====${group}');
  return group;
}

String groupsToJson() {
  List<Set<Map<String, dynamic>>> x = forceController.graph.groups
      .map((e) => {e.toJson()})
      .toList();
  print('(FH61)${x}');
  String s = jsonEncode({
    'groups': forceController.graph.groups.map((e) => e.toJson()).toList(),
  });
  print('(FH60)${s}');
  return s;
}

void loadGroupsFromJson(String json) {
  final decodedJson = jsonDecode(json);
  print('(FH70)${json}....${decodedJson}');
  for (final groupData in decodedJson['groups']) {
    Group group = groupFromMap(groupData);
    forceController.graph.groups.add(group);
    print('(FH7)${groupData}....${group}');
  }
}

Group? getGroupFromNodeUid(int? nodeUid) {
  print('(UU110)${nodeUid}');
  dumpGraph();
  if (nodeUid == null) return null;
  for (int i = 0; i < forceController.graph.groups.length; i++) {
    if (nodeUid == forceController.graph.groups[i].groupNodeUid) {
      return forceController.graph.groups[i];
    }
  }
  return null;
}

Group? getGroupFromGroupName(String? groupName) {
  if (groupName == null) return null;
  for (int i = 0; i < forceController.graph.groups.length; i++) {
    if (groupName == forceController.graph.groups[i].name) {
      return forceController.graph.groups[i];
    }
  }
  return null;
}

int? getGroupNodeUidFromGroupName(String? groupName) {
  if (groupName == null) return null;
  for (int i = 0; i < forceController.graph.groups.length; i++) {
    if (groupName == forceController.graph.groups[i].name) {
      return forceController.graph.groups[i].groupNodeUid!;
    }
  }
  return null;
}

int? getGroupIndexFromGroupName(String? groupName) {
  if (groupName == null) return null;
  for (int i = 0; i < forceController.graph.groups.length; i++) {
    if (forceController.graph.groups[i].name == groupName) {
      return i;
    }
  }
  return null;
}

late final ForceDirectedGraphController forceController;

List<EdgeExtra> _edgeExtras = [];

void dumpGraph() {
  print('1');
  for (var node in forceController.graph.nodes) {
    print(
      // '(FFDN)--x>${node.position.x}--y>${node.position.y}>>>>${node.data.uid}<<<<${node.data.input}££££${node.data.kind};;;;${node.data.doubleResult}::::${node.data.dateTimeResult}@@@@${node.data.stringResult}}',
      '(FFDN)${node.data.uid}<<<<${node.data.input}££££${node.data.kind};;;;${node.data.doubleResult}::::${node.data.dateTimeResult}@@@@${node.data.stringResult}}',
    );
  }
  for (var edge in forceController.graph.edges) {
    print('(FFDE)${edge.uidA}!!!!${edge.uidB}....${edge.edgeExtra.label}');
  }
  for (int i = 0; i < forceController.graph.groups.length; i++) {
    print(
      '(FFDF)${forceController.graph.groups[i].name}....${forceController.graph.groups[i].nodeUids},,,,${forceController.graph.groups[i].isVisible}||||${forceController.graph.groups[i].groupNodeUid}::::${forceController.graph.groups[i].isCollapsed}}',
    );
  }
}

int? getEdgeIntegerFromNodeUids({int? uidA, int? uidB}) {
  for (int i = 0; i < forceController.graph.edges.length; i++) {
    if ((forceController.graph.edges[i].uidA == uidA) &&
        (forceController.graph.edges[i].uidB == uidB)) {
      return i;
    }
  }
  return null;
}

Edge? getEdgeFromNodeUids({int? uidA, int? uidB}) {
  int? i = getEdgeIntegerFromNodeUids(uidA: uidA, uidB: uidB);
  if (i == null) return null;
  return forceController.graph.edges[i];
}

EdgeExtra? getEdgeExtraFromNodeUids({int? uidA, int? uidB}) {
  int? i = getEdgeIntegerFromNodeUids(uidA: uidA, uidB: uidB);
  if (i == null) return null;
  return forceController.graph.edges[i].edgeExtra;
}

Node? getNodeFromUid(int? uid) {
  //print('(FF3020)${uid}....${_controller.graph.nodes.length}');
  for (int i = 0; i < forceController.graph.nodes.length; i++) {
    // print(
    //   '(FF3021)${uid}....${_controller.graph.nodes[i].data.uid},,,,${_controller.graph.nodes[i]}',
    // );
    if (uid == forceController.graph.nodes[i].data.uid) {
      return forceController.graph.nodes[i];
    }
  }
  return null;
}

int? getNodeIndexFromUid(int? uid) {
  for (int i = 0; i < forceController.graph.nodes.length; i++) {
    if (forceController.graph.nodes[i].data.uid == uid) {
      return i;
    }
  }
  return null;
}

String? getEdgeLabel({int? uidA, int? uidB}) {
  //1print(
  //1 '(FF760B)${uidA}....${uidB},,,,${getEdgeExtra(uidA: uidA, uidB: uidB)}',
  //1 );
  EdgeExtra? ee = getEdgeExtraFromNodeUids(uidA: uidA, uidB: uidB);
  return ee!.label;
}

void setEdgeLabel({int? uidA, int? uidB, String? label}) {
  int? i = getEdgeIntegerFromNodeUids(uidA: uidA, uidB: uidB);
  print('(UU30)${uidA}....${uidB}++++${i}');
  if (i == null) return;
  if ((forceController.graph.edges[i].edgeExtra.label == null) ||
      (forceController.graph.edges[i].edgeExtra.label == '')) {
    forceController.graph.edges[i].edgeExtra.label = label;
  } else {
    forceController.graph.edges[i].edgeExtra.label =
        // (_controller.graph.edges[i].edgeExtra.label)! +
        // kLabelSplitCharacter +
        (label ?? '');
  }
}

void addEdgeByData({
  required NodeContents? nodeA,
  required NodeContents? nodeB,
  // required bool? isActive,
  String? label,
}) {
  // String actualLabel = label?? 'x${labelMaster}';
  String? localLabel;
  if (label != null) {
    localLabel = label;
  } else {
    if (nodeA!.defaultLabel != null) {
      localLabel = nodeA.defaultLabel;
    }
  }
  debugPrint('(FQ4)${nodeA!.uid}!!!!${nodeB!.uid}****${nodeA.defaultLabel}');
  forceController.addEdgeByData(
    nodeA,
    nodeB,
    EdgeExtra(labelParam: localLabel),
  );

  // print(
  //   '(FF761)${nodeA.uid}....${nodeB.uid},,,,${isActive}++++${getEdgeExtraFromNodeUids(uidA: nodeA.uid, uidB: nodeB.uid)!.isActive})}',
  // );
  //dumpGraph();
}

void deleteEdgeByData({
  required NodeContents? nodeA,
  required NodeContents? nodeB,
}) {
  forceController.deleteEdgeByData(nodeA!, nodeB!);
}

void moveEdge({int? oldUidA, int? oldUidB, int? newUidA, int? newUidB}) {
  int? edgeIndex = getEdgeIntegerFromNodeUids(uidA: oldUidA, uidB: oldUidB)!;
  if (edgeIndex == null) return;
  forceController.graph.edges[edgeIndex].uidA = newUidA!;
  forceController.graph.edges[edgeIndex].uidB = newUidB!;
}

int uidMaster = 1;
int labelMaster = 1;

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  // int _nodeCount = 0;
  // final Set<NodeContents> _nodes = {};
  // final Set<String> _edges = {};
  double _scale = 1.0;
  int _locatedTo = 0;
  NodeContents? _draggingData;
  String? _json;

  void initAppwrite() {
    client = Client()
        .setEndpoint(kEndpoint)
        .setProject(kProjectID)
        .setDevKey(kDevKey)
        .setSelfSigned();
    account = Account(client!);
    storage = Storage(client!);
    databases = Databases(client!);
  }

  @override
  void initState() {
    super.initState();
    initAppwrite();

    uidMaster = 1;
    labelMaster = 1;
    forceController =
        ForceDirectedGraphController(
          graph: ForceDirectedGraph.generateNTree(
            config: GraphConfig(elasticity: 0.15),
            nodeCount: 1,
            maxDepth: 20,
            n: 4,
            generator: () {
              int uid = uidMaster;
              uidMaster++;
              return NodeContents(
                kind: kd,
                uid: uid,
                input: '',
                isDataEntry: false,
                defaultLabel: null,
              );
            },
          ),
        )..setOnScaleChange((scale) {
          // can use to optimize the performance
          // if scale is too small, can use simple node and edge builder to improve performance
          if (!mounted) return;
          setState(() {
            _scale = scale;
          });
        });

    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      forceController.needUpdate();
    });
  }

  @override
  void dispose() {
    forceController.dispose();
    super.dispose();
  }

  NodeContents? getNodeContentsFromUid(int uid) {
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.uid == uid) {
        return forceController.graph.nodes[i].data;
      }
    }
    return null;
  }

  void setControllerResult({int? uid, dynamic value}) {
    //print('(FF331)${uid}....${value}<<<<${value.runtimeType}');
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.uid == uid) {
        if (value is double) {
          forceController.graph.nodes[i].data.doubleResult = value;
        } else {
          if (value is int) {
            forceController.graph.nodes[i].data.doubleResult = value.toDouble();
          } else {
            if (value is DateTime) {
              forceController.graph.nodes[i].data.dateTimeResult = value;
            } else {
              if (value is String) {
                forceController.graph.nodes[i].data.stringResult = value;
              }
            }
          }
        }
        //1print(
        //1 '(FF332)${_controller.graph.nodes[i].data.uid}++++${_controller.graph.nodes[i].data.doubleResult}....${_controller.graph.nodes[i].data.dateTimeResult},,,,${_controller.graph.nodes[i].data.stringResult}',
        //1);
        break;
      }
    }
  }

  void popSystem() {
    print(
      '(UN1A)${forceController.stackIndex};;;;${forceController.graphStack.length}',
    );
    if ((forceController.graphStack.length < 1) ||
        (forceController.stackIndex < 1)) {
      return;
    }
    String topGraphJson =
        forceController.graphStack[forceController.stackIndex - 1];
    forceController.stackIndex--;
    print(
      '(UN1B)${forceController.stackIndex};;;;${forceController.graphStack.length}',
    );
    setState(() {
      forceController.graph = ForceDirectedGraph.fromJson(
        topGraphJson,
        deserializeData3:
            deserializeNodeContents, //as NodeDataDeserializer<NodeContents>,
      );
      int maxUid = 0;
      for (int i = 0; i < forceController.graph.nodes.length; i++) {
        if (forceController.graph.nodes[i].data.uid! > maxUid) {
          maxUid = forceController.graph.nodes[i].data.uid!;
        }
      }

      uidMaster = maxUid + 1;

      loadGroupsFromJson(topGraphJson);
      // if (_controller.graphStack.length > 0) {
      //   _controller.graphStack.removeLast();
      // }
      print(
        '(UN2pop)${forceController.stackIndex};;;;${forceController.graphStack.length}::::${uidMaster}....${forceController.graphStack.length}',
      );
    });
  }

  void setControllerInput({int? uid, dynamic value}) {
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.uid == uid) {
        forceController.graph.nodes[i].data.input = value;
        print('(FH5B)${i}....${uid},,,,${value}');
        break;
      }
    }
  }

  void setControllerIsStartNode({int? uid, bool? value}) {
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.uid == uid) {
        forceController.graph.nodes[i].data.isStartNode = value;
        break;
      }
    }
  }

  void setControllerIsEndNode({int? uid, bool? value}) {
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.uid == uid) {
        forceController.graph.nodes[i].data.isEndNode = value;
        break;
      }
    }
  }

  void setControllerIsDataEntry({int? uid, bool? value}) {
    print('(FG7)${uid}....${value}');
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.uid == uid) {
        forceController.graph.nodes[i].data.isDataEntry = value;
        print('(FG8)${uid}....${value}');
        break;
      }
    }
  }

  void setControllerIsHighlight({int? uid, bool? value}) {
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.uid == uid) {
        forceController.graph.nodes[i].data.isHighlight = value;
        break;
      }
    }
  }

  void setControllerDefaultLabel({int? uid, String? value}) {
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.uid == uid) {
        forceController.graph.nodes[i].data.defaultLabel = value;
        break;
      }
    }
  }

  vector.Vector2? getNodePosition(int? uid) {
    vector.Vector2? pos;
    for (var node in forceController.graph.nodes) {
      if (node.data.uid == uid) {
        pos = node.position;
        break;
      }
    }
    return pos;
  }

  setNodePosition(int? uid, vector.Vector2 pos) {
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.uid == uid) {
        print('(FI42)${uid}....${getNodePosition(uid)}||||${pos}');
        forceController.graph.nodes[i].position = pos;
        break;
      }
    }
  }

  void setGroupNodesAtEndOfNodes(){
    int compareIfGroupNode(Node a, Node b){
      print('(CC21)${a.data.uid}....${isKgNode(a)},,,,${b.data.uid}----${isKgNode(b)}');
      if (isKgNode(a) && isKgNode(b)) return 0;
      if (isKgNode(a)) return 1;
      if (isKgNode(b)) return -1;
      return 0;
    }
    print('(CC20)${forceController.graph.nodes.length}');
    forceController.graph.nodes.sort((a, b) => compareIfGroupNode(a, b));
  }

  setNodeKind(int? uid, NodeKind kind) {
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.uid == uid) {
        print(
          '(FI42B)${uid}....${forceController.graph.nodes[i].data.kind}||||${kind}',
        );
        forceController.graph.nodes[i].data.kind = kind;
        break;
      }
    }
  }

  void setControllerKind({int? uid, NodeKind? kind}) {
    for (var node in forceController.graph.nodes) {
      if (node.data.uid == uid) {
        node.data.kind = kind;
        break;
      }
    }
  }

  String? getResult(NodeContents nodeContents) {
     if (nodeContents.kind == ke) {
      return '4ERROR 4';
    }
    // DateTime? totalDateTime = stringToDateTime(nodeContents.input ?? '');
    double? totalDouble = double.tryParse(nodeContents.input ?? '');
    // String? totalString = nodeContents.input;
    dynamic total = totalDouble;
    // if (total == '') total = null;
    // total = totalDouble ?? total;
    // total = totalDateTime ?? total;
    bool edgeFound = false;
    Map<String, num> mapOfLabels = {};
    for (var edge in forceController.graph.edges) {
      if (edge.uidB == nodeContents.uid) {
        if ((edge.edgeExtra.label ?? '') != '') {
          Node? nodeA = getNodeFromUid(edge.uidA);
          Node? nodeB = getNodeFromUid(edge.uidB);
              mapOfLabels[edge.edgeExtra.label!] =
                  (getNodeFromUid(edge.uidA)!.data.doubleResult ?? 0) as num;
        }
         edgeFound = true;
      }
    }
    print('(FFE4)${edgeFound}....${nodeContents.input}');
    if ((edgeFound) ||
        !((nodeContents.input == null) || (nodeContents.input == ''))) {
      String? input = nodeContents.input;
      if ((input ?? '') == '') {
        total = 0.0;
      } else {
        try {
          Expression expression = Expression.parse(input!);
          final evaluator = const ExpressionEvaluator();
          total = evaluator.eval(expression, mapOfLabels);
          setNodeKind(nodeContents.uid, kd);
        } catch (e) {
          total = 0.0;
          print('(FFL2)${e}....${input},,,,${mapOfLabels}');
        }
      }
    }
    setControllerResult(
      uid: nodeContents.uid,
      value: total, //double.tryParse(nodeContents.input ?? '') ?? 0.0,
    );
    print('(FFP1)${nodeContents.uid}....${isKg(nodeContents.uid)},,,,${total}');
    if ((isKg(nodeContents.uid)) && ((total == null) || (total == ''))) {
      final String groupName =
          (getGroupFromNodeUid(nodeContents.uid)!.name) ?? '1NO Group';
      return 'G: ' + groupName;
    }
    switch (nodeContents.kind) {
      case (ke):
        return '1ERROR 1';
      case (kd):
        return total.toString();
      case (kt):
        if (total is DateTime) {
          return dateToString(total);
        } else {
          return '';
        }
      case (ks):
        if (total is double) {
          total = total.toString();
        }
        if (total is num) {
          total = total.toString();
        }
        if (total is bool) {
          total = '${total}';
        }
        if (total == null) {
          total = '';
        }
        return total;
      case (null):
        return '!!!';
    }
  }

  String dateToString(DateTime? dateTime) {
    if (dateTime == null) {
      return '';
    }
    return DateFormat('dd-MM-yyyy').format(dateTime);
  }

  DateTime? stringToDateTime(String s) {
    final customFormat = DateFormat('dd-MM-yyyy');
    DateTime? parsedDate;
    try {
      parsedDate = customFormat.parse(s);
    } on FormatException catch (e) {
      return null;
    }
    return parsedDate;
  }

  Color setBoxColor(NodeContents node) {
    //1//print('(FF202)${node.uid}....${node.isStartNode},,,,${node.isEndNode}');
    if (node.isStartNode ?? false) {
      return Colors.pinkAccent;
    }
    if (node.isEndNode ?? false) {
      return Colors.lightGreenAccent;
    }
    if (node.isHighlight ?? false) {
      return Colors.amber;
    }
    return Colors.white;
  }

  Future<DateTime?> selectDate() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    return pickedDate;
  }

  String getPassiveEdgeResult(NodeContents data) {
    String passiveEdgeResult = '';
    for (int i = 0; i < forceController.graph.edges.length; i++) {
      // print(
      //   '(FH7)${getNodeFromUid(forceController.graph.edges[i].uidA}....${getNodeFromUid(forceController.graph.edges[i].uidB}',
      // );
      if (forceController.graph.edges[i].uidB == data.uid) {
        // print(
        //   '(FH8)${forceController.graph.edges[i].a.data.uid}....${forceController.graph.edges[i].a!.data.kind}',
        // );
        switch (getNodeFromUid(
          forceController.graph.edges[i].uidA,
        )!.data.kind) {
          case ke:
            passiveEdgeResult = '5ERROR';
            break;
          // case kg:
          //   passiveEdgeResult = '6ERROR';
          //   break;
          case kd:
            passiveEdgeResult =
                (getNodeFromUid(
                          forceController.graph.edges[i].uidA,
                        )!.data.doubleResult ??
                        0)
                    .toString();
            break;
          case kt:
            passiveEdgeResult = dateToString(
              getNodeFromUid(
                forceController.graph.edges[i].uidA,
              )!.data.dateTimeResult,
            );
            break;
          case ks:
            passiveEdgeResult =
                getNodeFromUid(
                  forceController.graph.edges[i].uidA,
                )!.data.stringResult ??
                '';
            break;
          case null:
            passiveEdgeResult = '';
            break;
        }
        break;
      }
    }
    return passiveEdgeResult;
  }

  String getGroupsStringList(NodeContents data) {
    String groupStringList = '';
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      for (
        int j = 0;
        j < forceController.graph.groups[i].nodeUids!.length;
        j++
      ) {
        if (forceController.graph.groups[i].nodeUids![j] == data.uid) {
          groupStringList = '${forceController.graph.groups[i].name!}';
        }
      }
    }
    return groupStringList;
  }

  void showDataEntryDialog(NodeContents data) {
    String passiveEdgeResult = getPassiveEdgeResult(data);
    showDialog<double>(
      context: context,
      builder: (BuildContext context) {
        TextEditingController dataEntryController = TextEditingController(
          text: data.input,
        );
        return AlertDialog(
          title: Text(passiveEdgeResult),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(controller: dataEntryController, onChanged: (value) {}),
              Row(
                children: [
                  ElevatedButton(
                    child: const Text('Enter'),
                    onPressed: () {
                      forceController.pushSystem();
                      String value = dataEntryController!.text;
                      // double? doubleValue = double.tryParse(value);
                      print('(FH5)${value}++++${data.uid}');
                      double? doubleValue = double.tryParse(value);

                      setState(() {
                        // if (doubleValue == null) {
                        //   setControllerKind(uid: data.uid, kind: ks);
                        // } else {
                        //   setControllerKind(uid: data.uid, kind: kd);
                        //   double? doubleValue = double.tryParse(value);
                        //   setControllerInput(uid: data.uid, value: value);
                        //   setControllerResult(
                        //     uid: data.uid,
                        //     value: doubleValue ?? 'Y',
                        //   );
                        // }
                        if (isKg(data.uid)) {
                          setControllerInput(uid: data.uid, value: value);
                        }
                      });
                      forceController.pushSystem();
                      Navigator.of(context).pop();
                    },
                  ),
                  ElevatedButton(
                    child: const Text('Clear data entry'),
                    onPressed: () {
                      setState(() {
                        setControllerIsDataEntry(uid: data.uid, value: false);
                      });
                      setControllerIsDataEntry(uid: data.uid, value: false);
                      Navigator.of(context).pop();
                      showStandardDialog(data);
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void showStandardDialog(NodeContents data) {
    String passiveEdgeResult = getPassiveEdgeResult(data);
    String groupsStringList = getGroupsStringList(data);
    if (groupsStringList.length > 0) {
      groupsStringList = '${data.uid}Group: ${groupsStringList}';
    } else {
      groupsStringList = '${data.uid}';
    }
    print('(FH7)${passiveEdgeResult}');
    showDialog<double>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setStateMain) {
            TextEditingController nodeDataEntryEditingController =
                TextEditingController(text: data.input);
            TextEditingController defaultLabelEditingController =
                TextEditingController(text: data.defaultLabel);

            return AlertDialog(
              title: Text(passiveEdgeResult + '     ' + groupsStringList),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: nodeDataEntryEditingController,
                    onChanged: (value) {
                      //1//print('(FF12)');
                    },
                  ),

                  Row(
                    children: [
                      ElevatedButton(
                        child: const Text('Enter'),
                        onPressed: () {
                          // forceController.pushSystem();
                          String value = nodeDataEntryEditingController!.text;
                          setState(() {
                              setControllerInput(uid: data.uid, value: value);
                          });
                          print('(FH5A)${data.uid}....${value}');
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                      ElevatedButton(
                        child: const Text('Set data entry'),
                        onPressed: () async {
                          setState(() {
                            setControllerIsDataEntry(
                              uid: data.uid,
                              value: true,
                            );
                          });
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                      ElevatedButton(
                        child: const Text('Enter date'),
                        onPressed: () async {
                          setControllerKind(uid: data.uid, kind: kt);
                          DateTime? d = await selectDate();
                          setState(() {
                            if (d == null) {
                              setControllerInput(uid: data.uid, value: null);
                            } else {
                              setControllerInput(
                                uid: data.uid,
                                value: dateToString(d),
                              );
                            }
                          });
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      ElevatedButton(
                        child: const Text('Add node'),
                        onPressed: () {
                          //1//print('(FF13A)');

                          /*_controller.*/
                          setState(() {
                            addEdgeByData(
                              nodeA: data,
                              nodeB: NodeContents(
                                kind: kd,
                                uid: uidMaster,
                                input: data.defaultLabel,
                                isDataEntry: false,
                                defaultLabel: null,
                              ),
                            );
                            uidMaster++;
                          });
                          // _nodes.clear();
                          // _edges.clear();
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      ElevatedButton(
                        child: const Text('Nullify node'),
                        onPressed: () {
                          setState(() {
                            //1//print('(FF410)');
                            setControllerInput(uid: data.uid, value: '');
                          });
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                      ElevatedButton(
                        child: const Text('Delete node'),
                        onPressed: () {
                          setState(() {
                            //print('(FF411)${data.uid}');
                            for (
                              int i = 0;
                              i < forceController.graph.groups.length;
                              i++
                            ) {
                              if (forceController
                                      .graph
                                      .groups[i]
                                      .groupNodeUid ==
                                  data.uid) {
                                forceController.graph.groups.removeAt(i);
                                break;
                              } else {
                                for (
                                  int j = 0;
                                  j <
                                      forceController
                                          .graph
                                          .groups[i]
                                          .nodeUids!
                                          .length;
                                  j++
                                ) {
                                  if (forceController
                                          .graph
                                          .groups[i]
                                          .nodeUids![j] ==
                                      data.uid) {
                                    forceController.graph.groups[i].nodeUids!
                                        .removeAt(j);

                                    break;
                                  }
                                }
                              }
                            }
                            for (
                              int i = 0;
                              i < forceController.graph.edges.length;
                              i++
                            ) {
                              if ((getNodeFromUid(
                                        forceController.graph.edges[i].uidA,
                                      )!.data.uid ==
                                      data.uid) ||
                                  (getNodeFromUid(
                                        forceController.graph.edges[i].uidB,
                                      )!.data.uid ==
                                      data.uid)) {
                                // print(
                                //   '(FF412)${_controller.graph.edges[i].a.data.uid}....${_controller.graph.edges[i].b.data.uid}',
                                // );
                                /*_controller.*/
                                deleteEdgeByData(
                                  nodeA: getNodeFromUid(
                                    forceController.graph.edges[i].uidA,
                                  )!.data,
                                  nodeB: getNodeFromUid(
                                    forceController.graph.edges[i].uidB,
                                  )!.data,
                                );
                              }
                            }
                            // setControllerInput(uid: data.uid, value: null);
                            //print('(FF413)${data.uid}');
                            forceController.deleteNodeByData(data);
                          });
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      ElevatedButton(
                        child: const Text('Set start node'),
                        onPressed: () {
                          setState(() {
                            //1//print('(FF16)');
                            setControllerIsStartNode(
                              uid: data.uid!,
                              value: true,
                            );
                          });
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),

                      ElevatedButton(
                        child: const Text('Set end node'),
                        onPressed: () {
                          //1//print('(FF17)');
                          setState(() {
                            //1//print('(FF16)');
                            setControllerIsEndNode(uid: data.uid!, value: true);
                          });
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                      ElevatedButton(
                        child: const Text('Clear all node status'),
                        onPressed: () {
                          //1//print('(FF17)');
                          clearAllNodeStatus();
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      ElevatedButton(
                        child: const Text('Highlight node'),
                        onPressed: () {
                          setState(() {
                            setControllerIsHighlight(
                              uid: data.uid!,
                              value: true,
                            );
                          });
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                      (isKg(data.uid))
                          ? ElevatedButton(
                              child: const Text('Goto group'),
                              onPressed: () {
                                chosenGroup = getGroupFromNodeUid(data.uid)!;
                                //debugprint('(FFP1)${chosenGroup.name}');
                                Navigator.of(context).pop();
                                showGroupsDialog();
                              },
                            )
                          : Container(),
                    ],
                  ),
                  Row(
                    children: [
                      SizedBox(
                        width: 200,
                        child: TextField(
                          controller: defaultLabelEditingController,
                          onChanged: (value) {
                            //1//print('(FF12)');
                          },
                        ),
                      ),
                      ElevatedButton(
                        child: const Text('Enter default label'),
                        onPressed: () {
                          String value = defaultLabelEditingController.text;
                          setState(() {
                            setControllerDefaultLabel(
                              uid: data.uid!,
                              value: value,
                            );
                          });
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void onNodeTap(NodeContents data) {
    print('(FH6)${data.uid}....${data.isDataEntry}');
    if (data.isDataEntry ?? false) {
      showDataEntryDialog(data);
    } else {
      showStandardDialog(data);
    }
  }

  bool isUidEqual(NodeContents? n1, NodeContents? n2) {
    if ((n1 == null) || (n2 == null)) return false;
    if (n1.uid == n2.uid) return true;
    return false;
  }

  Widget drawNode(NodeContents data) {
    //1//print('(FF430)${data.uid}');

    if (data.isDataEntry ?? false) {
      return Text((data.doubleResult ?? '').toString());
    } else {
      String inputString = data.input ?? '';
      if (isKg(data.uid)) {
        final Group nullGroup = Group(name: '2NO GROUP');
        final String groupName =
            (((getGroupFromNodeUid(data.uid)) ?? nullGroup).name) ??
            '3NO Group';
        String? result = getResult(data);
        print('(GG30)${result}****');
        if (result == '') {
          return Text(
            'G: ' + groupName,
            style: TextStyle(fontStyle: FontStyle.italic),
          );
        } else {
          return Text(result.toString());
        }
      }

      print('(FG6)${data.uid}....${data.kind}');
      switch (data.kind) {
        case (ke):
          return Text('ERROR}....${inputString}>e${getResult(data)}');
        /* case (kg):
          final Group nullGroup = Group(name: '2NO GROUP');
          final String groupName =
              (((getGroupFromNodeUid(data.uid)) ?? nullGroup).name) ??
              '3NO Group';
          String? result = getResult(data);
          print('(GG30)${result}****');
          if (result == '') {
            return Text('G: ' + groupName, style: TextStyle(fontStyle: FontStyle.italic));
          } else {
            return Text(result.toString());
          }*/
        case (kd):
          //print('(FFQ1)${data.uid}....${getResult(data)}');
          return Text('${inputString}>${getResult(data)}');
        case (kt):
          return Text('${inputString}>${getResult(data)}');
        case (ks):
          return Text('${inputString}>${getResult(data)}');
        case (null):
          return Text('NULL');
      }
    }
  }

  bool isVisibleAnyGroupsNode({int? nodeUid}) {
    bool inGroup = false;
    bool isVisible = false;
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      for (
        int j = 0;
        j < forceController.graph.groups[i].nodeUids!.length;
        j++
      ) {
        if (forceController.graph.groups[i].nodeUids![j] == nodeUid) {
          inGroup = true;
          if (forceController.graph.groups[i].isVisible!) {
            isVisible = true;
            break;
          }
        }
      }
    }
    return (isVisible || !inGroup);
  }

  String? getGroupNameFromGroupNodeUid(int uid) {
    String? groupName;
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      if (forceController.graph.groups[i].groupNodeUid == uid) {
        groupName = forceController.graph.groups[i].name;
        break;
      }
    }
    return groupName;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          _buildMenu(context),
          Expanded(
            child: TickerMode(
              enabled: _running,
              child: ForceDirectedGraphWidget(
                controller: forceController,

                onDraggingStart: (NodeContents data) {
                  setState(() {
                    if (isKg(data.uid)) {
                      String? groupName = getGroupNameFromGroupNodeUid(
                        data.uid!,
                      );
                      setGroupIsCollapsed(
                        groupName: groupName,
                        isCollapsed: false,
                      );
                    }
                    _draggingData = data;
                  });
                },
                onDraggingEnd: (NodeContents data) {
                  setState(() {
                    _draggingData = null;
                  });
                },
                onDraggingUpdate: (NodeContents data) {
                  debugPrint('(FJ1)${data.uid}');
                },
                nodesBuilder: (context, NodeContents data) {
                  Color color;
                  if (!isVisibleAnyGroupsNode(nodeUid: data.uid)) {
                    return Container();
                  }
                  for (int i = 0; i < forceController.graph.edges.length; i++) {
                    if (forceController.graph.edges[i].uidB == data.uid) {
                      if (getNodeFromUid(
                            forceController.graph.edges[i].uidA,
                          )!.data.kind ==
                          kt) {
                        setControllerKind(uid: data.uid, kind: kt);
                        break;
                      }
                    }
                  }

                  switch (getNodeFromUid(data.uid)!.data.kind) {
                    case ke:
                      color = Colors.black;
                      break;
                    // case kg:
                    //   color = Colors.brown;
                    //   break;
                    case kd:
                      color = Colors.purple;
                      break;
                    case kt:
                      color = Colors.red;
                      break;
                    case ks:
                      color = Colors.green;
                      break;
                    case null:
                      color = Colors.black;
                      break;
                  }
                  if (isKg(data.uid)) {
                    color = Colors.brown;
                  }
                  //1print(
                  //1 '(FF800)${data.uid}....${data.isStartNode},,,,${data.isEndNode}++++${setBoxColor(data)}',
                  //1 );
                  double resultWidth = 0;
                  bool isInCollapsedGroup = false;
                  for (
                    int i = 0;
                    i < forceController.graph.groups.length;
                    i++
                  ) {
                    if (forceController.graph.groups[i].groupNodeUid != null) {
                      for (
                        int j = 0;
                        j <
                            (forceController.graph.groups[i].nodeUids ?? [])
                                .length;
                        j++
                      ) {
                        if ((forceController.graph.groups[i].nodeUids![j] ==
                                data.uid) &&
                            (forceController.graph.groups[i].isCollapsed ??
                                false)) {
                          isInCollapsedGroup = true;
                          break;
                        }
                      }
                    }
                  }
                  //print('(FFQ2)${data.uid}....${isInCollapsedGroup}');
                  if (isInCollapsedGroup) {
                    resultWidth = 20;
                  } else {
                    switch (data.kind) {
                      case (ke):
                        resultWidth = 50;
                        break;
                      // case (kg):
                      //   resultWidth = 80;
                      //   break;
                      case (kd):
                        resultWidth = 80;
                        break;
                      case (kt):
                        resultWidth = 150;
                        break;
                      case (ks):
                        resultWidth = 200;
                        break;
                        ;
                      case (null):
                        resultWidth = 50;
                        break;
                    }
                  }
                  double boxWidth =
                      ((data.input ?? '').length.toDouble() +
                      charWidth +
                      resultWidth);
                  print(
                    '(FG3)${data.uid}<<<<${(data.input ?? '').length.toDouble()}....${data.kind},,,,${boxWidth}',
                  );
                  return GestureDetector(
                    onTap: () {
                      //1//print('(FF10)');
                      onNodeTap(data);
                    },

                    child: Row(
                      children: [
                        Container(
                          width: boxWidth + (boxPadding * 2) + 30,
                          height: 24,
                          decoration: BoxDecoration(
                            color: setBoxColor(data),
                            borderRadius: BorderRadius.circular(
                              (data.isDataEntry ?? false) ? 10 : 1,
                            ),
                            border: Border.all(
                              color: color,
                              width: isKg(data.uid) ? 3 : 1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: _scale > 0.5
                              ? Row(
                                  children: [
                                    Container(
                                      width: boxWidth,
                                      height: 22,
                                      //     color: Colors.amber,
                                      child: drawNode(data),
                                    ),
                                  ],
                                )
                              : null,
                        ),
                      ],
                    ),
                  );
                },
                edgesBuilder: (context, a, b, distance) {
                  Color color = Colors.black87;
                  if ((!isVisibleAnyGroupsNode(nodeUid: a.uid!)) ||
                      (!isVisibleAnyGroupsNode(nodeUid: b.uid))) {
                    return Container();
                  }
                  if ((isUidEqual(edgeInputNodeContentsA, a)) &&
                      (isUidEqual(edgeInputNodeContentsB, b)))
                    color = Colors.red;
                  if ((isUidEqual(edgeCommonNodeContentsA, a)) &&
                      (isUidEqual(edgeCommonNodeContentsB, b)))
                    color = Colors.blue;
                  if ((isUidEqual(edgeOutputNodeContentsA, a)) &&
                      (isUidEqual(edgeOutputNodeContentsB, b)))
                    color = Colors.green;
                  // print(
                  //   '(FF762)${a.uid}....${b.uid},,,,${isEdgeActive(uidA: a.uid, uidB: b.uid)}',
                  // );
                  //dumpGraph();

                  Widget aE = arrowEdge(
                    distance: distance,
                    a: a,
                    b: b,
                    color: color,
                    label: getEdgeLabel(uidA: a.uid, uidB: b.uid),

                    // ),
                  );
                  return aE;
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  void deleteEdge({NodeContents? a, NodeContents? b}) {
  print('(UU303)${a!.uid}....${b!.uid}');
    for (int i = 0; i < forceController.graph.edges.length; i++) {
      if ((forceController.graph.edges[i].uidA == a!.uid) &&
          (forceController.graph.edges[i].uidB == b!.uid)) {
        forceController.deleteEdge(forceController.graph.edges[i]);
      }
    }
  }

  void deleteEdgeByUid({int? uidA, int? uidB}) {
    print('(UU306)');
    for (int i = 0; i < forceController.graph.edges.length; i++) {
      if ((forceController.graph.edges[i].uidA == uidA!) &&
          (forceController.graph.edges[i].uidB == uidB!)) {
        forceController.deleteEdge(forceController.graph.edges[i]);
      }
    }
  }

  void checkForGroupNodeAndSetLabel({int? uidA, int? uidB, String? newLabel}) {
    NodeContents a = getNodeFromUid(uidA)!.data;
    NodeContents b = getNodeFromUid(uidB)!.data;
    print('(UU70)${a.kind}...${b.kind}');
    if (isKg(b.uid)) {
      Group? groupOfThisNode = groupOfNode(b.uid);
      if ((groupOfThisNode != null) && !(groupOfThisNode.nodeUids!.contains(a.uid))) {
        bool found = false;
        for (int i = 0; i < groupOfThisNode.nodeUids!.length; i++) {
          int targetUid = groupOfThisNode.nodeUids![i];
          Node? node = getNodeFromUid(targetUid);
          print(
            '(UU20A)${i}...${newLabel};;${groupOfThisNode.nodeUids},,,,${targetUid}++++${node}',
          );
          print(
            '(UU20B)${node}----${node!.data}&&&&${node!.data.input}',
          );
          if ((node.data.input != null) && (newLabel != null))
            print('(UU21)${node.data.input!.contains(newLabel)}');
          if ((node != null) &&
              (node.data.input != null) &&
              (newLabel != null) &&
              (node.data.input!.contains(newLabel))) {
            print('(UU22)${a.uid}....${targetUid},,,,${newLabel}');
            moveEdge(
              oldUidA: a.uid,
              oldUidB: b.uid,
              newUidA: a.uid,
              newUidB: targetUid,
            );
            setEdgeLabel(uidA: a.uid, uidB: targetUid, label: newLabel);
            deleteEdgeByUid(uidA: a.uid, uidB: b.uid);
            found = true;
          }
        }
        if (!found) {
          toastification.show(
            context: context,
            title: Text('1No node in group uses label:${newLabel}'),
          );
        }
      } else {
        /* setEdgeLabel(
                                  uidA: a.uid,
                                  uidB: b.uid,
                                  label: newLabel,
                                );*/
      }
    }
    Group? groupOfThisNode = groupOfNode(a.uid);
    if ((groupOfThisNode != null) && (isKg(a.uid) && !(groupOfThisNode.nodeUids!.contains(a.uid)))) {
      if (groupOfThisNode != null) {
        bool found = false;
        for (int i = 0; i < groupOfThisNode.nodeUids!.length; i++) {
          int sourceUid = groupOfThisNode.nodeUids![i];
          Node? node = getNodeFromUid(sourceUid);
          print(
            '(UU50)${i}...${newLabel};;${groupOfThisNode.nodeUids},,,,${sourceUid}++++${node}----${node!.data}&&&&${node.data.input}',
          );
          if ((node.data.input != null) && (newLabel != null))
            print('(UU51)${node.data.input!.contains(newLabel)}');
          if ((isKgNode(node)) &&
              (node.data.defaultLabel != null) &&
              (newLabel != null) &&
              (node.data.defaultLabel!.contains(newLabel))) {
            print('(UU22)${a.uid}....${sourceUid},,,,${newLabel}');
            moveEdge(
              oldUidA: a.uid,
              oldUidB: b.uid,
              newUidA: sourceUid,
              newUidB: b.uid,
            );
            setEdgeLabel(uidA: sourceUid, uidB: b.uid, label: newLabel);
            deleteEdgeByUid(uidA: a.uid, uidB: b.uid);
            found = true;
          }
        }
        if (!found) {
          toastification.show(
            context: context,
            title: Text('No node in group uses label:${newLabel}'),
          );
        }
      } else {
        /* setEdgeLabel(
                                  uidA: a.uid,
                                  uidB: b.uid,
                                  label: newLabel,
                                );*/
      }
    } else {
      print('(UU40)${a.uid}....${b.uid},,,,${newLabel}');
      setEdgeLabel(uidA: a.uid, uidB: b.uid, label: newLabel);
    }
  }

  Widget arrowEdge({
    NodeContents? a,
    NodeContents? b,
    double distance = 0,
    color = Colors.black87,
    required String? label,
  }) {
    double angle = 0;
    bool reverse = false;
    if (getX(uid: a!.uid)! > getX(uid: b!.uid)!) {
      angle = pi;
      reverse = true;
    }
    //print('(FF2)${distance}....${reverse}');
    // final String label = (getEdgeFromNodeUids(uidA: a.uid, uidB: b.uid)!.edgeExtra!.label)?? '?';
    // List<Widget> labelList = [Text(label)];
    // if (_controller.graph.edges.contains(getEdgeFromNodeUids(uidA: a.uid, uidB: b.uid))){
    //
    // }

    Widget arrow = Transform.rotate(
      angle: angle,
      child: ClipPath(
        clipper: DrawArrow(a: a, b: b),
        child: GestureDetector(
          onTap: () {
            showDialog<double>(
              context: context,
              builder: (BuildContext context) {
                TextEditingController labelController = TextEditingController(
                  text: label ?? '',
                );
                return AlertDialog(
                  title: const Text('Edge operations'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      TextField(
                        controller: labelController,
                        onChanged: (value) {},
                      ),

                      ElevatedButton(
                        child: const Text('Set label'),
                        onPressed: () {
                          String newLabel = labelController.text;
                          checkForGroupNodeAndSetLabel(
                            uidA: a.uid,
                            uidB: b.uid,
                            newLabel: newLabel,
                          );
                          setState(() {});
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                      Row(
                        children: [
                          ElevatedButton(
                            child: const Text('Delete edge'),
                            onPressed: () {
                              deleteEdge(a: a, b: b);
                              setState(() {});
                              forceController.pushSystem();
                              Navigator.of(context).pop();
                            },
                          ),
                          ElevatedButton(
                            child: const Text('Reverse edge'),
                            onPressed: () {
                              /*_controller.*/
                              EdgeExtra edgeExtra = getEdgeExtraFromNodeUids(
                                uidA: a.uid,
                                uidB: b.uid,
                              )!;
                              deleteEdgeByData(nodeA: a, nodeB: b);
                              /*_controller.*/
                              addEdgeByData(
                                nodeA: b,
                                nodeB: a,
                                label: edgeExtra.label,
                              );
                              forceController.pushSystem();
                              Navigator.of(context).pop();
                            },
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          ElevatedButton(
                            child: const Text('Set as input'),
                            onPressed: () {
                              edgeInputNodeContentsA = a;
                              edgeInputNodeContentsB = b;
                              forceController.pushSystem();
                              Navigator.of(context).pop();
                            },
                          ),
                          ElevatedButton(
                            child: const Text('Set as common'),
                            onPressed: () {
                              edgeCommonNodeContentsA = a;
                              edgeCommonNodeContentsB = b;
                              forceController.pushSystem();
                              Navigator.of(context).pop();
                            },
                          ),
                          ElevatedButton(
                            child: const Text('Set as output'),
                            onPressed: () {
                              edgeOutputNodeContentsA = a;
                              edgeOutputNodeContentsB = b;
                              forceController.pushSystem();
                              Navigator.of(context).pop();
                            },
                          ),
                        ],
                      ),
                      ElevatedButton(
                        child: const Text('Cancel'),
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                );
              },
            );
          },
          child: Container(
            width: distance,
            height: boxHeight * 2,
            color: color,
          ),
        ),
      ),
    );
    return Container(
      child: Column(
        children: [
          Text(getEdgeLabel(uidA: a.uid, uidB: b.uid) ?? '.'),
          arrow,
        ],
      ),
    );
  }

  void addEdges() {
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      print('(UU60)${i}....${forceController.graph.nodes[i].data.uid}');
      if (forceController.graph.nodes[i].data.isStartNode ?? false) {
        print('(UU61)${i}....${forceController.graph.nodes[i].data.uid}');
        for (int j = 0; j < forceController.graph.nodes.length; j++) {
          print(
            '(UU62)${i}...${j},,,,${forceController.graph.nodes[i].data.uid}****${forceController.graph.nodes[i].data.isStartNode}',
          );
          if ((i != j) &&
              (forceController.graph.nodes[j].data.isEndNode ?? false)) {
            addEdgeByData(
              nodeA: forceController.graph.nodes[i].data,
              nodeB: forceController.graph.nodes[j].data,
            );
            print(
              '(UU63)${i}...${j},,,,${forceController.graph.nodes[i].data.uid}++++${forceController.graph.nodes[j].data.uid}****${forceController.graph.nodes[i].data.isStartNode}!!!!${forceController.graph.nodes[i].data.defaultLabel}',
            );
            checkForGroupNodeAndSetLabel(
              uidA: forceController.graph.nodes[i].data.uid,
              uidB: forceController.graph.nodes[j].data.uid,
              newLabel: forceController.graph.nodes[i].data.defaultLabel,
            );
          }
        }
      }
    }
    print('(UU64)${forceController.graph.nodes.length}');
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      print('(UU65)${i}');
      setControllerIsStartNode(
        uid: forceController.graph.nodes[i].data.uid,
        value: false,
      );
      setControllerIsEndNode(
        uid: forceController.graph.nodes[i].data.uid,
        value: false,
      );
    }
    print('(UU66)');
    setState(() {});
  }

  void alignHoriz() {
    double topY = double.maxFinite;
    double topX = 0.0;
    int? topUid;
    for (int i = 0; i < forceController.graph.nodes.length; i++) {
      if (forceController.graph.nodes[i].data.isHighlight ?? false) {
        if (forceController.graph.nodes[i].position.y < topY) {
          topY = forceController.graph.nodes[i].position.y;
          topX = forceController.graph.nodes[i].position.x;
          topUid = i;
        }
      }
    }
    if (topUid != null) {
      for (int i = 0; i < forceController.graph.nodes.length; i++) {
        if (forceController.graph.nodes[i].data.isHighlight ?? false) {
          print('(FG50)${i}....${forceController.graph.nodes[i].position.x}');
          forceController.graph.nodes[i].position.x = topX;
          print('(FG51)${i}....${forceController.graph.nodes[i].position.x}');
        }
      }
    }

    setState(() {});
  }

  Group? groupOfNode(int? uid) {
    if (uid == null) {
      return null;
    }
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      for (
        int j = 0;
        j < forceController.graph.groups[i].nodeUids!.length;
        j++
      ) {
        if (uid == forceController.graph.groups[i].nodeUids![j]) {
          return forceController.graph.groups[i];
        }
      }
    }
    return null;
  }

  void setGroupIsVisible({String? groupName, bool? value}) {
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      print(
        '(FH87A)${i},,,,${groupName}....${forceController.graph.groups[i].name}',
      );
      if (groupName == forceController.graph.groups[i].name) {
        forceController.graph.groups[i].isVisible = value;
        print('(FH87A)${i},,,,${forceController.graph.groups[i].isVisible}');
      }
    }
  }

  void setGroupNodeUid({String? groupName, int? nodeUid}) {
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      print(
        '(FH187A)${i},,,,${groupName}....${forceController.graph.groups[i].name}',
      );
      if (groupName == forceController.graph.groups[i].name) {
        forceController.graph.groups[i].groupNodeUid = nodeUid;
        print(
          '(FH187A)${i},,,,${forceController.graph.groups[i].groupNodeUid}',
        );
      }
    }
  }

  void setGroupLinkLabel({String? groupName, String? linkLabel}) {
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      if (groupName == forceController.graph.groups[i].name) {
        forceController.graph.groups[i].linkLabel = linkLabel;
        break;
      }
    }
  }

  void setGroupIsCollapsed({String? groupName, bool? isCollapsed}) {
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      print(
        '(FH187A)${i},,,,${groupName}....${forceController.graph.groups[i].name}',
      );
      if (groupName == forceController.graph.groups[i].name) {
        forceController.graph.groups[i].isCollapsed = isCollapsed;
        print('(FH187B)${i},,,,${forceController.graph.groups[i].isCollapsed}');
      }
    }
  }

  void addNodeToGroup({String? groupName, int? nodeUid}) {
    if ((groupName == null) || (nodeUid == null)) {
      return;
    }
    print('(FH8AA)');
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      print('(FH8AB)');
      if (groupName == forceController.graph.groups[i].name) {
        print(
          '(FH8B)${i}....${forceController.graph.groups[i].nodeUids!.length}',
        );
        if (forceController.graph.groups[i].nodeUids!.length == 0) {
          forceController.graph.groups[i].nodeUids!.add(nodeUid);
        } else {
          bool found = false;
          for (
            int j = 0;
            j < forceController.graph.groups[i].nodeUids!.length;
            j++
          ) {
            print('(FH8C)');
            if (forceController.graph.groups[i].nodeUids![j] == nodeUid) {
              print('(FH8D)');
              found = true;
            }
          }
          if (!found) {
            forceController.graph.groups[i].nodeUids!.add(nodeUid);
            print('(FH8E)${forceController.graph.groups[i].nodeUids}');
          }
        }
      }
    }
  }

  void removeNodeFromGroup({String? groupName, int? nodeUid}) {
    if ((groupName == null) || (nodeUid == null)) {
      return;
    }
    print('(FH6A)');
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      print('(FH6A)');
      if (groupName == forceController.graph.groups[i].name) {
        print(
          '(FH6B)${i}....${forceController.graph.groups[i].nodeUids!.length}',
        );
        if (forceController.graph.groups[i].nodeUids!.length == 0) {
          forceController.graph.groups[i].nodeUids!.add(nodeUid);
        } else {
          bool found = false;
          for (
            int j = 0;
            j < forceController.graph.groups[i].nodeUids!.length;
            j++
          ) {
            print('(FH6C)');
            if (forceController.graph.groups[i].nodeUids![j] == nodeUid) {
              print('(FH6D)');
              found = true;
            }
          }
          if (!found) {
            forceController.graph.groups[i].nodeUids!.remove(nodeUid);
            print('(FH6E)${forceController.graph.groups[i].nodeUids}');
          }
        }
      }
    }
  }

  int? getGroupIndexFromName(String groupName) {
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      if (forceController.graph.groups[i].name == groupName) {
        return i;
      }
    }
  }

  void clearAllNodeStatus() {
    setState(() {
      //1//print('(FF16)');
      for (int i = 0; i < forceController.graph.nodes.length; i++) {
        int uid = forceController.graph.nodes[i].data.uid!;
        setControllerIsStartNode(uid: uid, value: false);
        setControllerIsEndNode(uid: uid, value: false);
        setControllerIsHighlight(uid: uid, value: false);
      }
    });
  }

  void reconnectNodesThroughGroupNode(int groupNodeUid) {
    for (int i = 0; i < forceController.graph.edges.length; i++) {
      Edge edge = forceController.graph.edges[i];
      int uidA = edge.uidA;
      int uidB = edge.uidB;
      bool aInGroup = chosenGroup.nodeUids!.contains(uidA);
      bool bInGroup = chosenGroup.nodeUids!.contains(uidB);
      bool aOrBIsGroupNode =
          ((chosenGroup.groupNodeUid == uidA) ||
          (chosenGroup.groupNodeUid == uidB));
      debugPrint(
        '(FQ1)${i}.${edge.edgeExtra.label},${uidA};${uidB}:${aInGroup}@${bInGroup}',
      );
      if (aOrBIsGroupNode ||
          (aInGroup && bInGroup) ||
          (!aInGroup && !bInGroup)) {
        //DO NOTHING
      } else {
        int groupIndex = getGroupIndexFromName(chosenGroup.name!)!;
        if (aInGroup) {
          //_controller.graph.edges[i].b.data.uid = groupNodeUid;
          debugPrint('(FQ6)${groupIndex}|${groupNodeUid}');
          // _controller.graph.edges[i].a.data.uid = groupNodeUid;
          addEdgeByData(
            nodeA: getNodeFromUid(uidA)!.data,
            nodeB: getNodeFromUid(groupNodeUid)!.data,
            label: edge.edgeExtra.label,
          );
          debugPrint('(FQ5)${groupIndex}|${groupNodeUid}}');
          addEdgeByData(
            nodeA: getNodeFromUid(groupNodeUid)!.data,
            nodeB: getNodeFromUid(uidB)!.data,
            label: edge.edgeExtra.label,
          );
          deleteEdgeByUid(uidA: uidA, uidB: uidB);
          // _controller.graph.groups[groupIndex].outgoingLabels =
          //     ((_controller.graph.groups[groupIndex].outgoingLabels) ?? '') +
          //     ((edge.edgeExtra.label) ?? '') +
          //     ',';
          debugPrint('(FQ9)${groupIndex}');
        } else {
          debugPrint('(FQ3)${groupIndex}|${groupNodeUid}}');
          // _controller.graph.edges[i].a.data.uid = groupNodeUid;
          addEdgeByData(
            nodeA: getNodeFromUid(groupNodeUid)!.data,
            nodeB: getNodeFromUid(uidB)!.data,
            label: edge.edgeExtra.label,
          );
          debugPrint('(FQ5)${groupIndex}|${groupNodeUid}}');
          addEdgeByData(
            nodeA: getNodeFromUid(uidA)!.data,
            nodeB: getNodeFromUid(groupNodeUid)!.data,
            label: edge.edgeExtra.label,
          );
          deleteEdgeByUid(uidA: uidA, uidB: uidB);
          // _controller.graph.groups[groupIndex].incomingLabels =
          //     (_controller.graph.groups[groupIndex].incomingLabels) ??
          //     '' + ((edge.edgeExtra.label) ?? '') + ',';
          debugPrint('(FQ7)${groupIndex}|${groupNodeUid}}');
        }
      }
    }
  }

  void disconnectNodesThroughGroupNode(int groupNodeUid) {
    for (int i = 0; i < forceController.graph.edges.length; i++) {
      Edge edge = forceController.graph.edges[i];
      int uidA = edge.uidA;
      int uidB = edge.uidB!;
      bool aInGroup = chosenGroup.nodeUids!.contains(uidA);
      bool bInGroup = chosenGroup.nodeUids!.contains(uidB);
      bool aIsGroupNode = (chosenGroup.groupNodeUid == uidA);
      bool bIsGroupNode = (chosenGroup.groupNodeUid == uidB);
      debugPrint(
        '(FK1)${i}.${edge.edgeExtra.label},${uidA};${uidB}:${aInGroup}@${bInGroup}|${aIsGroupNode}~${bIsGroupNode}',
      );
      if (aIsGroupNode) {
        for (int j = 0; j < forceController.graph.edges.length; j++) {
          Edge edge2 = forceController.graph.edges[j];
          int uidB2 = edge2.uidB;
          bool b2GroupNode = (chosenGroup.groupNodeUid! == uidB2);
          String? label = edge.edgeExtra.label;
          bool isSameLabel = (label == edge2.edgeExtra.label);

          if (b2GroupNode && isSameLabel) {
            addEdgeByData(
              nodeA: getNodeFromUid(edge2.uidA)!.data,
              nodeB: getNodeFromUid(edge2.uidB)!.data,
              label: edge.edgeExtra.label,
            );
            deleteEdgeByData(
              nodeA: edge.getNodeFromUid(edge2.uidA)!.data,
              nodeB: edge.getNodeFromUid(edge2.uidB)!.data,
            );
            deleteEdgeByData(
              nodeA: edge2.getNodeFromUid(edge2.uidA)!.data,
              nodeB: edge2.getNodeFromUid(edge2.uidB)!.data,
            );
          }
          //    List<String> incomingLablesList = chosenGroup.incomingLabels!.split(',');
          int groupIndex = getGroupIndexFromGroupName(chosenGroup.name)!;
          // _controller.graph.groups[groupIndex].incomingLabels!.replaceAll(label! + ',', '');
          // _controller.graph.groups[groupIndex].outgoingLabels!.replaceAll(label! + ',', '');
          debugPrint('(FK7A)${groupIndex}|${groupNodeUid}}?${label}');
        }
      }

      if (bIsGroupNode) {
        for (int j = 0; j < forceController.graph.edges.length; j++) {
          Edge edge2 = forceController.graph.edges[j];
          int uidA2 = edge2.uidA;
          bool a2GroupNode = (chosenGroup.groupNodeUid! == uidA2);
          String? label = edge.edgeExtra.label;
          bool isSameLabel = (label == edge2.edgeExtra.label);

          if (a2GroupNode && isSameLabel) {
            addEdgeByData(
              nodeA: getNodeFromUid(edge.uidA)!.data,
              nodeB: getNodeFromUid(edge.uidB)!.data,
              label: edge.edgeExtra.label,
            );
            // deleteEdgeByData(nodeA: edge.a.data, nodeB: edge.b.data);
            // deleteEdgeByData(nodeA: edge2.a.data, nodeB: edge2.b.data);
            deleteEdgeByData(
              nodeA: edge.getNodeFromUid(edge2.uidA)!.data,
              nodeB: edge.getNodeFromUid(edge2.uidB)!.data,
            );
            deleteEdgeByData(
              nodeA: edge2.getNodeFromUid(edge2.uidA)!.data,
              nodeB: edge2.getNodeFromUid(edge2.uidB)!.data,
            );
          }
          //    List<String> incomingLablesList = chosenGroup.incomingLabels!.split(',');
          int groupIndex = getGroupIndexFromGroupName(chosenGroup.name)!;
          // _controller.graph.groups[groupIndex].incomingLabels!.replaceAll(label! + ',', '');
          // _controller.graph.groups[groupIndex].outgoingLabels!.replaceAll(label! + ',', '');
          debugPrint('(FK7B)${groupIndex}|${groupNodeUid}}?${label}');
        }
      }
    }
  }

  void collapseGroup({required chosenGroup}) {
    debugPrint('(FI23)${chosenGroup.nodeUids}....${chosenGroup.name}');
    if (chosenGroup == nullGroup) {
      toastification.show(context: context, title: Text('Select group'));
    } else {
      if (chosenGroup.groupNodeUid != null) {
        vector.Vector2 pos = getNodeFromUid(chosenGroup.groupNodeUid)!.position;
        for (int i = 0; i < chosenGroup.nodeUids!.length; i++) {
          setNodePosition(chosenGroup.nodeUids![i], pos);
          print('(FI31B)${i}....${chosenGroup.nodeUids![i]},,,,${pos}');
        }
        dumpGraph();
        setGroupNodesAtEndOfNodes();
        dumpGraph();

      } else {
        double topY = -double.maxFinite;
        double topX = 0.0;
        int? topUid;
        List<int> nodeUids = chosenGroup.nodeUids!;
        for (int i = 0; i < nodeUids.length; i++) {
          print('(FI24A)${topY}....${i},,,,${nodeUids}');
          double y = getNodeFromUid(nodeUids[i])!.position.y;
          print('(FI24B)${topY}....${i},,,,${nodeUids}');
          double x = getNodeFromUid(nodeUids[i])!.position.x;
          print('(FI24C)${topY}....${i},,,,${nodeUids}');

          if (y > topY) {
            topY = y;
            topX = x;
            topUid = nodeUids[i];
          }
        }
        debugPrint('(FI11)${topX}....${topY}...${topUid}');
        int groupNodeUid = createNode(kind: kd, isDataEntry: false);
        debugPrint('(FI12)${topX}....${topY}...${topUid}');
        setGroupNodeUid(groupName: chosenGroup.name, nodeUid: groupNodeUid);
        addNodeToGroup(groupName: chosenGroup.name, nodeUid: groupNodeUid);
        setGroupIsCollapsed(groupName: chosenGroup.name, isCollapsed: true);
        debugPrint('(FI13)${topX}....${topY}...${topUid}');
        debugPrint('(FI14)${topX}....${topY}...${topUid}????${nodeUids}');
        setState(() {
          for (int i = 0; i < nodeUids.length; i++) {
            setNodePosition(nodeUids[i], vector.Vector2(topX, topY));
            print('(FI31)${i}....${nodeUids[i]},,,,${topX}<<<<${topY}');
          }
          setNodePosition(groupNodeUid, vector.Vector2(topX, topY));
          // dumpGraph();
          setGroupNodesAtEndOfNodes();
          // dumpGraph();
        });
        print('(FH40)${chosenGroup.name}....${forceController.graph.groups}');
      }
      // reconnectNodesThroughGroupNode(
      //   chosenGroup.groupNodeUid!,
      // );
    }

     }

  void expandGroup() {
    // disconnectNodesThroughGroupNode(chosenGroup.groupNodeUid!);
    forceController.pushSystem();
    Navigator.of(context).pop();
  }

  void deleteGroup() {
    if (chosenGroup == nullGroup) {
      toastification.show(context: context, title: Text('Select group'));
    } else {
      if (chosenGroup.groupNodeUid != null) {
        vector.Vector2 pos = getNodeFromUid(chosenGroup.groupNodeUid)!.position;
        for (int i = 0; i < chosenGroup.nodeUids!.length; i++) {
          Node? node = getNodeFromUid(chosenGroup.nodeUids![i]);
          forceController.deleteNode(node!);
          print('(GG20)${i}....${chosenGroup.nodeUids![i]}');
        }
      }
      int? index = getGroupIndexFromGroupName(chosenGroup.name);
      forceController.graph.groups.removeAt(index!);
      print('(GG21)${chosenGroup.name}....${index}');
    }
  }

  Future<void> saveGroup() async {
    Group groupClass = cloneGroup(
      forceController.graph.groups[getGroupIndexFromGroupName(
        chosenGroup.name,
      )!],
    );
    String groupClassName = (chosenGroup.name)!.toUpperCase();
    groupClass.name = groupClassName;
    groupClass.isVisible = false;
    forceController.graph.groups.add(groupClass);
    //await saveSpeadsheet();
    /*  String json = forceController.groupToJson(groupName: chosenGroup.name!);
    print('(FH99)${chosenGroup.name}....${json}');
    models.DocumentList docList = await databases!.listDocuments(
      databaseId: kDatabaseID,
      collectionId: kGroups,
      queries: [Query.equal(kColumnFilename, groupClassName)],
    );
    if (docList.total < 1) {
      var result = await databases!.createDocument(
        databaseId: kDatabaseID,
        collectionId: kGroups,
        documentId: ID.unique(),
        data: {
          "filename": groupClassName,
          "json": json,
          "buildNumber": buildNumber,
        },
      );
    } else {
      var result = await databases!.updateDocument(
        databaseId: kDatabaseID,
        collectionId: kGroups,
        documentId: docList.documents.first.$id,
        data: {
          "filename": groupClassName,
          "json": json,
          "buildNumber": buildNumber,
        },
      );
    }*/
  }

  Node cloneNodeFromUid({int? uid, int? newUid}) {
    Node n = getNodeFromUid(uid)!;
    NodeContents d = NodeContents(
      uid: newUid,
      kind: n.data.kind,
      isDataEntry: n.data.isDataEntry,
      input: n.data.input,
      isStartNode: n.data.isStartNode,
      isEndNode: n.data.isEndNode,
      isHighlight: n.data.isHighlight,
      defaultLabel: n.data.defaultLabel,
    );
    vector.Vector2 v = vector.Vector2(n.position.x + 10, n.position.y + 10);
    Node nn = Node(d, v);
    return nn;
  }

  Group createGroupFromGroup(Group g) {
    List<int> uidList = [];
    List<int> newUidList = [];
    if (g.nodeUids != null) {
      uidList = List<int>.from(g.nodeUids!);
    }
    print(
      '(GG1)${g.name}....${g.groupInstanceNumber},,,,${g.groupNodeUid}++++${g.groupNodeUid}^^^^${uidList}',
    );
    int? nextInstanceNumber = getNextGroupInstanceNumber(groupName: g.name!);
    int groupIndex = getGroupIndexFromGroupName(g.name)!;
    forceController.graph.groups[groupIndex].groupInstanceNumber =
        nextInstanceNumber;
    print('(GG2)${nextInstanceNumber}....${groupIndex}');
    dumpGraph();
    int newGroupNodeUid = 0;
    for (int i = 0; i < uidList.length; i++) {
      Node? clonedNode = cloneNodeFromUid(uid: uidList[i], newUid: uidMaster);
      forceController.graph.nodes.add(clonedNode);
      if (isKg(uidList[i])) {
        newGroupNodeUid = clonedNode.data.uid!;
      }
      newUidList.add(uidMaster);
      uidMaster++;
    }
    Group gg = Group(
      name: g.name! + '_${nextInstanceNumber}',
      nodeUids: newUidList,
      isVisible: g.isVisible,
      groupNodeUid: newGroupNodeUid,
      // incomingLabels: g.incomingLabels,
      // outgoingLabels: g.outgoingLabels,
      groupInstanceNumber: nextInstanceNumber,
    );
    forceController.graph.groups.add(gg);
    print('(UU120)${g.name}');
    dumpGraph();
    return gg;
  }

  void showGroupsDialog() {
    // bool? chosenGroupIsVisible;
    const String kCreateGroupButtonCaption = 'Create group';
    const String kCreateGroupButtonCaptionGroupExists = 'Group exists';
    int? lengthOfChain;
    String createGroupButtonCaption = kCreateGroupButtonCaption;
    if (forceController.graph.groups.length < 1)
      print('(FH80)${forceController.graph.groups.length}');
    else
      print(
        '(FH81)${forceController.graph.groups.length}...${forceController.graph.groups[0].name},,,,${chosenGroup.name}',
      );
    showDialog<double>(
      context: context,
      builder: (BuildContext context) {
        TextEditingController linkLabelEditingController =
        TextEditingController(text: chosenGroup.linkLabel);
        TextEditingController chainLengthlEditingController =
        TextEditingController(text: '${lengthOfChain?? 0}');

        debugPrint('(FI7)${createGroupButtonCaption}');
        return StatefulBuilder(
          builder: (context, setStateMain) {
            return AlertDialog(
              title: Text('Group: ${(chosenGroup ?? nullGroup).name}'),
              content: Column(
                children: [
                  (forceController.graph.groups.length < 1)
                      ? Text('No groups')
                      : DropdownButton<Group>(
                          //  key: ValueKey(widget),
                          value: chosenGroup,
                          hint: const Text('Please select group'),
                          items: forceController.graph.groups
                              .map<DropdownMenuItem<Group>>((Group item) {
                                return DropdownMenuItem<Group>(
                                  value: item,
                                  child: Text(item.name!),
                                );
                              })
                              .toList(),
                          elevation: 2,
                          onChanged: (value) {
                            setState(() {
                              chosenGroup = value!;
                            });
                            setStateMain(() {});
                            print(
                              '(FH352)${value!.name}....${value.isVisible}',
                            );
                          },
                          isExpanded: true,
                          focusColor: Colors.transparent,
                        ),
                  ElevatedButton(
                    onPressed: () {
                      print('(FH9A)');
                      setState(() {
                        for (
                          int i = 0;
                          i < forceController.graph.nodes.length;
                          i++
                        ) {
                          print('(FH9B)${chosenGroup}');
                          print(
                            '(FH9C)${chosenGroup!.name},,,,${i}....${forceController.graph.nodes[i].data.isHighlight}',
                          );
                          if ((forceController
                                  .graph
                                  .nodes[i]
                                  .data
                                  .isHighlight) ??
                              false) {
                            if (chosenGroup == nullGroup) {
                              toastification.show(
                                context: context,
                                title: Text('Select group before adding nodes'),
                              );
                            } else {
                              print(
                                '(FH9D)${forceController.graph.nodes[i].data.uid}',
                              );
                              Group? groupOfThisNode = groupOfNode(
                                forceController.graph.nodes[i].data.uid,
                              );
                              if (groupOfThisNode == null) {
                                addNodeToGroup(
                                  groupName: chosenGroup!.name,
                                  nodeUid:
                                      forceController.graph.nodes[i].data.uid,
                                );
                              } else {
                                toastification.show(
                                  context: context,
                                  title: Text('Nodes can only be in one group'),
                                );
                              }
                            }
                          }
                        }
                        for (Group group in forceController.graph.groups) {
                          print('(FH10)${group.name}....${group.nodeUids}');
                        }
                      });
                      setStateMain(() {});
                      forceController.pushSystem();

                      Navigator.of(context).pop();
                    },
                    child: Text('Add highlighted nodes to group'),
                  ),

                  ElevatedButton(
                    onPressed: () {
                      print('(FH9A)');
                      setState(() {
                        for (
                          int i = 0;
                          i < forceController.graph.nodes.length;
                          i++
                        ) {
                          print('(FH9B)${chosenGroup}');
                          print(
                            '(FH9C)${chosenGroup!.name},,,,${i}....${forceController.graph.nodes[i].data.isHighlight}',
                          );
                          if ((forceController
                                  .graph
                                  .nodes[i]
                                  .data
                                  .isHighlight) ??
                              false) {
                            if (chosenGroup == nullGroup) {
                              toastification.show(
                                context: context,
                                title: Text(
                                  'Select group before removing nodes',
                                ),
                              );
                              print(
                                '(FH91)${forceController.graph.nodes[i].data.uid}',
                              );
                            } else {
                              removeNodeFromGroup(
                                groupName: chosenGroup!.name,
                                nodeUid:
                                    forceController.graph.nodes[i].data.uid,
                              );
                            }
                          }
                        }
                        for (Group group in forceController.graph.groups) {
                          print('(FH10)${group.name}....${group.nodeUids}');
                        }
                      });
                      forceController.pushSystem();
                      Navigator.of(context).pop();
                    },
                    child: Text('Remove highlighted nodes from group'),
                  ),

                  ElevatedButton(
                    onPressed: () {
                      clearAllNodeStatus();
                      print('(FH9A)');
                      setState(() {
                        for (
                          int i = 0;
                          i < forceController.graph.nodes.length;
                          i++
                        ) {
                          for (
                            int j = 0;
                            j < forceController.graph.groups.length;
                            j++
                          ) {
                            if (chosenGroup.name ==
                                forceController.graph.groups[j].name) {
                              for (
                                int k = 0;
                                k <
                                    forceController
                                        .graph
                                        .groups[j]
                                        .nodeUids!
                                        .length;
                                k++
                              ) {
                                print(
                                  '(FH30)${i}<${j}>${k}....${forceController.graph.groups[j].nodeUids},,,,${forceController.graph.nodes[i].data.uid}',
                                );

                                if (forceController
                                        .graph
                                        .groups[j]
                                        .nodeUids![k] ==
                                    forceController.graph.nodes[i].data.uid) {
                                  setState(() {
                                    forceController
                                            .graph
                                            .nodes[i]
                                            .data
                                            .isHighlight =
                                        true;
                                    print(
                                      '(FH31)${i}<${j}>${k}....${forceController.graph.groups[j].nodeUids},,,,${forceController.graph.nodes[i].data.uid}',
                                    );
                                  });
                                  setStateMain(() {});
                                }
                              }
                            }
                          }
                        }
                      });
                      forceController.pushSystem();
                      Navigator.of(context).pop();
                    },
                    child: Text('Highlight nodes of group'),
                  ),

                  ElevatedButton(
                    child: Text('Make group visible'),
                    onPressed: () {
                      if (chosenGroup == nullGroup) {
                        toastification.show(
                          context: context,
                          title: Text('Select group'),
                        );
                      } else {
                        setState(() {
                          setGroupIsVisible(
                            groupName: chosenGroup!.name,
                            value: true,
                          );
                        });
                      }
                      forceController.pushSystem();
                      Navigator.of(context).pop();
                    },
                  ),
                  ElevatedButton(
                    child: Text('Make group invisible'),
                    onPressed: () {
                      if (chosenGroup == nullGroup) {
                        toastification.show(
                          context: context,
                          title: Text('Select group'),
                        );
                      } else {
                        setState(() {
                          setGroupIsVisible(
                            groupName: chosenGroup.name,
                            value: false,
                          );
                        });
                        print(
                          '(FH40)${chosenGroup.name}....${forceController.graph.groups}',
                        );
                        forceController.pushSystem();
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                  Row(
                    children: [
                      ElevatedButton(
                        child: Text('Collapse group'),
                        onPressed: () {
                          debugPrint('(FI22)${chosenGroup}');
                          collapseGroup(chosenGroup: chosenGroup);
                          setState(() {});
                          // dumpGraph();
                          Navigator.of(context).pop();

                        },
                      ),
                      ElevatedButton(
                        child: Text('Expand group'),
                        onPressed: () {
                          debugPrint('(FI22A)${chosenGroup}');
                          expandGroup();
                          setState(() {});
                        },
                      ),
                      ElevatedButton(
                        child: Text('Delete group'),
                        onPressed: () {
                          debugPrint('(FI22B)${chosenGroup}');
                          deleteGroup();
                          setState(() {});
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),

                  ElevatedButton(
                    onPressed: () async {
                      print('(FH99)');
                      await saveGroup();

                      Navigator.of(context).pop();
                    },
                    child: Text('Save group'),
                  ),
                  // Text('Incoming labels: ${chosenGroup.incomingLabels ?? ""}'),
                  // Text('Outgoing labels: ${chosenGroup.outgoingLabels ?? ""}'),

                  Row(
                    children: [
                      SizedBox(
                        width: 200,
                        child: TextField(
                          controller: linkLabelEditingController,
                          onChanged: (value) {
                            //1//print('(FF12)');
                          },
                        ),
                      ),
                      ElevatedButton(
                        child: const Text('Enter link label'),
                        onPressed: () {
                          String value = linkLabelEditingController.text;
                          setState(() {
                            setGroupLinkLabel(groupName: chosenGroup.name,linkLabel: value);
                          });
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      SizedBox(
                        width: 200,
                        child: TextField( decoration: InputDecoration(
                          label: Text('Length of Chain'),
                          border: OutlineInputBorder(),
                          hintText: 'Length of chain',
                        ),
                          controller: chainLengthlEditingController,
                          onChanged: (value) {
                            //1//print('(FF12)');
                          },
                        ),
                      ),
                      ElevatedButton(
                        child: const Text('Make chain'),
                        onPressed: () {
                          String value = chainLengthlEditingController.text;
                          setState(() {

                            int? chainLength = int.tryParse(chainLengthlEditingController.text);
                            if ((chainLength?? 0) < 1){
                              toastification.show(context: context, title: Text('Chain length must be 1 or more'));
                            } else {
                              makeChain(group: chosenGroup, chainLength: chainLength!);
                            }
                          });
                          forceController.pushSystem();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),


                  ],
              ),
            );
          },
        );
      },
    );
  }

  void  makeChain({required Group group,
  int chainLength = 1}){
    int offset = kChainOffset;
    for (int i = 0; i < chainLength; i++){
      Group g = createGroupFromGroup(group);
      int groupNodeUid = getGroupNodeUidFromGroupName(g.name)!;
      print('(CC1)${i}....${g},,,,${g.name}====${groupNodeUid}');
      dumpGraph();
      int groupNodeIndex = getNodeIndexFromUid(groupNodeUid)!;
      forceController.graph.nodes[groupNodeIndex].position.y =
          forceController.graph.nodes[groupNodeIndex].position.y + offset;

      offset = offset + kChainOffset;
      collapseGroup(chosenGroup: g);
      setState(() {});
    }
}

  void showCreateGroupDialog() {
    // bool? chosenGroupIsVisible;
    const String kCreateGroupButtonCaption = 'Create group';
    const String kCreateGroupButtonCaptionGroupExists = 'Group exists';

    String createGroupButtonCaption = kCreateGroupButtonCaption;
    if (forceController.graph.groups.length < 1)
      print('(FH80)${forceController.graph.groups.length}');
    else
      print(
        '(FH81)${forceController.graph.groups.length}...${forceController.graph.groups[0].name},,,,${chosenGroup.name}',
      );
    showDialog<double>(
      context: context,
      builder: (BuildContext context) {
        debugPrint('(FI7)${createGroupButtonCaption}');
        return StatefulBuilder(
          builder: (context, setStateMain) {
            return AlertDialog(
              title: Text('Create group'),
              content: Column(
                children: [
                  ///////
                  TextField(
                    controller: groupNameTextEditingController,
                    onChanged: (value) async {
                      bool found = false;
                      for (
                        int i = 0;
                        i < forceController.graph.groups.length;
                        i++
                      ) {
                        debugPrint(
                          '(FI4)${groupNameTextEditingController.text}....${forceController.graph.groups[i].name}',
                        );
                        if (groupNameTextEditingController.text ==
                            forceController.graph.groups[i].name) {
                          found = true;
                          break;
                        }
                      }

                      debugPrint(
                        '(FI3)${found}////${createGroupButtonCaption}',
                      );
                      setState(() {
                        if (found) {
                          createGroupButtonCaption =
                              kCreateGroupButtonCaptionGroupExists;
                        } else {
                          createGroupButtonCaption = kCreateGroupButtonCaption;
                        }
                      });
                    },
                  ),
                  ElevatedButton(
                    onPressed: () {
                      debugPrint('(FI6)${createGroupButtonCaption}');
                      bool found = false;
                      for (
                        int i = 0;
                        i < forceController.graph.groups.length;
                        i++
                      ) {
                        debugPrint(
                          '(GF1)${groupNameTextEditingController.text}....${forceController.graph.groups[i].name}',
                        );
                        if (groupNameTextEditingController.text ==
                            forceController.graph.groups[i].name) {
                          found = true;
                          break;
                        }
                      }
                      print('(GF2)${found}');
                      if (found) {
                        setState(() {
                          createGroupButtonCaption =
                              kCreateGroupButtonCaptionGroupExists;
                        });
                      } else {
                        setState(() {
                          forceController.graph.groups.add(
                            Group(
                              name: groupNameTextEditingController.text,
                              nodeUids: [],
                              isVisible: true,
                            ),
                          );
                          setGroupIsCollapsed(
                            groupName: groupNameTextEditingController.text,
                            isCollapsed: false,
                          );
                          chosenGroup = forceController.graph.groups.last;
                          int groupNodeUid = createNode(
                            kind: kd,
                            isDataEntry: false,
                          );
                          setGroupNodeUid(
                            groupName: chosenGroup.name,
                            nodeUid: groupNodeUid,
                          );
                          addNodeToGroup(
                            groupName: chosenGroup.name,
                            nodeUid: groupNodeUid,
                          );
                          debugPrint(
                            '(FI1)${groupNodeUid}....${chosenGroup.name},,,,${getGroupFromGroupName(chosenGroup.name)!.nodeUids}',
                          );
                        });
                        Navigator.of(context).pop();
                      }
                    },
                    child: Text(createGroupButtonCaption),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void showLoadGroupDialog() async {
    Group? chosenGroup;
    int noOfGroups = forceController.graph.groups.length;
    if (noOfGroups > 0) {
      chosenGroup = forceController.graph.groups.first;
      showDialog<double>(
        context: context,
        builder: (BuildContext context) {
          return StatefulBuilder(
            builder: (context, setStateMain) {
              return AlertDialog(
                title: Text('Clone group'),
                content: Column(
                  children: [
                    DropdownButton<Group>(
                      //  key: ValueKey(widget),
                      value: forceController.graph.groups[0],
                      hint: const Text('Please select group'),
                      items: forceController.graph.groups
                          .map<DropdownMenuItem<Group>>((Group item) {
                            return DropdownMenuItem<Group>(
                              value: item,
                              child: Text((item.name) ?? '?'),
                            );
                          })
                          .toList(),
                      elevation: 2,
                      onChanged: (value) {
                        setState(() {
                          chosenGroup = value;
                        });
                        setStateMain(() {});
                        if (chosenGroup == null) {
                          debugPrint('(FH352A)');
                        } else {
                          debugPrint(
                            '(FH352B)${chosenGroup!.name}....${uidMaster}',
                          );
                        }
                      },
                      isExpanded: true,
                      focusColor: Colors.transparent,
                    ),
                    ElevatedButton(
                      child: const Text('Clone'),
                      onPressed: () async {
                        print('(UU90)${chosenGroup!.name}');
                        Group clonedGroup = createGroupFromGroup(chosenGroup!);
                        setState(() {});
                        forceController.pushSystem();
                        Navigator.pop(context);
                        // _uidMaster = _controller.graph.addGroupToGraph(
                        //   json,
                        //   deserializeData3: deserializeNodeContents,
                        //   uidMaster: _uidMaster,
                        // );
                        //   for (bool node in decodedRawJson['nodes']){
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    } else {
      toastification.show(context: context, title: Text('No groups available'));
    }
  }

  void makeAllGroupsVisible() {
    for (int i = 0; i < forceController.graph.groups.length; i++) {
      forceController.graph.groups[i].isVisible = true;
    }
  }

  int createNode({
    NodeKind? kind,
    bool? isDataEntry = false,
    String? initalInput,
  }) {
    int current_uid = uidMaster;
    NodeContents n = NodeContents(
      uid: current_uid,
      kind: kind,
      isDataEntry: false,
      input: initalInput,
      defaultLabel: null,
    );
    forceController.addNode(n);
    print('(FJ51)${n.uid}....${n.kind}');
    dumpGraph();
    uidMaster++;
    return current_uid;
  }

  Future<void> saveSpeadsheet() async {
    _json = forceController.toJson();
    //print('(FF710)${_json}');
    var result = await databases!.createDocument(
      databaseId: kDatabaseID,
      collectionId: kSpreadsheets,
      documentId: ID.unique(),
      data: {
        "filename": filenameTextEditingController.text,
        "json": _json,
        "buildNumber": buildNumber,
      },
      // permissions: [Permission.read(Role.any())], // optional
      // transactionId: '<TRANSACTION_ID>', // optional
    );
  }

  Widget _buildMenu(BuildContext context) {
    return Wrap(
      children: [
        ElevatedButton(
          onPressed: () {
            createNode(kind: kd, isDataEntry: false);
          },
          child: const Text('add node'),
        ),
        ElevatedButton(
          onPressed: () {
            /*for (var node in _controller.graph.nodes) {
              if (_running) {
                node.static();
              } else {
                node.unStatic();
              }
            }*/

            setState(() {
              _running = !_running;
            });
          },
          child: _running ? Text('stop') : Text('start'),
        ),

        ElevatedButton(
          onPressed: () {
            forceController.center();
          },
          child: const Text('center'),
        ),
        ElevatedButton(
          onPressed: () {
            print('2');
            dumpGraph();
          },
          child: Text('dump'),
        ),
        ElevatedButton(
          onPressed: () async {
            bool overwriteFlag = false;
            /*   setState(() {*/
            /*              if (_json != null) {
                _controller.graph = ForceDirectedGraph.fromJson(
                  _json!,
                  */ /*deserializeData: NodeContents.fromJson*/ /*
                );*/
            showDialog<double>(
              context: context,
              builder: (BuildContext context) {
                return StatefulBuilder(
                  builder: (context, setStateMain) {
                    return AlertDialog(
                      title: const Text('Save spreadsheet'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          (overwriteFlag) ? Text('File exists') : Text('X '),
                          TextField(
                            controller: filenameTextEditingController,
                            onChanged: (value) async {
                              //1//print('(FF121)${value}');
                              models.DocumentList result = await databases!
                                  .listDocuments(
                                    databaseId: kDatabaseID,
                                    collectionId: kSpreadsheets,
                                    queries: [
                                      Query.equal(kColumnFilename, value),
                                    ],
                                    // ttl: 0, // optional
                                  );
                              //1print(
                              //1  '(FF122)${result.total}....${overwriteFlag}',
                              //1);
                              setState(() {
                                if (result.total > 0) {
                                  overwriteFlag = true;
                                } else {
                                  overwriteFlag = false;
                                }
                              });
                            },
                          ),
                          ElevatedButton(
                            child: const Text('save'),
                            onPressed: () async {
                              await saveSpeadsheet();
                              Navigator.pop(context);
                            },
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
          child: Text('save'),
        ),

        ElevatedButton(
          onPressed: () async {
            models.DocumentList? docs;
            docs = await databases!.listDocuments(
              databaseId: kDatabaseID,
              collectionId: kSpreadsheets,
              queries: [Query.limit(100)],
            );
            models.Document? chosenDocument;
            if (docs.total > 0) {
              chosenDocument = docs.documents[0];
            }
            showDialog<double>(
              context: context,
              builder: (BuildContext context) {
                return StatefulBuilder(
                  builder: (context, setStateMain) {
                    return AlertDialog(
                      title: const Text('Load spreadsheet'),

                      content: (chosenDocument == null)
                          ? Text('No files')
                          : Column(
                              children: [
                                DropdownButton<models.Document>(
                                  //  key: ValueKey(widget),
                                  value: chosenDocument,
                                  hint: const Text('Please select filename'),
                                  items: docs!.documents
                                      .map<DropdownMenuItem<models.Document>>((
                                        models.Document item,
                                      ) {
                                        return DropdownMenuItem<
                                          models.Document
                                        >(
                                          value: item,
                                          child: Text(item.data['filename']),
                                        );
                                      })
                                      .toList(),
                                  elevation: 2,
                                  onChanged: (value) {
                                    setState(() {
                                      chosenDocument = value!;
                                    });
                                    //print('(FF352)${value!.data['filename']}');
                                  },
                                  isExpanded: true,
                                  focusColor: Colors.transparent,
                                ),

                                ElevatedButton(
                                  onPressed: () {
                                    String chosenFilename =
                                        chosenDocument!.data['filename'];
                                    forceController.graph.nodes.clear();
                                    forceController.graph.edges.clear();
                                    uidMaster = 0;

                                    forceController
                                        .graph = ForceDirectedGraph.fromJson(
                                      chosenDocument!.data['json'],
                                      deserializeData3:
                                          deserializeNodeContents, //as NodeDataDeserializer<NodeContents>,
                                    );
                                    print(
                                      '(UU2)${forceController.graph.nodes.length}',
                                    );
                                    int maxUid = 0;
                                    for (
                                      int i = 0;
                                      i < forceController.graph.nodes.length;
                                      i++
                                    ) {
                                      if (forceController
                                              .graph
                                              .nodes[i]
                                              .data
                                              .uid! >
                                          maxUid) {
                                        maxUid = forceController
                                            .graph
                                            .nodes[i]
                                            .data
                                            .uid!;
                                      }
                                    }
                                    uidMaster = maxUid + 1;

                                    loadGroupsFromJson(
                                      chosenDocument!.data['json'],
                                    );
                                    setState(() {});
                                    Navigator.of(context).pop();
                                    // });
                                  },
                                  child: Text('Confirm'),
                                ),
                              ],
                            ),
                    );
                  },
                );
              },
            );
          },

          child: Text('load'),
        ),

        ElevatedButton(
          onPressed: () async {
            models.DocumentList? docs;
            docs = await databases!.listDocuments(
              databaseId: kDatabaseID,
              collectionId: kSpreadsheets,
              queries: [Query.limit(100)],
            );
            models.Document? chosenDocument;
            if (docs.total > 0) {
              chosenDocument = docs.documents[0];
            }
            showDialog<double>(
              context: context,
              builder: (BuildContext context) {
                return StatefulBuilder(
                  builder: (context, setStateMain) {
                    return AlertDialog(
                      title: const Text('Delete spreadsheet'),
                      content: (chosenDocument == null)
                          ? Text('No files')
                          : Column(
                              children: [
                                DropdownButton<models.Document>(
                                  //  key: ValueKey(widget),
                                  value: chosenDocument,
                                  hint: const Text('Please select filename'),
                                  items: docs!.documents
                                      .map<DropdownMenuItem<models.Document>>((
                                        models.Document item,
                                      ) {
                                        return DropdownMenuItem<
                                          models.Document
                                        >(
                                          value: item,
                                          child: Text(item.data['filename']),
                                        );
                                      })
                                      .toList(),
                                  elevation: 2,
                                  onChanged: (value) {
                                    setState(() {
                                      chosenDocument = value!;
                                    });
                                    //print('(FF352)${value!.data['filename']}');
                                  },
                                  isExpanded: true,
                                  focusColor: Colors.transparent,
                                ),

                                ElevatedButton(
                                  onPressed: () async {
                                    String chosenFilename =
                                        chosenDocument!.data['filename'];
                                    forceController.graph.nodes.clear();
                                    forceController.graph.edges.clear();
                                    print(
                                      '(FF360)${chosenDocument!.data['json']}',
                                    );

                                    await databases!.deleteDocument(
                                      databaseId: kDatabaseID,
                                      collectionId: kSpreadsheets,
                                      documentId: chosenDocument!.data['\$id'],
                                    );
                                    // setState((){});
                                    Navigator.of(context).pop();
                                  },
                                  child: Text('Confirm'),
                                ),
                              ],
                            ),
                    );
                  },
                );
              },
            );
          },

          child: Text('delete'),
        ),

        ElevatedButton(
          onPressed: () {
            forceController.scale = 1;
            //1//print('(FF741)${_controller.graph.nodes.length}');
            for (int i = 0; i < forceController.graph.nodes.length; i++) {
              NodeContents n = forceController.graph.nodes[i].data;
              //1//print('(FF742)${i}....${n}');
              forceController.deleteNodeByData(n);
              //1//print('(FF749)${i}');
            }
          },
          child: const Text('reset'),
        ),
        ElevatedButton(
          child: const Text('add edges'),
          onPressed: () {
            addEdges();
          },
        ),

        ElevatedButton(
          child: const Text('align horiz.'),
          onPressed: () {
            alignHoriz();
          },
        ),
        ElevatedButton(
          onPressed: () {
            for (int i = 0; i < forceController.graph.nodes.length; i++) {
              setControllerIsStartNode(
                uid: forceController.graph.nodes[i].data.uid!,
                value: false,
              );
              setControllerIsEndNode(
                uid: forceController.graph.nodes[i].data.uid!,
                value: false,
              );
              setControllerIsHighlight(
                uid: forceController.graph.nodes[i].data.uid!,
                value: false,
              );
            }
            setState(() {});
          },
          child: const Text('clear node status'),
        ),
        ElevatedButton(
          onPressed: () {
            // showGroupsDialog();
            showCreateGroupDialog();
          },
          child: const Text('create group'),
        ),
        ElevatedButton(
          onPressed: () {
            showLoadGroupDialog();
          },
          child: const Text('clone group'),
        ),
        ElevatedButton(
          onPressed: () {
            setState(() {
              for (int i = 0; i < forceController.graph.nodes.length; i++) {
                forceController.graph.nodes[i].data.isHighlight = true;
              }
            });
          },
          child: const Text('highlight all nodes'),
        ),
        ElevatedButton(
          onPressed: () {
            setState(() {
              popSystem();
            });
          },
          child: const Text('undo'),
        ),
        ElevatedButton(
          onPressed: () {
            setState(() {
              makeAllGroupsVisible();
              setState(() {});
            });
          },
          child: const Text('all groups visible'),
        ),
        Text('...${forceController.stackIndex}'),
        Slider(
          value: _scale,
          min: forceController.minScale,
          max: forceController.maxScale,
          onChanged: (value) {
            forceController.scale = value;
          },
        ),
      ],
    );
  }

  void _clearData() {
    // _nodes.clear();
    // _edges.clear();
    _locatedTo = 0;
  }
}

double? getX({int? uid}) {
  double? x;
  for (var node in forceController.graph.nodes) {
    if (node.data.uid == uid) {
      x = node.position.x;
      break;
    }
  }
  //1//print('(FF9)${uid}....${x}');
  return x;
}

class DrawArrow extends CustomClipper<Path> {
  NodeContents? a;
  NodeContents? b;
  DrawArrow({this.a, this.b});
  @override
  Path getClip(Size size) {
    double aX = forceController.graph.nodes.first.position.x;
    //1print(
    //1    '(FF8)${a!.uid}|${getX(uid: a!.uid)}...${b!.uid}|${getX(uid: b!.uid)}',
    //1  );
    var path = Path();

    path.lineTo(0, 0 + boxHeight);
    path.lineTo(0, lineWidth + boxHeight);
    path.lineTo(size.width / 2, lineWidth + boxHeight);
    path.lineTo(size.width / 2, lineWidth + arrowHeight + boxHeight);
    path.lineTo(size.width / 2 + arrowWidth, lineWidth + boxHeight);
    path.lineTo(size.width + arrowWidth, lineWidth + boxHeight);
    path.lineTo(size.width, 0 + boxHeight);
    path.lineTo(size.width / 2 + arrowWidth, 0 + boxHeight);
    path.lineTo(size.width / 2, -arrowHeight + boxHeight);
    path.lineTo(size.width / 2, 0 + boxHeight);
    path.lineTo(0, 0 + boxHeight);
    path.close();
    //1//print('(FF1)${size}');
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) {
    // //1//print('(FF3)');
    return true; /*throw UnimplementedError();*/
  }
}

//TODO Add node is adding to last created group
//TODO Add button to remove node from group