import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../database/database_helper.dart';

typedef AdminLoadFn = Future<List<Map<String, dynamic>>> Function();
typedef AdminUpsertFn =
    Future<int> Function(Map<String, dynamic> payload, int? id);
typedef AdminDeleteFn = Future<int> Function(int id);

class AdminSimpleCrudScreen extends StatefulWidget {
  final String title;
  final AdminLoadFn load;
  final AdminUpsertFn upsert;
  final AdminDeleteFn remove;
  final String idKey;
  final String primaryField;
  final String secondaryField;
  final List<String> extraFields;
  final bool hideDelete;
  final Map<String, String> fieldLabels;

  const AdminSimpleCrudScreen({
    super.key,
    required this.title,
    required this.load,
    required this.upsert,
    required this.remove,
    required this.idKey,
    required this.primaryField,
    required this.secondaryField,
    required this.extraFields,
    this.hideDelete = false,
    this.fieldLabels = const {},
  });

  @override
  State<AdminSimpleCrudScreen> createState() => _AdminSimpleCrudScreenState();
}

class _AdminSimpleCrudScreenState extends State<AdminSimpleCrudScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await widget.load();
    if (!mounted) return;
    setState(() {
      _items = data;
      _loading = false;
    });
  }

  Future<void> _openEditor([Map<String, dynamic>? current]) async {
    final fields = <String>[
      widget.primaryField,
      widget.secondaryField,
      ...widget.extraFields,
    ];
    final controllers = <String, TextEditingController>{
      for (final f in fields)
        f: TextEditingController(text: current?[f]?.toString() ?? ''),
    };

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          children: [
            // Header Handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7F7EE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      current == null ? Icons.add_task_rounded : Icons.edit_note_rounded,
                      color: const Color(0xFF0B7A4B),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      current == null ? 'Thêm mới ${widget.title}' : 'Chỉnh sửa thông tin',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () => Navigator.pop(context, false),
                    icon: const Icon(Icons.close_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.grey.shade100,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: fields.map((f) {
                    final label = widget.fieldLabels[f] ?? f.replaceAll('_', ' ').toUpperCase();
                    final isLong = f.contains('content') || f.contains('message') || f.contains('summary') || f.contains('description');
                    
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: controllers[f],
                            maxLines: isLong ? 5 : 1,
                            decoration: InputDecoration(
                              hintText: 'Nhập $label...',
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.all(16),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: Colors.grey.shade200),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: Colors.grey.shade200),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFF0B7A4B), width: 2),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      child: const Text('Hủy bỏ', style: TextStyle(color: Color(0xFF64748B))),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0B7A4B),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      child: Text(
                        current == null ? 'Tạo mới ngay' : 'Lưu thay đổi',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;
    final payload = <String, dynamic>{};
    for (final f in fields) {
      payload[f] = controllers[f]!.text.trim();
    }
    await widget.upsert(payload, current?[widget.idKey] as int?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF8FCFA),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Quản lý dữ liệu và theo dõi cập nhật gần đây.',
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Thêm mới'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0B7A4B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
                      itemCount: _items.length,
                      separatorBuilder: (_, i) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final item = _items[i];
                        final second =
                            item[widget.secondaryField]?.toString() ?? '';
                        String subtitle = second;
                        if (item['created_at'] != null) {
                          final d = DateTime.tryParse(
                            item['created_at'].toString(),
                          );
                          if (d != null) {
                            subtitle =
                                '$second\n${DateFormat('dd/MM/yyyy HH:mm').format(d)}';
                          }
                        }

                        return Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE6EFEA)),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 14,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            title: Text(
                              item[widget.primaryField]?.toString() ?? '',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              subtitle,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                            isThreeLine: true,
                            onTap: () => _openEditor(item),
                            trailing: widget.hideDelete
                                ? const Icon(Icons.chevron_right_rounded)
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Xóa',
                                        onPressed: () async {
                                          await widget.remove(
                                            item[widget.idKey] as int,
                                          );
                                          await _load();
                                        },
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: Colors.red,
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right_rounded),
                                    ],
                                  ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class AdminCrudLoaders {
  static Future<List<Map<String, dynamic>>> loadArticles() =>
      DatabaseHelper().getHealthArticles();
  static Future<int> upsertArticle(Map<String, dynamic> p, int? id) =>
      DatabaseHelper().upsertHealthArticle(p, articleId: id);
  static Future<int> deleteArticle(int id) =>
      DatabaseHelper().deleteHealthArticle(id);

  static Future<List<Map<String, dynamic>>> loadNotifications() =>
      DatabaseHelper().getSystemNotifications();
  static Future<int> upsertNotification(Map<String, dynamic> p, int? id) =>
      DatabaseHelper().createSystemNotification(p);
  static Future<int> noDelete(int id) async => 0;

  static Future<List<Map<String, dynamic>>> loadFoods() =>
      DatabaseHelper().getAllFoodsForAdmin();
  static Future<int> upsertFood(Map<String, dynamic> p, int? id) =>
      DatabaseHelper().upsertFoodForAdmin(_parseFood(p), foodId: id);
  static Future<int> deleteFood(int id) =>
      DatabaseHelper().deleteFoodForAdmin(id);

  static Future<List<Map<String, dynamic>>> loadMeds() =>
      DatabaseHelper().getMedicationDictionaryAdmin();
  static Future<int> upsertMed(Map<String, dynamic> p, int? id) =>
      DatabaseHelper().upsertMedicationDictionary(p, medId: id);
  static Future<int> deleteMed(int id) =>
      DatabaseHelper().deleteMedicationDictionaryItem(id);

  static Future<List<Map<String, dynamic>>> loadAlerts() =>
      DatabaseHelper().getMedicalAlerts();
  static Future<int> upsertAlert(Map<String, dynamic> p, int? id) =>
      DatabaseHelper().upsertMedicalAlert(p, alertId: id);
  static Future<int> deleteAlert(int id) =>
      DatabaseHelper().deleteMedicalAlert(id);

  static Map<String, dynamic> _parseFood(Map<String, dynamic> p) {
    num numVal(String key) => num.tryParse((p[key] ?? '').toString()) ?? 0;
    return {
      ...p,
      'calories_per_serving': numVal('calories_per_serving').toDouble(),
      'protein_g': numVal('protein_g').toDouble(),
      'carbs_g': numVal('carbs_g').toDouble(),
      'fat_g': numVal('fat_g').toDouble(),
    };
  }
}
