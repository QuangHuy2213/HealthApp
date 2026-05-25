import 'package:flutter/material.dart';

import 'admin_crud_shared.dart';

class AdminNotificationsScreen extends StatelessWidget {
  const AdminNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminSimpleCrudScreen(
      title: 'Quản lý thông báo',
      load: AdminCrudLoaders.loadNotifications,
      upsert: AdminCrudLoaders.upsertNotification,
      remove: AdminCrudLoaders.noDelete,
      idKey: 'notification_id',
      primaryField: 'title',
      secondaryField: 'message',
      extraFields: ['sent_by'],
      hideDelete: true,
      fieldLabels: {
        'title': 'Tiêu đề',
        'message': 'Nội dung thông báo',
        'sent_by': 'Người gửi',
      },
    );
  }
}
