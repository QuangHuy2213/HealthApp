import 'package:flutter/material.dart';

import 'admin_crud_shared.dart';

class AdminFoodDatabaseScreen extends StatelessWidget {
  const AdminFoodDatabaseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminSimpleCrudScreen(
      title: 'Từ điển thực phẩm',
      load: AdminCrudLoaders.loadFoods,
      upsert: AdminCrudLoaders.upsertFood,
      remove: AdminCrudLoaders.deleteFood,
      idKey: 'food_id',
      primaryField: 'food_name',
      secondaryField: 'calories_per_serving',
      extraFields: ['protein_g', 'carbs_g', 'fat_g'],
      fieldLabels: {
        'food_name': 'Tên món ăn',
        'calories_per_serving': 'Calo / 100g',
        'protein_g': 'Protein (g)',
        'carbs_g': 'Carbs (g)',
        'fat_g': 'Chất béo (g)',
      },
    );
  }
}
