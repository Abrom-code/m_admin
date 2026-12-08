import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:intl/intl.dart';
import 'package:m_admin/common/widgets/admin_scaffold.dart';
import 'package:m_admin/features/shell/controllers/admin_nav_controller.dart';
import 'package:m_admin/features/notifications/controllers/notifications_controller.dart';
import 'package:m_admin/features/notifications/models/admin_notification_model.dart';
import 'package:m_admin/features/notifications/screens/notification_compose_screen.dart';
import 'package:m_admin/utils/constants/colors.dart';
import 'package:m_admin/utils/constants/sizes.dart';
import 'package:m_admin/utils/helpers/ethiopian_time_helper.dart';
import 'package:m_admin/utils/helpers/helper_functions.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(NotificationsController());

    return AdminScaffold(
      pageIndex: AdminNavPage.notifications,
      onRefresh: controller.load,
      scrollable: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top bar: filter chips + send button OR select-mode actions
          Obx(() {
            final dark = AppHelperFunctions.isDark(context);
            final borderColor = dark ? AppColors.darkBorder : AppColors.borderPrimary;

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.sm, vertical: AppSizes.xs),
              decoration: BoxDecoration(
                color: dark ? AppColors.darkSurface : AppColors.white,
                borderRadius: BorderRadius.circular(AppSizes.borderRadiusMd),
                border: Border.all(color: borderColor),
              ),
              child: controller.isSelecting.value
                  ? _SelectionBar(controller: controller, context: context)
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 600;

                        final typeFilter = _TypeFilter(controller: controller);
                        final sendBtn = FilledButton.icon(
                          onPressed: () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    NotificationComposeScreen(controller: controller),
                              ),
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSizes.md,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Iconsax.send_1_copy, size: 16),
                          label: const Text('Send notification', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        );

                        if (isNarrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: typeFilter,
                              ),
                              const SizedBox(height: 6),
                              sendBtn,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: typeFilter,
                              ),
                            ),
                            const SizedBox(width: AppSizes.sm),
                            sendBtn,
                          ],
                        );
                      },
                    ),
            );
          }),
          Obx(() {
            final draft = controller.draft.value;
            if (draft == null || !draft.hasContent) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: AppSizes.sm),
              child: _SessionDraftBanner(
                draft: draft,
                onOpen: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          NotificationComposeScreen(controller: controller),
                    ),
                  );
                },
                onDiscard: controller.clearDraft,
              ),
            );
          }),
          const SizedBox(height: AppSizes.spaceBtwItems),
          Expanded(child: _NotificationsList(controller: controller)),
        ],
      ),
    );
  }
}

class _SessionDraftBanner extends StatelessWidget {
  const _SessionDraftBanner({
    required this.draft,
    required this.onOpen,
    required this.onDiscard,
  });

  final NotificationDraft draft;
  final VoidCallback onOpen;
  final VoidCallback onDiscard;

  String _audienceLabel() {
    switch (draft.audience) {
      case 'all':
        return 'All students';
      case 'stream:Natural':
        return 'Natural stream';
      case 'stream:Social':
        return 'Social stream';
      case 'status:active':
        return 'Active (premium)';
      case 'status:inactive':
        return 'Inactive users';
      case 'status:pending':
        return 'Pending users';
      case 'user':
        final u = draft.selectedUser;
        if (u == null) return 'Specific user';
        final full = '${u.firstName} ${u.lastName}'.trim();
        return full.isNotEmpty ? full : u.email;
      default:
        return draft.audience;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppHelperFunctions.isDark(context);
    final accent = draft.wasSent ? AppColors.primary : AppColors.warning;
    final title = draft.title.trim();
    final body = draft.body.trim();
    final headline = title.isNotEmpty
        ? title
        : (body.isNotEmpty ? body : '(No title)');

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.md,
        vertical: AppSizes.sm,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: dark ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(AppSizes.borderRadiusMd),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 520;
          final badge = Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              draft.wasSent ? 'SENT DRAFT' : 'UNSENT DRAFT',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: accent,
              ),
            ),
          );

          final info = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  badge,
                  Text(
                    'To: ${_audienceLabel()}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                headline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              if (title.isNotEmpty && body.isNotEmpty)
                Text(
                  body,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          );

          final actions = Wrap(
            spacing: AppSizes.xs,
            runSpacing: AppSizes.xs,
            children: [
              TextButton(
                onPressed: onDiscard,
                child: const Text('Discard'),
              ),
              FilledButton.icon(
                onPressed: onOpen,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSizes.sm,
                    vertical: 6,
                  ),
                ),
                icon: Icon(
                  draft.wasSent
                      ? Iconsax.edit_2_copy
                      : Iconsax.document_text_copy,
                  size: 15,
                ),
                label: Text(
                  draft.wasSent ? 'Edit & Resend' : 'Resume Draft',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                info,
                const SizedBox(height: AppSizes.xs),
                Align(alignment: Alignment.centerRight, child: actions),
              ],
            );
          }

          return Row(
            children: [
              Icon(
                draft.wasSent
                    ? Iconsax.document_copy
                    : Iconsax.edit_2_copy,
                size: 20,
                color: accent,
              ),
              const SizedBox(width: AppSizes.sm),
              Expanded(child: info),
              const SizedBox(width: AppSizes.sm),
              actions,
            ],
          );
        },
      ),
    );
  }
}

/// Toolbar shown while in selection mode.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({required this.controller, required this.context});

  final NotificationsController controller;
  final BuildContext context;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final count = controller.selectedIds.length;
      final all = controller.allSelected;

      return Row(
        children: [
          // Cancel
          IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Cancel',
            onPressed: controller.exitSelectMode,
          ),
          const SizedBox(width: AppSizes.xs),
          Expanded(
            child: Text(
              '$count selected',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          // Select all / deselect all
          TextButton.icon(
            onPressed: controller.toggleSelectAll,
            icon: Icon(
              all ? Icons.deselect_rounded : Icons.select_all_rounded,
              size: 18,
            ),
            label: Text(all ? 'Deselect all' : 'Select all'),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(width: AppSizes.xs),
          // Delete selected
          FilledButton.icon(
            onPressed: count == 0
                ? null
                : () => _confirmDeleteSelected(context, controller),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.md,
                vertical: AppSizes.sm,
              ),
            ),
            icon: controller.isDeleting.value
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.delete_rounded, size: 18),
            label: Text('Delete ($count)'),
          ),
        ],
      );
    });
  }

  Future<void> _confirmDeleteSelected(
    BuildContext context,
    NotificationsController controller,
  ) async {
    final count = controller.selectedIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete $count notification${count == 1 ? '' : 's'}?'),
        content: Text(
          'This will permanently remove $count notification${count == 1 ? '' : 's'} '
          'from the admin panel. Students who already received them will still '
          'see them on their devices.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.deleteSelected();
    }
  }
}

class _TypeFilter extends StatelessWidget {
  const _TypeFilter({required this.controller});

  final NotificationsController controller;

  static final _types = [
    ('', Iconsax.menu_copy, 'All'),
    ('announcement', Iconsax.message_copy, 'Announcement'),
    ('new_content', Iconsax.document_text_copy, 'Content'),
    ('payment', Iconsax.wallet_copy, 'Payment'),
  ];

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (key, icon, label) in _types) ...[
            ChoiceChip(
              showCheckmark: false,
              selected: (controller.typeFilter.value ?? '') == key,
              onSelected: (_) =>
                  controller.setTypeFilter(key.isEmpty ? null : key),
              avatar: Icon(icon, size: 16, color: AppColors.textSecondary),
              label: Text(label, style: const TextStyle(fontSize: 11)),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.xs,
                vertical: 2,
              ),
              visualDensity: VisualDensity.compact,
            ),
            if (_types.last.$1 != key) const SizedBox(width: AppSizes.xs),
          ],
        ],
      ),
    );
  }
}

class _NotificationsList extends StatelessWidget {
  const _NotificationsList({required this.controller});

  final NotificationsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value && controller.rows.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }

      if (controller.errorMessage.value != null && controller.rows.isEmpty) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppColors.error,
                size: 48,
              ),
              const SizedBox(height: AppSizes.sm),
              Text(
                controller.errorMessage.value!,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: AppSizes.md),
              OutlinedButton.icon(
                onPressed: controller.load,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        );
      }

      if (controller.rows.isEmpty) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Iconsax.notification_bing_copy,
                size: 64,
                color: AppColors.darkGrey.withValues(alpha: 0.5),
              ),
              const SizedBox(height: AppSizes.md),
              const Text(
                'No notifications sent yet',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
              ),
            ],
          ),
        );
      }

      return RefreshIndicator(
        onRefresh: controller.load,
        child: ListView.separated(
          padding: const EdgeInsets.all(AppSizes.sm),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: controller.rows.length,
          separatorBuilder: (context, index) =>
              const SizedBox(height: AppSizes.sm),
          itemBuilder: (context, index) {
            final notification = controller.rows[index];
            return Obx(() {
              final isSelecting = controller.isSelecting.value;
              final isSelected =
                  controller.selectedIds.contains(notification.id);
              return _NotificationCard(
                notification: notification,
                isSelecting: isSelecting,
                isSelected: isSelected,
                onTap: () {
                  if (isSelecting) {
                    controller.toggleSelection(notification.id);
                  } else {
                    _showNotificationDetail(context, notification);
                  }
                },
                onLongPress: () {
                  if (!isSelecting) {
                    controller.enterSelectMode(notification.id);
                  }
                },
                onDelete: () => _confirmDelete(context, notification),
              );
            });
          },
        ),
      );
    });
  }

  void _showNotificationDetail(
    BuildContext context,
    AdminNotificationModel notification,
  ) {
    showDialog(
      context: context,
      builder: (context) =>
          _NotificationDetailDialog(notification: notification),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AdminNotificationModel notification,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete notification?'),
        content: const Text(
          'This will permanently remove this notification from the admin panel. '
          'Users who already received it will still see it on their devices.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.delete(notification.id);
    }
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.notification,
    required this.onTap,
    required this.onDelete,
    this.isSelecting = false,
    this.isSelected = false,
    this.onLongPress,
  });

  final AdminNotificationModel notification;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final bool isSelecting;
  final bool isSelected;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final dark = AppHelperFunctions.isDark(context);

    final (label, color, icon) = switch (notification.type) {
      'announcement' => ('Announcement', AppColors.info, Iconsax.message_copy),
      'new_content' => (
        'New content',
        AppColors.success,
        Iconsax.document_text_copy,
      ),
      'payment' => ('Payment', AppColors.warning, Iconsax.wallet_copy),
      _ => (notification.type, AppColors.darkGrey, Iconsax.notification_copy),
    };

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(AppSizes.borderRadiusLg),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(AppSizes.md),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.08)
              : dark
                  ? AppColors.darkCard
                  : AppColors.white,
          borderRadius: BorderRadius.circular(AppSizes.borderRadiusLg),
          border: Border.all(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.5)
                : dark
                    ? AppColors.darkGrey.withValues(alpha: 0.3)
                    : AppColors.grey.withValues(alpha: 0.2),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              spreadRadius: -2,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Checkbox in select mode, type icon otherwise
                if (isSelecting)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSizes.xs),
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: Checkbox(
                        value: isSelected,
                        onChanged: (_) => onTap(),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(
                        AppSizes.borderRadiusSm,
                      ),
                    ),
                    child: Icon(icon, size: 16, color: color),
                  ),
                const SizedBox(width: AppSizes.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                      Text(
                        notification.audienceLabel,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (notification.createdAt != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        DateFormat('MMM d').format(notification.createdAt!),
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        DateFormat('HH:mm').format(notification.createdAt!),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.sm),
            Text(
              notification.title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    notification.body,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                // Hide the per-card delete button in select mode
                if (!isSelecting) ...[
                  const SizedBox(width: AppSizes.sm),
                  IconButton(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline_rounded),
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(
                      foregroundColor: AppColors.error,
                      backgroundColor:
                          AppColors.error.withValues(alpha: 0.08),
                    ),
                    tooltip: 'Delete',
                  ),
                ],
              ],
            ),
            if (notification.scheduledAt != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Iconsax.calendar_1_copy, size: 12, color: AppColors.primary),
                    const SizedBox(width: 4),
                    Text(
                      'Scheduled: ${EthiopianTimeHelper.formatDateTimeWithEth(notification.scheduledAt!)}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotificationDetailDialog extends StatelessWidget {
  const _NotificationDetailDialog({required this.notification});

  final AdminNotificationModel notification;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (notification.type) {
      'announcement' => ('Announcement', AppColors.info, Iconsax.message_copy),
      'new_content' => (
        'New content',
        AppColors.success,
        Iconsax.document_text_copy,
      ),
      'payment' => ('Payment', AppColors.warning, Iconsax.wallet_copy),
      _ => (notification.type, AppColors.darkGrey, Iconsax.notification_copy),
    };

    return Dialog(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        padding: const EdgeInsets.all(AppSizes.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(
                      AppSizes.borderRadiusMd,
                    ),
                  ),
                  child: Icon(icon, size: 20, color: color),
                ),
                const SizedBox(width: AppSizes.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                      Text(
                        notification.audienceLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.md),
            const Divider(height: 1),
            const SizedBox(height: AppSizes.md),
            Text(
              notification.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSizes.sm),
            Text(
              notification.body,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: AppSizes.md),
            if (notification.createdAt != null)
              Row(
                children: [
                  const Icon(
                    Iconsax.clock_copy,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    DateFormat(
                      'MMM d, yyyy at HH:mm',
                    ).format(notification.createdAt!),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
