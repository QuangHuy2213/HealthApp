import 'package:flutter/material.dart';

import 'admin_crud_shared.dart';

class AdminHealthContentScreen extends StatelessWidget {
  const AdminHealthContentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminSimpleCrudScreen(
      title: 'Cẩm nang sức khỏe',
      load: AdminCrudLoaders.loadArticles,
      upsert: AdminCrudLoaders.upsertArticle,
      remove: AdminCrudLoaders.deleteArticle,
      idKey: 'article_id',
      primaryField: 'title',
      secondaryField: 'summary',
      extraFields: ['content', 'category'],
      fieldLabels: {
        'title': 'Tiêu đề',
        'summary': 'Tóm tắt',
        'content': 'Nội dung',
        'category': 'Danh mục',
      },
    );
  }
}
