import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../../../shared/widgets/stat_and_attendance_cards.dart';
import '../data/hierarchy_repository.dart';

enum _OrgViewMode { chart, tree, departments }

class _DeptPalette {
  const _DeptPalette({
    required this.accent,
    required this.badgeBg,
    required this.badgeText,
  });

  final Color accent;
  final Color badgeBg;
  final Color badgeText;
}

_DeptPalette _deptPalette(String department, bool isDark) {
  final lower = department.toLowerCase();
  if (lower.contains('executive')) {
    return isDark
        ? const _DeptPalette(
            accent: Color(0xFFA78BFA),
            badgeBg: Color(0x2B8B5CF6),
            badgeText: Color(0xFFDDD6FE),
          )
        : const _DeptPalette(
            accent: Color(0xFF7C3AED),
            badgeBg: Color(0xFFEDE9FE),
            badgeText: Color(0xFF5B21B6),
          );
  }
  if (lower.contains('revenue') || lower.contains('sales') || lower.contains('growth')) {
    return isDark
        ? const _DeptPalette(
            accent: Color(0xFFFBBF24),
            badgeBg: Color(0x2BF59E0B),
            badgeText: Color(0xFFFDE68A),
          )
        : const _DeptPalette(
            accent: Color(0xFFD97706),
            badgeBg: Color(0xFFFEF3C7),
            badgeText: Color(0xFF92400E),
          );
  }
  if (lower.contains('tech') || lower.contains('eng') || lower.contains('product')) {
    return isDark
        ? const _DeptPalette(
            accent: Color(0xFF60A5FA),
            badgeBg: Color(0x2B3B82F6),
            badgeText: Color(0xFFBFDBFE),
          )
        : const _DeptPalette(
            accent: Color(0xFF2563EB),
            badgeBg: Color(0xFFDBEAFE),
            badgeText: Color(0xFF1E40AF),
          );
  }
  if (lower.contains('human') || lower.contains('hr') || lower.contains('people')) {
    return isDark
        ? const _DeptPalette(
            accent: Color(0xFF34D399),
            badgeBg: Color(0x2B10B981),
            badgeText: Color(0xFFA7F3D0),
          )
        : const _DeptPalette(
            accent: Color(0xFF059669),
            badgeBg: Color(0xFFD1FAE5),
            badgeText: Color(0xFF065F46),
          );
  }
  return isDark
      ? const _DeptPalette(
          accent: Color(0xFF2CB5B7),
          badgeBg: Color(0x2B00B4D8),
          badgeText: Color(0xFFA5F3FC),
        )
      : const _DeptPalette(
          accent: AppColors.primary,
          badgeBg: AppColors.primarySoft,
          badgeText: AppColors.primaryDeep,
        );
}

String _roleLabel(String role) {
  final clean = role.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
  return switch (clean) {
    'managing_director' || 'director' => 'Managing Director',
    'co_founder' => 'Co-Founder',
    'vertical_head' => 'Vertical Head',
    'revenue_growth_manager' => 'Revenue Manager',
    'manager' => 'Manager',
    'team_lead' || 'team_leader' => 'Team Lead',
    'hr' => 'HR',
    'hr_executive' => 'HR Executive',
    'admin' => 'Admin',
    'employee' => 'Associate',
    _ => clean
        .split('_')
        .where((String p) => p.isNotEmpty)
        .map((String p) => '${p[0].toUpperCase()}${p.substring(1)}')
        .join(' '),
  };
}

class DirectoryScreen extends ConsumerStatefulWidget {
  const DirectoryScreen({super.key});

  @override
  ConsumerState<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends ConsumerState<DirectoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TransformationController _canvasCtrl = TransformationController();

  _OrgViewMode _viewMode = _OrgViewMode.chart;
  String _search = '';
  String _departmentFilter = 'All';
  String? _selectedNodeId;
  final Set<String> _collapsedIds = <String>{};

  @override
  void dispose() {
    _searchCtrl.dispose();
    _canvasCtrl.dispose();
    super.dispose();
  }

  void _resetZoom({double scale = 0.88}) {
    final matrix = Matrix4.identity();
    matrix.setEntry(0, 0, scale);
    matrix.setEntry(1, 1, scale);
    matrix.setEntry(2, 2, scale);
    _canvasCtrl.value = matrix;
  }

  void _stepZoom(double factor) {
    final current = _canvasCtrl.value.clone();
    final curScale = current.getMaxScaleOnAxis();
    final nextScale = (curScale * factor).clamp(0.4, 1.5);
    final ratio = nextScale / (curScale <= 0 ? 1.0 : curScale);
    final matrix = Matrix4.identity();
    matrix.setEntry(0, 0, ratio);
    matrix.setEntry(1, 1, ratio);
    matrix.setEntry(2, 2, ratio);
    _canvasCtrl.value = matrix.multiplied(current);
  }

  void _expandAll() {
    setState(() => _collapsedIds.clear());
  }

  void _collapseToTop(OrgHierarchySnapshot snap) {
    setState(() {
      _collapsedIds.clear();
      for (final node in snap.allNodes) {
        if (node.children.isNotEmpty) {
          _collapsedIds.add(node.keyId);
        }
      }
      for (final r in snap.roots) {
        _collapsedIds.remove(r.keyId);
      }
    });
  }

  void _toggleCollapse(String nodeId) {
    setState(() {
      if (_collapsedIds.contains(nodeId)) {
        _collapsedIds.remove(nodeId);
      } else {
        _collapsedIds.add(nodeId);
      }
    });
  }

  List<OrgTreeNode> _filterTree(List<OrgTreeNode> roots, String dept) {
    if (dept == 'All') return roots;
    OrgTreeNode? filterNode(OrgTreeNode node) {
      final keptChildren = node.children
          .map(filterNode)
          .whereType<OrgTreeNode>()
          .toList(growable: false);
      if (node.department == dept || keptChildren.isNotEmpty) {
        return node.copyWith(children: keptChildren);
      }
      return null;
    }

    return roots.map(filterNode).whereType<OrgTreeNode>().toList(growable: false);
  }

  OrgTreeNode? _findInTree(List<OrgTreeNode> roots, String keyId) {
    for (final node in roots) {
      if (node.keyId == keyId || node.employeeId == keyId || node.id == keyId) {
        return node;
      }
      final found = _findInTree(node.children, keyId);
      if (found != null) return found;
    }
    return null;
  }

  Future<void> _openInspector(
    OrgTreeNode person,
    OrgHierarchySnapshot snap,
  ) async {
    setState(() {
      _selectedNodeId = person.keyId;
    });

    final fullNode = _findInTree(snap.roots, person.keyId) ?? person;
    List<OrgTreeNode> chain = const <OrgTreeNode>[];
    try {
      chain = await ref
          .read(hierarchyRepositoryProvider)
          .fetchReportingChain(person.employeeId.isNotEmpty ? person.employeeId : person.id);
    } catch (_) {}

    if (!mounted) return;
    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        final tokens = EdufyiThemeTokens.of(ctx);
        final deptStyle = _deptPalette(fullNode.department, tokens.isDark);
        return GlassBottomSheet(
          title: fullNode.name,
          subtitle: '${fullNode.designation} · ${fullNode.department}',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  ProfileAvatar(
                    initials: fullNode.initials,
                    radius: 26,
                    backgroundColor: deptStyle.badgeBg,
                    foregroundColor: deptStyle.badgeText,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            EdufyiStatusBadge(
                              label: _roleLabel(fullNode.role),
                              tone: BadgeTone.info,
                            ),
                            EdufyiStatusBadge(
                              label: fullNode.employeeId,
                              tone: BadgeTone.neutral,
                            ),
                            EdufyiStatusBadge(
                              label: fullNode.status == 'active'
                                  ? 'Active'
                                  : fullNode.status,
                              tone: fullNode.status == 'active'
                                  ? BadgeTone.success
                                  : BadgeTone.warning,
                            ),
                          ],
                        ),
                        if (fullNode.email.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            fullNode.email,
                            style: Theme.of(ctx)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              KpiMetricStrip(
                items: <KpiMetricItem>[
                  KpiMetricItem(
                    label: 'Direct reports',
                    value: '${fullNode.directReportCount}',
                  ),
                  KpiMetricItem(
                    label: 'Total team',
                    value: '${fullNode.totalTeamCount}',
                  ),
                  KpiMetricItem(
                    label: 'Department',
                    value: fullNode.department.split(' ').first,
                    valueColor: deptStyle.accent,
                  ),
                ],
              ),
              if (chain.isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                Text(
                  'Reporting chain (${chain.length} levels)',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                GroupedSurface(
                  children: <Widget>[
                    for (int i = 0; i < chain.length; i++)
                      _ChainStepRow(
                        node: chain[i],
                        level: i,
                        isTarget: chain[i].keyId == fullNode.keyId,
                        onTap: chain[i].keyId == fullNode.keyId
                            ? null
                            : () {
                                Navigator.of(ctx).pop();
                                _openInspector(chain[i], snap);
                              },
                      ),
                  ],
                ),
              ],
              if (fullNode.children.isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                Text(
                  'Direct reports (${fullNode.children.length})',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                GroupedSurface(
                  children: fullNode.children
                      .map(
                        (OrgTreeNode report) => GroupedListRow(
                          title: report.name,
                          subtitle:
                              '${report.designation} · ${report.totalTeamCount > 0 ? '${report.totalTeamCount} team' : report.employeeId}',
                          leading: ProfileAvatar(
                            initials: report.initials,
                            radius: 17,
                          ),
                          trailing: report.directReportCount > 0
                              ? EdufyiStatusBadge(
                                  label: '${report.directReportCount} direct',
                                  tone: BadgeTone.neutral,
                                )
                              : null,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _openInspector(report, snap);
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncHierarchy = ref.watch(hierarchySnapshotProvider);

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: GlassAppBar(
          eyebrow: 'Reporting structure and teams',
          title: 'Organization Hierarchy',
          actions: <Widget>[
            IconButton(
              tooltip: 'Refresh',
              onPressed: () => ref.invalidate(hierarchySnapshotProvider),
              icon: Icon(Icons.refresh_rounded, color: tokens.accent),
            ),
          ],
        ),
        body: asyncHierarchy.when(
          loading: () => const LoadingShimmer(itemCount: 5),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(hierarchySnapshotProvider),
          ),
          data: (OrgHierarchySnapshot snap) {
            final deptNames = <String>{
              'All',
              ...snap.allNodes
                  .map((OrgTreeNode n) => n.department)
                  .where((String d) => d.isNotEmpty),
            }.toList();

            final q = _search.trim().toLowerCase();
            final searchMatches = q.isEmpty
                ? const <OrgTreeNode>[]
                : snap.allNodes.where((OrgTreeNode n) {
                    return n.name.toLowerCase().contains(q) ||
                        n.employeeId.toLowerCase().contains(q) ||
                        n.designation.toLowerCase().contains(q) ||
                        n.department.toLowerCase().contains(q);
                  }).take(8).toList();

            final visibleRoots = _filterTree(snap.roots, _departmentFilter);
            final chainIds = <String>{
              for (final c in snap.chain) c.keyId,
            };

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      KpiMetricStrip(
                        items: <KpiMetricItem>[
                          KpiMetricItem(
                            label: 'Total staff',
                            value: '${snap.totalEmployees}',
                          ),
                          KpiMetricItem(
                            label: 'Departments',
                            value: '${snap.totalDepartments}',
                          ),
                          KpiMetricItem(
                            label: 'Active rate',
                            value: '${snap.activePercent}%',
                            valueColor: AppColors.success,
                          ),
                        ],
                      ),
                      if (snap.scoped && snap.chain.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.glassSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.info.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.account_tree_outlined,
                                size: 16,
                                color: AppColors.info,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Your line: ${snap.chain.map((OrgTreeNode e) => e.name).join('  ›  ')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: tokens.textPrimary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: PremiumInput(
                              controller: _searchCtrl,
                              label: 'Search hierarchy',
                              hint: 'Name, ID, or designation',
                              prefixIcon: Icons.search_rounded,
                              suffixIcon: _search.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded, size: 18),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => _search = '');
                                      },
                                    )
                                  : null,
                              onChanged: (String v) =>
                                  setState(() => _search = v),
                            ),
                          ),
                        ],
                      ),
                      if (searchMatches.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 8),
                        GroupedSurface(
                          children: searchMatches
                              .map(
                                (OrgTreeNode match) => GroupedListRow(
                                  title: match.name,
                                  subtitle:
                                      '${match.designation} · ${match.department}',
                                  leading: ProfileAvatar(
                                    initials: match.initials,
                                    radius: 16,
                                  ),
                                  trailing: EdufyiStatusBadge(
                                    label: match.employeeId,
                                    tone: BadgeTone.neutral,
                                  ),
                                  onTap: () {
                                    _searchCtrl.clear();
                                    setState(() {
                                      _search = '';
                                      _selectedNodeId = match.keyId;
                                      _collapsedIds.clear();
                                    });
                                    _openInspector(match, snap);
                                  },
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: SizedBox(
                              height: 36,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: deptNames.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 6),
                                itemBuilder: (BuildContext context, int i) {
                                  final dept = deptNames[i];
                                  final selected = _departmentFilter == dept;
                                  return ChoiceChip(
                                    label: Text(dept),
                                    selected: selected,
                                    selectedColor: tokens.softAccent,
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: selected
                                          ? tokens.accent
                                          : tokens.textSecondary,
                                    ),
                                    onSelected: (_) => setState(
                                      () => _departmentFilter = dept,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<_OrgViewMode>(
                        showSelectedIcon: false,
                        segments: const <ButtonSegment<_OrgViewMode>>[
                          ButtonSegment<_OrgViewMode>(
                            value: _OrgViewMode.chart,
                            icon: Icon(Icons.account_tree_outlined, size: 16),
                            label: Text('Chart'),
                          ),
                          ButtonSegment<_OrgViewMode>(
                            value: _OrgViewMode.tree,
                            icon: Icon(Icons.format_list_bulleted_rounded, size: 16),
                            label: Text('Tree'),
                          ),
                          ButtonSegment<_OrgViewMode>(
                            value: _OrgViewMode.departments,
                            icon: Icon(Icons.business_outlined, size: 16),
                            label: Text('Teams'),
                          ),
                        ],
                        selected: <_OrgViewMode>{_viewMode},
                        onSelectionChanged: (Set<_OrgViewMode> sel) {
                          if (sel.isNotEmpty) {
                            setState(() => _viewMode = sel.first);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: switch (_viewMode) {
                    _OrgViewMode.chart => _buildChartCanvas(
                        context,
                        snap,
                        visibleRoots,
                        chainIds,
                      ),
                    _OrgViewMode.tree => _buildOutlineTree(
                        context,
                        snap,
                        visibleRoots,
                        chainIds,
                      ),
                    _OrgViewMode.departments => _buildDepartmentView(
                        context,
                        snap,
                      ),
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildChartCanvas(
    BuildContext context,
    OrgHierarchySnapshot snap,
    List<OrgTreeNode> visibleRoots,
    Set<String> chainIds,
  ) {
    final tokens = EdufyiThemeTokens.of(context);
    if (visibleRoots.isEmpty) {
      return const EmptyState(
        icon: Icons.account_tree_outlined,
        title: 'No matching hierarchy nodes',
        message: 'Clear department filters or refresh to view the full chart.',
      );
    }

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: <Widget>[
              TextButton.icon(
                onPressed: _expandAll,
                icon: const Icon(Icons.unfold_more_rounded, size: 16),
                label: const Text('Expand'),
              ),
              TextButton.icon(
                onPressed: () => _collapseToTop(snap),
                icon: const Icon(Icons.unfold_less_rounded, size: 16),
                label: const Text('Collapse'),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Zoom out',
                onPressed: () => _stepZoom(0.85),
                icon: Icon(Icons.zoom_out_rounded, color: tokens.textSecondary),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Zoom in',
                onPressed: () => _stepZoom(1.18),
                icon: Icon(Icons.zoom_in_rounded, color: tokens.textSecondary),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Reset view',
                onPressed: () => _resetZoom(scale: 0.9),
                icon: Icon(Icons.fit_screen_outlined, color: tokens.textSecondary),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            decoration: BoxDecoration(
              color: tokens.surfaceSunken,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: tokens.subtleBorder),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: InteractiveViewer(
                transformationController: _canvasCtrl,
                constrained: false,
                minScale: 0.35,
                maxScale: 1.6,
                boundaryMargin: const EdgeInsets.all(220),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (int i = 0; i < visibleRoots.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: 28),
                        _OrgCanvasBranch(
                          node: visibleRoots[i],
                          selectedId: _selectedNodeId,
                          chainIds: chainIds,
                          collapsedIds: _collapsedIds,
                          onToggleCollapse: _toggleCollapse,
                          onSelect: (OrgTreeNode n) => _openInspector(n, snap),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOutlineTree(
    BuildContext context,
    OrgHierarchySnapshot snap,
    List<OrgTreeNode> visibleRoots,
    Set<String> chainIds,
  ) {
    if (visibleRoots.isEmpty) {
      return const EmptyState(
        icon: Icons.account_tree_outlined,
        title: 'No matching branches',
        message: 'Switch department filter to see hierarchy branches.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: <Widget>[
        for (final root in visibleRoots)
          _OrgOutlineNode(
            node: root,
            level: 0,
            selectedId: _selectedNodeId,
            chainIds: chainIds,
            collapsedIds: _collapsedIds,
            onToggleCollapse: _toggleCollapse,
            onSelect: (OrgTreeNode n) => _openInspector(n, snap),
          ),
      ],
    );
  }

  Widget _buildDepartmentView(
    BuildContext context,
    OrgHierarchySnapshot snap,
  ) {
    final tokens = EdufyiThemeTokens.of(context);
    final grouped = <String, List<OrgTreeNode>>{};
    for (final p in snap.allNodes) {
      if (_departmentFilter != 'All' && p.department != _departmentFilter) {
        continue;
      }
      grouped.putIfAbsent(p.department, () => <OrgTreeNode>[]).add(p);
    }
    final deptKeys = grouped.keys.toList()..sort();

    if (deptKeys.isEmpty) {
      return const EmptyState(
        icon: Icons.business_outlined,
        title: 'No departments visible',
        message: 'Try selecting All departments.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      itemCount: deptKeys.length,
      itemBuilder: (BuildContext context, int i) {
        final dept = deptKeys[i];
        final members = grouped[dept]!;
        final palette = _deptPalette(dept, tokens.isDark);
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 2, right: 2),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: palette.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        dept,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    Text(
                      '${members.length} members',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: tokens.textMuted,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                    ),
                  ],
                ),
              ),
              GroupedSurface(
                children: members
                    .map(
                      (OrgTreeNode m) => GroupedListRow(
                        title: m.name,
                        subtitle:
                            '${m.designation} · ${_roleLabel(m.role)}${m.managerName != null && m.managerName!.isNotEmpty ? ' · Reports to ${m.managerName}' : ''}',
                        leading: ProfileAvatar(
                          initials: m.initials,
                          radius: 18,
                          backgroundColor: palette.badgeBg,
                          foregroundColor: palette.badgeText,
                        ),
                        trailing: EdufyiStatusBadge(
                          label: m.employeeId,
                          tone: BadgeTone.neutral,
                        ),
                        onTap: () => _openInspector(m, snap),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _OrgCanvasBranch extends StatelessWidget {
  const _OrgCanvasBranch({
    required this.node,
    required this.selectedId,
    required this.chainIds,
    required this.collapsedIds,
    required this.onToggleCollapse,
    required this.onSelect,
  });

  final OrgTreeNode node;
  final String? selectedId;
  final Set<String> chainIds;
  final Set<String> collapsedIds;
  final ValueChanged<String> onToggleCollapse;
  final ValueChanged<OrgTreeNode> onSelect;

  static const double _cardWidth = 236;
  static const double _siblingGap = 20;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final isCollapsed = collapsedIds.contains(node.keyId);
    final visibleChildren = isCollapsed ? const <OrgTreeNode>[] : node.children;
    final hasVisibleChildren = visibleChildren.isNotEmpty;
    final isInChain = chainIds.contains(node.keyId);
    final lineColor = isInChain ? tokens.accent : tokens.glassBorder;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _OrgNodeCard(
          node: node,
          width: _cardWidth,
          selected: selectedId == node.keyId,
          inChain: isInChain,
          collapsed: isCollapsed,
          onToggleCollapse: () => onToggleCollapse(node.keyId),
          onTap: () => onSelect(node),
        ),
        if (hasVisibleChildren) ...<Widget>[
          Container(width: 2, height: 22, color: lineColor),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (int i = 0; i < visibleChildren.length; i++)
                _ChildSlotColumn(
                  childNode: visibleChildren[i],
                  isFirst: i == 0,
                  isLast: i == visibleChildren.length - 1,
                  isSingle: visibleChildren.length == 1,
                  siblingGap: _siblingGap,
                  lineColor: tokens.glassBorder,
                  activeLineColor: tokens.accent,
                  childInChain: chainIds.contains(visibleChildren[i].keyId),
                  parentInChain: isInChain,
                  child: _OrgCanvasBranch(
                    node: visibleChildren[i],
                    selectedId: selectedId,
                    chainIds: chainIds,
                    collapsedIds: collapsedIds,
                    onToggleCollapse: onToggleCollapse,
                    onSelect: onSelect,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ChildSlotColumn extends StatelessWidget {
  const _ChildSlotColumn({
    required this.childNode,
    required this.isFirst,
    required this.isLast,
    required this.isSingle,
    required this.siblingGap,
    required this.lineColor,
    required this.activeLineColor,
    required this.childInChain,
    required this.parentInChain,
    required this.child,
  });

  final OrgTreeNode childNode;
  final bool isFirst;
  final bool isLast;
  final bool isSingle;
  final double siblingGap;
  final Color lineColor;
  final Color activeLineColor;
  final bool childInChain;
  final bool parentInChain;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final stemColor = childInChain && parentInChain ? activeLineColor : lineColor;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: siblingGap / 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!isSingle)
            SizedBox(
              height: 2,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Container(
                      height: 2,
                      color: isFirst
                          ? Colors.transparent
                          : (childInChain && parentInChain
                              ? activeLineColor
                              : lineColor),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 2,
                      color: isLast ? Colors.transparent : lineColor,
                    ),
                  ),
                ],
              ),
            ),
          Container(width: 2, height: 20, color: stemColor),
          child,
        ],
      ),
    );
  }
}

class _OrgNodeCard extends StatelessWidget {
  const _OrgNodeCard({
    required this.node,
    required this.width,
    required this.selected,
    required this.inChain,
    required this.collapsed,
    required this.onToggleCollapse,
    required this.onTap,
  });

  final OrgTreeNode node;
  final double width;
  final bool selected;
  final bool inChain;
  final bool collapsed;
  final VoidCallback onToggleCollapse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final deptStyle = _deptPalette(node.department, tokens.isDark);
    final hasChildren = node.children.isNotEmpty;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: width,
          decoration: BoxDecoration(
            color: tokens.glassSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? deptStyle.accent
                  : inChain
                      ? tokens.accent
                      : tokens.subtleBorder,
              width: selected || inChain ? 1.8 : 1,
            ),
            boxShadow: tokens.isDark
                ? null
                : <BoxShadow>[
                    BoxShadow(
                      color: tokens.shadowColor,
                      blurRadius: selected ? 14 : 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                height: 3.5,
                decoration: BoxDecoration(
                  color: deptStyle.accent,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(13)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: deptStyle.badgeBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              node.department,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: deptStyle.badgeText,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: node.status == 'active'
                                ? AppColors.liveGreen
                                : AppColors.accentGold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        ProfileAvatar(
                          initials: node.initials,
                          radius: 19,
                          backgroundColor: deptStyle.badgeBg,
                          foregroundColor: deptStyle.badgeText,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                node.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                node.designation,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: tokens.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Divider(height: 1, color: tokens.subtleBorder),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${node.directReportCount} direct · ${node.totalTeamCount} team',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontSize: 11,
                                  color: tokens.textMuted,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                        if (hasChildren)
                          InkWell(
                            onTap: onToggleCollapse,
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.surfaceSunken,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: tokens.subtleBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    collapsed
                                        ? Icons.chevron_right_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 14,
                                    color: tokens.accent,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    '${node.children.length}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrgOutlineNode extends StatelessWidget {
  const _OrgOutlineNode({
    required this.node,
    required this.level,
    required this.selectedId,
    required this.chainIds,
    required this.collapsedIds,
    required this.onToggleCollapse,
    required this.onSelect,
  });

  final OrgTreeNode node;
  final int level;
  final String? selectedId;
  final Set<String> chainIds;
  final Set<String> collapsedIds;
  final ValueChanged<String> onToggleCollapse;
  final ValueChanged<OrgTreeNode> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final deptStyle = _deptPalette(node.department, tokens.isDark);
    final isCollapsed = collapsedIds.contains(node.keyId);
    final hasChildren = node.children.isNotEmpty;
    final inChain = chainIds.contains(node.keyId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.only(left: (level * 16.0).clamp(0, 80), bottom: 8),
          child: Row(
            children: <Widget>[
              if (level > 0)
                Container(
                  width: 12,
                  height: 2,
                  margin: const EdgeInsets.only(right: 6),
                  color: inChain ? tokens.accent : tokens.subtleBorder,
                ),
              Expanded(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: () => onSelect(node),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.glassSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selectedId == node.keyId || inChain
                              ? deptStyle.accent
                              : tokens.subtleBorder,
                          width: selectedId == node.keyId ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          if (hasChildren)
                            InkWell(
                              onTap: () => onToggleCollapse(node.keyId),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  isCollapsed
                                      ? Icons.chevron_right_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: tokens.accent,
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 26),
                          ProfileAvatar(
                            initials: node.initials,
                            radius: 17,
                            backgroundColor: deptStyle.badgeBg,
                            foregroundColor: deptStyle.badgeText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  node.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  '${node.designation} · ${node.department}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: tokens.textMuted),
                                ),
                              ],
                            ),
                          ),
                          if (node.totalTeamCount > 0)
                            EdufyiStatusBadge(
                              label: '${node.totalTeamCount} team',
                              tone: BadgeTone.neutral,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!isCollapsed && hasChildren)
          ...node.children.map(
            (OrgTreeNode child) => _OrgOutlineNode(
              node: child,
              level: level + 1,
              selectedId: selectedId,
              chainIds: chainIds,
              collapsedIds: collapsedIds,
              onToggleCollapse: onToggleCollapse,
              onSelect: onSelect,
            ),
          ),
      ],
    );
  }
}

class _ChainStepRow extends StatelessWidget {
  const _ChainStepRow({
    required this.node,
    required this.level,
    required this.isTarget,
    this.onTap,
  });

  final OrgTreeNode node;
  final int level;
  final bool isTarget;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: <Widget>[
            SizedBox(width: (level * 12.0).clamp(0, 48)),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isTarget ? tokens.accent : tokens.textMuted,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    node.name,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight:
                              isTarget ? FontWeight.w600 : FontWeight.w500,
                          color: isTarget ? tokens.accent : tokens.textPrimary,
                        ),
                  ),
                  Text(
                    '${node.designation} · ${node.department}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textMuted,
                        ),
                  ),
                ],
              ),
            ),
            if (!isTarget)
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: tokens.textMuted,
              ),
          ],
        ),
      ),
    );
  }
}
