import 'package:flutter/material.dart';

import 'admin_crud_shared.dart';

class AdminMedicationCatalogScreen extends StatelessWidget {
  const AdminMedicationCatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminSimpleCrudScreen(
      title: 'Danh mục thuốc cơ bản',
      load: AdminCrudLoaders.loadMeds,
      upsert: AdminCrudLoaders.upsertMed,
      remove: AdminCrudLoaders.deleteMed,
      idKey: 'med_dict_id',
      primaryField: 'med_name',
      secondaryField: 'usage',
      extraFields: ['dosage', 'side_effects'],
      fieldLabels: {
        'med_name': 'Tên thuốc',
        'usage': 'Công dụng',
        'dosage': 'Liều dùng',
        'side_effects': 'Tác dụng phụ',
      },
    );
  }
}
