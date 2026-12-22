import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';

class OrgTreeNode {
  const OrgTreeNode({
    required this.id,
    required this.employeeId,
    required this.name,
    required this.department,
    required this.designation,
    required this.role,
    required this.email,
    required this.status,
    this.managerId,
    this.managerName,
    this.location,
    this.team,
    this.directReportCount = 0,
    this.totalTeamCount = 0,
    this.children = const <OrgTreeNode>[],
  });

  final String id;
  final String employeeId;
  final String name;
  final String department;
  final String designation;
  final String role;
  final String email;
  final String status;
  final String? managerId;
  final String? managerName;
  final String? location;
  final String? team;
  final int directReportCount;
  final int totalTeamCount;
  final List<OrgTreeNode> children;

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'E';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  String get keyId => id.isNotEmpty ? id : employeeId;

  OrgTreeNode copyWith({
    int? directReportCount,
    int? totalTeamCount,
    List<OrgTreeNode>? children,
  }) {
    return OrgTreeNode(
      id: id,
      employeeId: employeeId,
      name: name,
      department: department,
      designation: designation,
      role: role,
      email: email,
      status: status,
      managerId: managerId,
      managerName: managerName,
      location: location,
      team: team,
      directReportCount: directReportCount ?? this.directReportCount,
      totalTeamCount: totalTeamCount ?? this.totalTeamCount,
      children: children ?? this.children,
    );
  }

  factory OrgTreeNode.fromJson(Map<String, dynamic> json) {
    final rawChildren =
        json['children'] as List<dynamic>? ?? const <dynamic>[];
    final parsedChildren = rawChildren
        .whereType<Map<String, dynamic>>()
        .map(OrgTreeNode.fromJson)
        .toList(growable: false);

    return OrgTreeNode(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      employeeId: (json['employeeId'] ?? '').toString(),
      name: (json['displayName'] ?? json['name'] ?? 'Employee').toString(),
      department: (json['department'] ?? 'General').toString(),
      designation: (json['designation'] ?? 'Staff').toString(),
      role: (json['role'] ?? 'employee').toString(),
      email: (json['email'] ?? '').toString(),
      status: (json['status'] ?? 'active').toString(),
      managerId: json['managerId']?.toString(),
      managerName: json['managerName']?.toString(),
      location: json['location']?.toString(),
      team: (json['team'] ?? json['squad'])?.toString(),
      directReportCount: (json['directReportCount'] as num?)?.toInt() ??
          parsedChildren.length,
      totalTeamCount: (json['totalTeamCount'] as num?)?.toInt() ??
          parsedChildren.fold<int>(
            parsedChildren.length,
            (int sum, OrgTreeNode c) => sum + c.totalTeamCount,
          ),
      children: parsedChildren,
    );
  }
}

class OrgDepartmentStat {
  const OrgDepartmentStat({
    required this.name,
    required this.employeeCount,
    required this.activeCount,
    this.headName,
    this.headDesignation,
  });

  final String name;
  final int employeeCount;
  final int activeCount;
  final String? headName;
  final String? headDesignation;

  factory OrgDepartmentStat.fromJson(Map<String, dynamic> json) {
    final head = json['head'];
    return OrgDepartmentStat(
      name: (json['name'] ?? 'General').toString(),
      employeeCount: (json['employeeCount'] as num?)?.toInt() ?? 0,
      activeCount: (json['activeCount'] as num?)?.toInt() ?? 0,
      headName: head is Map<String, dynamic> ? head['name']?.toString() : null,
      headDesignation: head is Map<String, dynamic>
          ? head['designation']?.toString()
          : null,
    );
  }
}

class OrgHierarchySnapshot {
  const OrgHierarchySnapshot({
    required this.roots,
    required this.allNodes,
    required this.departmentStats,
    required this.totalEmployees,
    required this.activeEmployees,
    required this.totalDepartments,
    required this.scoped,
    required this.chain,
  });

  final List<OrgTreeNode> roots;
  final List<OrgTreeNode> allNodes;
  final List<OrgDepartmentStat> departmentStats;
  final int totalEmployees;
  final int activeEmployees;
  final int totalDepartments;
  final bool scoped;
  final List<OrgTreeNode> chain;

  int get activePercent =>
      totalEmployees > 0 ? ((activeEmployees / totalEmployees) * 100).round() : 100;
}

class HierarchyRepository {
  HierarchyRepository(this._dio);

  final Dio _dio;

  Future<OrgHierarchySnapshot> fetchHierarchy() async {
    try {
      final results = await Future.wait<Response<dynamic>>(<Future<Response<dynamic>>>[
        _dio.get<dynamic>(ApiConstants.hierarchy),
        _dio.get<dynamic>(ApiConstants.hierarchyDirectory),
      ]);

      final hierarchyMap = ApiResponseParser.extractDataMap(results[0].data);
      final directoryList = ApiResponseParser.extractDataList(results[1].data)
          .map(OrgTreeNode.fromJson)
          .toList(growable: false);

      final rawRoots =
          hierarchyMap['roots'] as List<dynamic>? ?? const <dynamic>[];
      var roots = rawRoots
          .whereType<Map<String, dynamic>>()
          .map(OrgTreeNode.fromJson)
          .toList(growable: false);

      final rawChain =
          hierarchyMap['chain'] as List<dynamic>? ?? const <dynamic>[];
      final chain = rawChain
          .whereType<Map<String, dynamic>>()
          .map(OrgTreeNode.fromJson)
          .toList(growable: false);

      final scoped = hierarchyMap['scoped'] == true;

      if (roots.isEmpty && directoryList.isNotEmpty) {
        roots = _buildFallbackTree(directoryList);
      }

      final flattened = <OrgTreeNode>[];
      final seen = <String>{};
      void walk(OrgTreeNode node) {
        final key = node.keyId;
        if (seen.add(key)) {
          flattened.add(node);
        }
        for (final child in node.children) {
          walk(child);
        }
      }

      for (final r in roots) {
        walk(r);
      }

      final flatNodes = flattened.isNotEmpty ? flattened : directoryList;

      final statsMap = hierarchyMap['stats'];
      final rawDepts = statsMap is Map<String, dynamic>
          ? (statsMap['departments'] as List<dynamic>? ?? const <dynamic>[])
          : const <dynamic>[];
      final deptStats = rawDepts
          .whereType<Map<String, dynamic>>()
          .map(OrgDepartmentStat.fromJson)
          .toList(growable: false);

      final totalEmployees = (statsMap is Map<String, dynamic>
              ? (statsMap['totalEmployees'] as num?)?.toInt()
              : null) ??
          flatNodes.length;
      final activeEmployees = (statsMap is Map<String, dynamic>
              ? (statsMap['activeEmployees'] as num?)?.toInt()
              : null) ??
          flatNodes
              .where((OrgTreeNode e) => e.status.toLowerCase() == 'active')
              .length;
      final totalDepartments = (statsMap is Map<String, dynamic>
              ? (statsMap['totalDepartments'] as num?)?.toInt()
              : null) ??
          (deptStats.isNotEmpty
              ? deptStats.length
              : flatNodes.map((OrgTreeNode e) => e.department).toSet().length);

      return OrgHierarchySnapshot(
        roots: roots,
        allNodes: flatNodes,
        departmentStats: deptStats,
        totalEmployees: totalEmployees,
        activeEmployees: activeEmployees,
        totalDepartments: totalDepartments,
        scoped: scoped,
        chain: chain,
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<OrgTreeNode>> fetchReportingChain(String idOrEmpId) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiConstants.hierarchyChain(idOrEmpId),
      );
      final data = ApiResponseParser.extractDataMap(res.data);
      final rawChain = data['chain'] as List<dynamic>? ?? const <dynamic>[];
      return rawChain
          .whereType<Map<String, dynamic>>()
          .map(OrgTreeNode.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  List<OrgTreeNode> _buildFallbackTree(List<OrgTreeNode> flat) {
    final byId = <String, OrgTreeNode>{};
    final childrenByParent = <String, List<String>>{};
    for (final n in flat) {
      byId[n.id] = n;
      if (n.employeeId.isNotEmpty) byId[n.employeeId] = n;
      childrenByParent[n.id] = <String>[];
    }

    for (final n in flat) {
      final mgrId = n.managerId;
      if (mgrId != null && mgrId.isNotEmpty && byId.containsKey(mgrId)) {
        final parentId = byId[mgrId]!.id;
        if (parentId != n.id) {
          childrenByParent.putIfAbsent(parentId, () => <String>[]).add(n.id);
        }
      }
    }

    OrgTreeNode attach(String nodeId, Set<String> visiting) {
      final node = byId[nodeId]!;
      if (!visiting.add(nodeId)) return node;
      final childIds = childrenByParent[nodeId] ?? const <String>[];
      final attachedChildren =
          childIds.map((String cid) => attach(cid, visiting)).toList();
      final totalTeam = attachedChildren.fold<int>(
        attachedChildren.length,
        (int sum, OrgTreeNode c) => sum + c.totalTeamCount,
      );
      return node.copyWith(
        children: attachedChildren,
        directReportCount: attachedChildren.length,
        totalTeamCount: totalTeam,
      );
    }

    final roots = flat
        .where((OrgTreeNode n) {
          final mgrId = n.managerId;
          return mgrId == null || mgrId.isEmpty || !byId.containsKey(mgrId);
        })
        .map((OrgTreeNode n) => attach(n.id, <String>{}))
        .toList(growable: false);

    return roots;
  }
}

final hierarchyRepositoryProvider = Provider<HierarchyRepository>(
  (Ref ref) => HierarchyRepository(ref.watch(dioClientProvider)),
);

final hierarchySnapshotProvider = FutureProvider<OrgHierarchySnapshot>(
  (Ref ref) => ref.read(hierarchyRepositoryProvider).fetchHierarchy(),
);
