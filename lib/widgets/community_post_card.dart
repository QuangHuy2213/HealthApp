import 'package:flutter/material.dart';
import 'dart:io';

class CommunityPostCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final bool adminMode;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onDelete;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onShare;

  const CommunityPostCard({
    super.key,
    required this.post,
    this.adminMode = false,
    this.onApprove,
    this.onReject,
    this.onDelete,
    this.onLike,
    this.onComment,
    this.onShare,
  });

  String _timeAgo(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return 'Vừa xong';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
    if (diff.inDays < 1) return '${diff.inHours} giờ trước';
    return '${diff.inDays} ngày trước';
  }

  @override
  Widget build(BuildContext context) {
    final author = (post['author_name'] ?? 'Thành viên').toString();
    final category = (post['category'] ?? 'Hỏi đáp').toString();
    final content = (post['content'] ?? '').toString();
    final imageUrl = post['image_url']?.toString();
    final createdAt = (post['created_at'] ?? DateTime.now().toIso8601String())
        .toString();
    final isLiked = (post['is_liked'] as num?)?.toInt() == 1;
    final likes = (post['likes_count'] as num?)?.toInt() ?? 0;
    final comments = (post['comments_count'] as num?)?.toInt() ?? 0;
    final shares = (post['shares_count'] as num?)?.toInt() ?? 0;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      color: const Color(0xFFF1F8F1), // Màu nền xanh nhạt theo Hình 1
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  radius: 20,
                  backgroundColor: Color(0xFFE8EEF5),
                  child: Icon(Icons.person, size: 24, color: Color(0xFF708090)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        author,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                      Text(
                        '${_timeAgo(createdAt)} • $category',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                if (adminMode && onDelete != null)
                  IconButton(
                    tooltip: 'Xóa bài',
                    onPressed: onDelete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.red,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              content,
              style: const TextStyle(
                fontSize: 15,
                height: 1.4,
                color: Color(0xFF333333),
              ),
            ),
            if (imageUrl != null && imageUrl.isNotEmpty) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: 200,
                    maxHeight: 400,
                  ),
                  width: double.infinity,
                  color: Colors.white.withOpacity(0.5),
                  child: imageUrl.startsWith('http')
                      ? Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) =>
                              const Center(
                                child: Icon(Icons.image_not_supported_outlined),
                              ),
                        )
                      : Image.file(
                          File(imageUrl),
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) =>
                              const Center(
                                child: Icon(Icons.image_not_supported_outlined),
                              ),
                        ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            adminMode
                ? ((onApprove != null || onReject != null)
                      ? _adminActions()
                      : const SizedBox.shrink())
                : _userActions(isLiked, likes, comments, shares),
          ],
        ),
      ),
    );
  }

  Widget _adminActions() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onApprove,
            icon: const Icon(
              Icons.check_circle_outline,
              color: Color(0xFF1DA35D),
            ),
            label: const Text(
              'Duyệt',
              style: TextStyle(color: Color(0xFF1DA35D)),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFB9E8CC)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onReject,
            icon: const Icon(Icons.close, color: Color(0xFFE25151)),
            label: const Text(
              'Từ chối',
              style: TextStyle(color: Color(0xFFE25151)),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFF5C0C0)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _userActions(bool isLiked, int likes, int comments, int shares) {
    const actionColor = Color(0xFF00C47E);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildActionButton(
              onPressed: onLike,
              icon: isLiked ? Icons.favorite : Icons.favorite_border,
              label: 'Thích ($likes)',
              color: isLiked ? Colors.red : actionColor,
            ),
            _buildActionButton(
              onPressed: onComment,
              icon: Icons.mode_comment_outlined,
              label: 'Bình luận ($comments)',
              color: actionColor,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Center(
          child: _buildActionButton(
            onPressed: onShare,
            icon: Icons.share_outlined,
            label: 'Chia sẻ ($shares)',
            color: actionColor,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required VoidCallback? onPressed,
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 20, color: color),
      label: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w500),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}
