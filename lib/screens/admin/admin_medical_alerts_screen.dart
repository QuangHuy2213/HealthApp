import 'package:flutter/material.dart';

import 'admin_crud_shared.dart';

class AdminMedicalAlertsScreen extends StatelessWidget {
  const AdminMedicalAlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminSimpleCrudScreen(
      title: 'Cập nhật cảnh báo y tế',
      load: AdminCrudLoaders.loadAlerts,
      upsert: AdminCrudLoaders.upsertAlert,
      remove: AdminCrudLoaders.deleteAlert,
      idKey: 'alert_id',
      primaryField: 'title',
      secondaryField: 'content',
      extraFields: ['source_url', 'severity'],
      fieldLabels: {
        'title': 'Tiêu đề cảnh báo',
        'content': 'Nội dung cảnh báo',
        'source_url': 'Nguồn tham khảo',
        'severity': 'Mức độ (low/medium/high)',
      },
    );
  }
}
