import 'package:da1/src/config/api_config.dart';
import 'package:da1/src/config/theme/app_colors.dart';
import 'package:da1/src/features/shared/auth/data/datasources/auth_remote_data_source.dart';
import 'package:da1/src/features/user/community/data/datasources/post_remote_data_source.dart';
import 'package:da1/src/features/user/community/data/post_model.dart';
import 'package:da1/src/core/models/user_model.dart';
import 'package:da1/src/features/user/chat/presentation/chat_list_screen.dart';
import 'package:da1/src/features/user/community/presentation/widgets/comments_bottom_sheet.dart';
import 'package:da1/src/features/user/community/presentation/widgets/create_post_bottom_sheet.dart';
import 'package:da1/src/features/user/community/presentation/widgets/post_card.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key, this.apiClient});

  final Dio? apiClient;

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  PostRemoteDataSource? _postDataSource;
  final _storage = const FlutterSecureStorage();
  final _scrollController = ScrollController();

  List<PostModel> _allPosts = [];
  bool _isLoadingMore = false;
  bool _isLoading = true;
  String? _errorMessage;

  int _currentPage = 1;
  final int _limit = 10;
  bool _hasMoreData = true;
  int _feedRequest = 0;

  UserModel? _currentUser;
  Dio? _dio;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _initializeDataSource();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _initializeDataSource() async {
    if (widget.apiClient case final client?) {
      await _connect(client);
      return;
    }
    final token = await _storage.read(key: 'auth_token');
    if (!mounted) return;

    if (token == null || token.isEmpty) {
      setState(() {
        _errorMessage = 'No authentication token found. Please login first.';
        _isLoading = false;
      });
      return;
    }

    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 3),
      ),
    );

    // Add authorization interceptor
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers['Authorization'] = 'Bearer $token';
          return handler.next(options);
        },
        onError: (error, handler) {
          if (error.response?.statusCode == 401) {}
          return handler.next(error);
        },
        onResponse: (response, handler) {
          return handler.next(response);
        },
      ),
    );

    await _connect(dio);
  }

  Future<void> _connect(Dio dio) async {
    _postDataSource = PostRemoteDataSourceImpl(dio: dio);
    _dio = dio;

    // Load current user
    _loadCurrentUser();

    await _loadPosts();
  }

  Future<void> _loadCurrentUser() async {
    if (_dio == null) return;

    try {
      final authDataSource = AuthRemoteDataSourceImpl(dio: _dio!);
      final user = await authDataSource.getCurrentUser();
      if (!mounted) return;
      setState(() {
        _currentUser = user;
      });
    } catch (e) {
      // Silent fail - user will see default avatar/name in create post
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadPosts({bool isRefresh = false}) async {
    final request = ++_feedRequest;
    if (_postDataSource == null) {
      setState(() {
        _errorMessage = 'Data source not initialized. Please login first.';
        _isLoading = false;
      });
      return;
    }

    try {
      if (isRefresh) {
        setState(() {
          _currentPage = 1;
          _hasMoreData = true;
          _isLoading = true;
          _isLoadingMore = false;
          _errorMessage = null;
        });
      } else {
        setState(() {
          _isLoading = true;
          _errorMessage = null;
        });
      }

      final response = await _postDataSource!.getPosts(
        page: _currentPage,
        limit: _limit,
      );
      if (!mounted || request != _feedRequest) return;

      setState(() {
        if (isRefresh) {
          _allPosts = response.data;
        } else {
          _allPosts.addAll(response.data);
        }
        _hasMoreData = response.data.length >= _limit;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || request != _feedRequest) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _onRefresh() async {
    await _loadPosts(isRefresh: true);
  }

  Future<void> _loadMore() async {
    if (_isLoading ||
        _isLoadingMore ||
        !_hasMoreData ||
        _postDataSource == null) {
      return;
    }
    final request = _feedRequest;

    setState(() => _isLoadingMore = true);

    try {
      _currentPage++;
      final response = await _postDataSource!.getPosts(
        page: _currentPage,
        limit: _limit,
      );
      if (!mounted || request != _feedRequest) return;

      setState(() {
        _allPosts.addAll(response.data);
        _hasMoreData = response.data.length >= _limit;
        _isLoadingMore = false;
      });
    } catch (e) {
      if (!mounted || request != _feedRequest) return;
      setState(() {
        _currentPage--;
        _isLoadingMore = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load more posts: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Community',
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () {}),
          IconButton(
            icon: const Icon(
              LucideIcons.messageCircle,
              color: AppColors.primary,
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ChatListScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(
              Icons.add_circle_outline,
              color: AppColors.primary,
            ),
            onPressed:
                () => CreatePostBottomSheet.show(
                  context,
                  _currentUser,
                  onPostCreated: () => _loadPosts(isRefresh: true),
                ),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFFA9500)),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 60),
            const SizedBox(height: 16),
            Text(
              'Failed to load posts',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600]),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadPosts,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_allPosts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.post_add, color: Colors.grey[400], size: 80),
            const SizedBox(height: 16),
            Text(
              'No posts yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Be the first to share something!',
              style: TextStyle(color: Colors.grey[500]),
            ),
          ],
        ),
      );
    }

    return _buildPostList(_allPosts);
  }

  Widget _buildPostList(List<PostModel> posts) {
    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: AppColors.primary,
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: posts.length + (_isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == posts.length) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            );
          }

          final post = posts[index];
          return PostCard(
            avatarUrl: post.user.getAvatarUrl(),
            name: post.user.getDisplayName(),
            timeAgo: post.getTimeAgo(),
            postText: post.content,
            imageUrl: null,
            hashtags: post.getHashtags(),
            likes: post.likeCount,
            isLiked: post.isLikedByUser,
            onMorePressed: () => _showPostOptions(context, post),
            onLikePressed: () => _handleLike(post),
            onCommentPressed: () => _showComments(context, post),
            userId: post.user.id,
            onUserTap: () => _navigateToUserProfile(post.user),
            attachType: post.attachType,
            attachMeal: post.attachMeal,
            attachChallenge: post.attachChallenge,
            attachMedal: post.attachMedal,
            attachIngredient: post.attachIngredient,
          );
        },
      ),
    );
  }

  void _showComments(BuildContext context, PostModel post) {
    final source = _postDataSource;
    if (source == null) return;
    CommentsBottomSheet.show(
      context,
      post,
      source: source,
      currentUserId: _currentUser?.id,
    );
  }

  void _navigateToUserProfile(UserInfo user) {
    context.push('/personal-profile/${user.id}', extra: user);
  }

  void _showPostOptions(BuildContext context, PostModel post) {
    final isAuthor = _currentUser?.id == post.user.id;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (context) => Container(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_currentUser != null)
                  ListTile(
                    leading: Icon(
                      isAuthor ? Icons.delete_outline : Icons.flag_outlined,
                      color: Colors.red,
                    ),
                    title: Text(
                      isAuthor ? 'Delete Post' : 'Report Post',
                      style: const TextStyle(color: Colors.red),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      if (isAuthor) {
                        _deletePost(post);
                      } else {
                        _reportPost(post);
                      }
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.cancel_outlined),
                  title: const Text('Cancel'),
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
    );
  }

  Future<void> _deletePost(PostModel post) async {
    final source = _postDataSource;
    if (source == null || _currentUser?.id != post.user.id) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Delete post?'),
            content: const Text(
              'This post will be removed from the community feed.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Delete'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await source.deletePost(post.id);
      if (mounted) await _loadPosts(isRefresh: true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not delete the post. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> _reportPost(PostModel post) async {
    if (_postDataSource == null) return;

    bool isDialogShowing = false;

    try {
      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder:
            (dialogContext) => const Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            ),
      );
      isDialogShowing = true;

      await _postDataSource!.reportPost(post.id);

      // Close loading dialog
      if (isDialogShowing && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        isDialogShowing = false;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Post reported successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      // Close loading dialog
      if (isDialogShowing && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        isDialogShowing = false;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleLike(PostModel post) async {
    if (_postDataSource == null) return;

    final isCurrentlyLiked = post.isLikedByUser;

    try {
      // Optimistically update UI
      setState(() {
        final index = _allPosts.indexWhere((p) => p.id == post.id);
        if (index != -1) {
          _allPosts[index] = PostModel(
            id: post.id,
            content: post.content,
            attachType: post.attachType,
            isApproved: post.isApproved,
            createdAt: post.createdAt,
            deletedAt: post.deletedAt,
            user: post.user,
            likeCount:
                isCurrentlyLiked ? post.likeCount - 1 : post.likeCount + 1,
            isLikedByUser: !isCurrentlyLiked,
            attachMeal: post.attachMeal,
            attachChallenge: post.attachChallenge,
            attachMedal: post.attachMedal,
            attachIngredient: post.attachIngredient,
          );
        }
      });

      // Call appropriate API
      if (isCurrentlyLiked) {
        await _postDataSource!.unlikePost(post.id);
      } else {
        await _postDataSource!.likePost(post.id);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isCurrentlyLiked
                  ? 'Post unliked successfully'
                  : 'Post liked successfully',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      // Revert optimistic update on error
      setState(() {
        final index = _allPosts.indexWhere((p) => p.id == post.id);
        if (index != -1) {
          _allPosts[index] = PostModel(
            id: post.id,
            content: post.content,
            attachType: post.attachType,
            isApproved: post.isApproved,
            createdAt: post.createdAt,
            deletedAt: post.deletedAt,
            user: post.user,
            likeCount: post.likeCount,
            isLikedByUser: isCurrentlyLiked,
            attachMeal: post.attachMeal,
            attachChallenge: post.attachChallenge,
            attachMedal: post.attachMedal,
            attachIngredient: post.attachIngredient,
          );
        }
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
