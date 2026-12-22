import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/section_header.dart';
import '../data/portal_repository.dart';
import '../domain/portal_mode.dart';
import '../domain/portal_models.dart';
import 'portal_controllers.dart';

class AdminRbacPortalScreen extends ConsumerStatefulWidget {
  const AdminRbacPortalScreen({super.key});

  @override
  ConsumerState<AdminRbacPortalScreen> createState() =>
      _AdminRbacPortalScreenState();
}

class _AdminRbacPortalScreenState extends ConsumerState<AdminRbacPortalScreen> {
  String _selectedRoleKey = 'manager';
  bool _savingPerms = false;

  Future<void> _togglePermission(
    RbacRoleDefinition role,
    String permKey,
    bool enabled,
  ) async {
    if (role.roleKey == 'admin') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Admin holds full company-wide governance and cannot be restricted.',
          ),
        ),
      );
      return;
    }

    final updated = Set<String>.from(role.permissions);
    if (enabled) {
      updated.add(permKey);
    } else {
      updated.remove(permKey);
    }

    setState(() => _savingPerms = true);
    try {
      await ref.read(portalRepositoryProvider).updateRolePermissions(
            roleKey: role.roleKey,
            permissions: updated.toList(),
          );
      await ref.read(adminRbacControllerProvider.notifier).refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated ${role.name} permission matrix.')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _savingPerms = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncAdmin = ref.watch(adminRbacControllerProvider);

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const StitchPortalAppBar(subtitle: 'Admin & RBAC Control'),
        body: asyncAdmin.when(
          loading: () => const LoadingShimmer(itemCount: 4),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () =>
                ref.read(adminRbacControllerProvider.notifier).refresh(),
          ),
          data: (AdminRbacSnapshot snap) {
            final roles = snap.roles;
            final activeRole = roles.firstWhere(
              (RbacRoleDefinition r) => r.roleKey == _selectedRoleKey,
              orElse: () => roles.isNotEmpty
                  ? roles.first
                  : const RbacRoleDefinition(
                      roleKey: 'manager',
                      name: 'Manager',
                      description: 'Department access',
                      scope: 'department',
                      permissions: <String>[],
                    ),
            );

            // Group permission matrix entries cleanly by module
            final byModule = <String, List<RbacPermissionItem>>{};
            for (final p in snap.permissions) {
              byModule.putIfAbsent(p.moduleName, () => <RbacPermissionItem>[]).add(p);
            }
            final modules = byModule.keys.toList();

            return RefreshIndicator(
              color: tokens.accent,
              onRefresh: () =>
                  ref.read(adminRbacControllerProvider.notifier).refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 114),
                children: <Widget>[
                  // Stitch #10 System Health Hero Card
                  StaggeredEntrance(
                    index: 0,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppColors.clockHeroGradient,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AppColors.electricCyan.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              const Text(
                                'SYSTEM HEALTH & ORGANIZATION',
                                style: TextStyle(
                                  color: Color(0xCC9FE8F5),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const Spacer(),
                              EdufyiStatusBadge(
                                label: snap.isSystemHealthy
                                    ? 'Operational · ${snap.dbPingMs}ms'
                                    : 'Degraded',
                                tone: snap.isSystemHealthy
                                    ? BadgeTone.success
                                    : BadgeTone.danger,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '${snap.departmentCount} Depts · ${snap.campusCount} Campuses · ${snap.teamCount} Teams',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Database ${snap.databaseStatus} · ${snap.mismatchCount} org data flags',
                            style: const TextStyle(
                              color: Color(0xB8E2F4F7),
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: PremiumButton(
                                  label: 'Analytics',
                                  icon: Icons.bar_chart_rounded,
                                  height: 38,
                                  variant: PremiumButtonVariant.glass,
                                  onPressed: () =>
                                      context.push(AppRoutes.workAnalytics),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: PremiumButton(
                                  label: 'Tasks',
                                  icon: Icons.task_alt_rounded,
                                  height: 38,
                                  variant: PremiumButtonVariant.glass,
                                  onPressed: () =>
                                      context.push(AppRoutes.taskManagement),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: PremiumButton(
                                  label: 'My Shift',
                                  icon: Icons.fingerprint_rounded,
                                  height: 36,
                                  variant: PremiumButtonVariant.glass,
                                  onPressed: () =>
                                      context.go(AppRoutes.attendance),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: PremiumButton(
                                  label: 'Leave Queue',
                                  icon: Icons.event_available_rounded,
                                  height: 36,
                                  variant: PremiumButtonVariant.glass,
                                  onPressed: () => context.go(AppRoutes.leave),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(title: '5-Role RBAC Permissions'),
                  if (roles.isNotEmpty)
                    SizedBox(
                      height: 38,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: roles.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (BuildContext context, int i) {
                          final r = roles[i];
                          final selected = r.roleKey == activeRole.roleKey;
                          return ChoiceChip(
                            label: Text(r.name),
                            selected: selected,
                            selectedColor: tokens.softAccent,
                            onSelected: (_) => setState(() {
                              _selectedRoleKey = r.roleKey;
                            }),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 10),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${activeRole.name} Scope: ${activeRole.scope.toUpperCase()}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall,
                                  ),
                                  Text(
                                    activeRole.description.isNotEmpty
                                        ? activeRole.description
                                        : 'Live permission bindings saved to MongoDB',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: tokens.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            if (_savingPerms)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            else
                              EdufyiStatusBadge(
                                label: '${activeRole.permissions.length} Grants',
                                tone: BadgeTone.info,
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (modules.isEmpty)
                          Text(
                            'Permissions: ${activeRole.permissions.take(12).join(', ')}',
                            style: Theme.of(context).textTheme.bodySmall,
                          )
                        else
                          for (final String mod in modules.take(8)) ...<Widget>[
                            Padding(
                              padding: const EdgeInsets.only(top: 8, bottom: 4),
                              child: Text(
                                mod,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: tokens.accent,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: (byModule[mod] ?? const <RbacPermissionItem>[])
                                  .map((RbacPermissionItem perm) {
                                final granted = activeRole.roleKey == 'admin' ||
                                    activeRole.permissions.contains('*') ||
                                    activeRole.permissions.contains(perm.key);
                                return FilterChip(
                                  label: Text(
                                    perm.actionName,
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  selected: granted,
                                  selectedColor: tokens.softAccent,
                                  onSelected: activeRole.roleKey == 'admin' ||
                                          _savingPerms
                                      ? null
                                      : (bool val) => _togglePermission(
                                            activeRole,
                                            perm.key,
                                            val,
                                          ),
                                );
                              }).toList(),
                            ),
                          ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(title: 'System & Audit Stream'),
                  if (snap.auditLogs.isEmpty)
                    const GlassCard(
                      child: Text('No security audit events recorded yet.'),
                    )
                  else
                    GroupedSurface(
                      children: snap.auditLogs
                          .take(12)
                          .map(
                            (AuditLogItem log) => GroupedListRow(
                              title: '${log.action} · ${log.actorName}',
                              subtitle:
                                  '${log.details}\n${log.timestamp} · ${log.ip}',
                              trailing: EdufyiStatusBadge(
                                label: log.actorRole,
                                tone: BadgeTone.neutral,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
