import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../widgets/community_post_card.dart';
import 'create_post_screen.dart';
import 'user_notifications_screen.dart';

class CommunityFeedScreen extends StatefulWidget {
  final int userId;
  final String userName;
  const CommunityFeedScreen({
    super.key,
    required this.userId,
    required this.userName,
  });

  @override
  State<CommunityFeedScreen> createState() => _CommunityFeedScreenState();
}

class _CommunityFeedScreenState extends State<CommunityFeedScreen> {
  List<Map<String, dynamic>> _posts = [];
  bool _loading = true;
  int _unreadNotifs = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await DatabaseHelper().getCommunityFeedPosts(
      userId: widget.userId,
    );
    final unread = await DatabaseHelper().getUserNotifications(
      userId: widget.userId,
      unreadOnly: true,
    );
    if (!mounted) return;
    setState(() {
      _posts = data;
      _loading = false;
      _unreadNotifs = unread.length;
    });
  }

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserNotificationsScreen(userId: widget.userId),
      ),
    );
    await _load();
  }

  Future<void> _openCreatePost() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CreatePostScreen(userId: widget.userId, userName: widget.userName),
      ),
    );
    if (created == true) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi bài viết, chờ admin phê duyệt')),
      );
      await _load();
    }
  }

  Future<void> _toggleLike(int postId) async {
    await DatabaseHelper().toggleCommunityPostLike(
      postId: postId,
      userId: widget.userId,
    );
    await _load();
  }

  Future<void> _openComments(Map<String, dynamic> post) async {
    final postId = (post['post_id'] as num).toInt();
    final controller = TextEditingController();
    final comments = await DatabaseHelper().getCommunityComments(postId);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: StatefulBuilder(
            builder: (context, setSheetState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Bình luận',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 220,
                    child: comments.isEmpty
                        ? const Center(child: Text('Chưa có bình luận'))
                        : ListView.builder(
                            itemCount: comments.length,
                            itemBuilder: (_, i) => ListTile(
                              dense: true,
                              title: Text(
                                comments[i]['author_name'] ?? 'Thành viên',
                              ),
                              subtitle: Text(comments[i]['comment'] ?? ''),
                            ),
                          ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          decoration: const InputDecoration(
                            hintText: 'Nhập bình luận...',
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () async {
                          final text = controller.text.trim();
                          if (text.isEmpty) return;
                          await DatabaseHelper().addCommunityComment(
                            postId: postId,
                            userId: widget.userId,
                            authorName: widget.userName,
                            comment: text,
                          );
                          final refreshed = await DatabaseHelper()
                              .getCommunityComments(postId);
                          setSheetState(() {
                            comments
                              ..clear()
                              ..addAll(refreshed);
                            controller.clear();
                          });
                          await _load();
                        },
                        icon: const Icon(Icons.send),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _sharePost(int postId) async {
    await DatabaseHelper().incrementCommunityShare(postId);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Đã ghi nhận chia sẻ')));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: const Text(
          'Cộng đồng',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1A1A1A),
          ),
        ),
        actions: [
          IconButton(
            onPressed: _openNotifications,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none_rounded, size: 28, color: Color(0xFF333333)),
                if (_unreadNotifs > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _posts.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 80),
                        Center(child: Text('Chưa có bài viết được duyệt')),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: _posts.length,
                      itemBuilder: (context, index) {
                        final post = _posts[index];
                        final postId = (post['post_id'] as num).toInt();
                        return CommunityPostCard(
                          post: post,
                          onLike: () => _toggleLike(postId),
                          onComment: () => _openComments(post),
                          onShare: () => _sharePost(postId),
                        );
                      },
                    ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreatePost,
        backgroundColor: const Color(0xFF2D7FF9),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
    );
  }
}
