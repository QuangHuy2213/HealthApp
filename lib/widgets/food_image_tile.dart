import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Hiển thị ảnh món: URL http(s), hoặc đường dẫn file (crawl lưu local).
class FoodImageTile extends StatelessWidget {
  final String? imageUrl;
  final double size;
  final BorderRadius? borderRadius;

  const FoodImageTile({
    super.key,
    required this.imageUrl,
    this.size = 48,
    this.borderRadius,
  });

  static const String _defaultNetwork = 'https://cdn-icons-png.flaticon.com/512/3480/3480467.png';

  Widget _placeholder() {
    final r = borderRadius ?? BorderRadius.circular(8);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: r,
      ),
      child: Icon(Icons.restaurant, color: Colors.grey.shade600, size: size * 0.45),
    );
  }

  @override
  Widget build(BuildContext context) {
    var raw = imageUrl?.trim();
    if (raw == null || raw.isEmpty) {
      raw = _defaultNetwork;
    }

    final lower = raw.toLowerCase();
    final br = borderRadius ?? BorderRadius.circular(8);

    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return ClipRRect(
        borderRadius: br,
        child: Image.network(
          raw,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _placeholder(),
        ),
      );
    }

    if (!kIsWeb) {
      try {
        var path = raw;
        if (lower.startsWith('file://')) {
          path = Uri.parse(raw).toFilePath(windows: Platform.isWindows);
        }
        final file = File(path);
        if (file.existsSync()) {
          return ClipRRect(
            borderRadius: br,
            child: Image.file(
              file,
              width: size,
              height: size,
              fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => _placeholder(),
            ),
          );
        }
      } catch (_) {}
    }

    return _placeholder();
  }
}
