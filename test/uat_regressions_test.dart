import 'dart:ui' as ui;

import 'package:da1/src/core/errors/failure.dart';
import 'package:da1/src/core/models/user.dart';
import 'package:da1/src/features/shared/auth/data/auth_repository_impl.dart';
import 'package:da1/src/features/shared/auth/data/datasources/auth_local_data_source.dart';
import 'package:da1/src/features/shared/auth/data/datasources/auth_remote_data_source.dart';
import 'package:da1/src/features/shared/auth/data/datasources/fitness_goal_remote_data_source.dart';
import 'package:da1/src/features/shared/auth/data/fitness_goal_repository.dart';
import 'package:da1/src/features/user/advisor/data/advisor_repository.dart';
import 'package:da1/src/features/user/advisor/domain/expert.dart';
import 'package:da1/src/features/user/advisor/presentation/booking_advisor_screen.dart';
import 'package:da1/src/features/user/chat/domain/user_chat_message.dart';
import 'package:da1/src/features/user/chat/presentation/widgets/message_bubble.dart';
import 'package:da1/src/features/user/community/presentation/community_screen.dart';
import 'package:da1/src/features/user/home/data/user_repository.dart';
import 'package:da1/src/features/user/home/presentation/widgets/custom_bottom_nav.dart';
import 'package:da1/src/features/user/profile/data/datasources/fitness_profile_remote_data_source.dart';
import 'package:da1/src/features/user/profile/data/fitness_profile_repository.dart';
import 'package:da1/src/features/user/profile/data/health_connect_repository.dart'
    as health;
import 'package:da1/src/features/user/profile/presentation/fitness_profile_screen.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

class _LocalAuth implements AuthLocalDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _BookingRecorder implements AdvisorRepository {
  String? bookedType;

  @override
  Future<bool> createBooking({
    required String expertId,
    required String callType,
    required String scheduledAt,
    required String clientNote,
  }) async {
    bookedType = callType;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UserProfile implements UserRepository {
  @override
  Future<Either<Failure, Map<String, dynamic>>> getUserProfile() async =>
      const Right({'data': <String, dynamic>{}});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _HealthStatus implements health.HealthConnectRepository {
  @override
  Future<Either<health.Failure, bool>> getConnectionStatus() async =>
      const Right(false);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Dio _intercept(Object? Function(RequestOptions) reply, {int status = 200}) =>
    Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final response = Response(
              requestOptions: options,
              statusCode: status,
              data: {
                'data': reply(options),
                'message': '',
                'statusCode': status,
              },
            );
            if (status >= 400) {
              handler.reject(
                DioException.badResponse(
                  statusCode: status,
                  requestOptions: options,
                  response: response,
                ),
              );
            } else {
              handler.resolve(response);
            }
          },
        ),
      );

void main() {
  test(
    'Bad credentials and server errors produce short sign-in messages',
    () async {
      for (final (status, message) in [
        (401, 'Incorrect email or password.'),
        (503, 'Unable to sign in. Please try again.'),
      ]) {
        final dio = _intercept((_) => null, status: status);
        final api = AuthRepositoryImpl(
          remoteDataSource: AuthRemoteDataSourceImpl(dio: dio),
          localDataSource: _LocalAuth(),
        );
        final result = await api.login(
          email: 'qa@example.test',
          password: 'wrong',
        );
        expect(
          result.fold((failure) => failure.message, (_) => 'unexpected login'),
          message,
        );
        dio.close();
      }
    },
  );

  testWidgets('Global Log Food sends one diary update only after saving', (
    tester,
  ) async {
    var refreshes = 0;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder:
              (_, _) => Scaffold(
                bottomNavigationBar: CustomBottomNav(
                  currentIndex: 0,
                  onTap: (_) {},
                  onMealSaved: () => refreshes++,
                ),
              ),
        ),
        GoRoute(
          path: '/foodSearch',
          builder:
              (context, _) => Scaffold(
                body: Column(
                  children: [
                    TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('Cancel logging'),
                    ),
                    TextButton(
                      onPressed:
                          () => context.pop({
                            'success': true,
                            'date': '04/12/2026',
                          }),
                      child: const Text('Save logging'),
                    ),
                  ],
                ),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    for (final action in ['Cancel logging', 'Save logging']) {
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log Food'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(refreshes, action == 'Save logging' ? 1 : 0);
    }
  });

  testWidgets(
    'Weight and calorie edits patch the current records and reload persisted values',
    (tester) async {
      num weight = 65;
      num target = 2000;
      final writes = <RequestOptions>[];
      final dio = _intercept((options) {
        if (options.method == 'PATCH') {
          writes.add(options);
          if (options.path == '/fitness-profiles/me') {
            weight = options.data['weight_kg'];
          }
          if (options.path == '/fitness-goals/current-goal-id') {
            target = options.data['target_kcal'];
          }
        }
        return options.path.startsWith('/fitness-profiles')
            ? {'weight_kg': weight, 'height_m': 1.7}
            : {
              'id': 'current-goal-id',
              'target_kcal': target,
              'goal_type': 'maintain',
            };
      });
      addTearDown(dio.close);
      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<FitnessProfileRepository>.value(
              value: FitnessProfileRepositoryImpl(
                remoteDataSource: FitnessProfileRemoteDataSourceImpl(dio: dio),
              ),
            ),
            RepositoryProvider<FitnessGoalRepository>.value(
              value: FitnessGoalRepositoryImpl(
                remoteDataSource: FitnessGoalRemoteDataSourceImpl(dio: dio),
              ),
            ),
            RepositoryProvider<UserRepository>.value(value: _UserProfile()),
            RepositoryProvider<health.HealthConnectRepository>.value(
              value: _HealthStatus(),
            ),
          ],
          child: ScreenUtilInit(
            builder: (_, child) => MaterialApp(home: child),
            child: const FitnessProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final (tooltip, value) in [
        ('Edit weight', '65.5'),
        ('Edit calorie target', '2050'),
      ]) {
        await tester.ensureVisible(find.byTooltip(tooltip));
        await tester.tap(find.byTooltip(tooltip));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), value);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
      }
      expect(writes.map((item) => item.path), [
        '/fitness-profiles/me',
        '/fitness-goals/current-goal-id',
      ]);
      expect(writes.map((item) => item.data), [
        {'weight_kg': 65.5},
        {'target_kcal': 2050},
      ]);
      expect(find.text('65.5 kg'), findsOneWidget);
      expect(find.textContaining('2050'), findsOneWidget);
    },
  );

  testWidgets(
    'A chat/audio expert can be booked with the mode the user selected',
    (tester) async {
      final repository = _BookingRecorder();
      final expert = Expert.fromJson({
        'id': 'fixture-expert',
        'expert_role': {'name': 'Nutrition', 'can_do_video': false},
      });
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder:
                (context, _) => Scaffold(
                  body: TextButton(
                    onPressed: () => context.push('/booking'),
                    child: const Text('Book expert'),
                  ),
                ),
          ),
          GoRoute(
            path: '/booking',
            builder:
                (_, _) => AdvisorBookingScreen(
                  expert: expert,
                  repository: repository,
                ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.tap(find.text('Book expert'));
      await tester.pumpAndSettle();
      expect(find.text('Video'), findsNothing);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Chat'))
            .selected,
        isTrue,
      );
      await tester.tap(find.text('Audio'));
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      await tester.ensureVisible(
        find.text(DateFormat('EEE').format(tomorrow)).first,
      );
      await tester.tap(find.text(DateFormat('EEE').format(tomorrow)).first);
      await tester.pumpAndSettle();
      final timeLabel = const TimeOfDay(
        hour: 9,
        minute: 0,
      ).format(tester.element(find.byType(AdvisorBookingScreen)));
      await tester.ensureVisible(find.text(timeLabel));
      await tester.tap(find.text(timeLabel));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Book Appointment'));
      await tester.pumpAndSettle();
      expect(repository.bookedType, 'audio');
      expect(find.text('Book expert'), findsOneWidget);
    },
  );

  testWidgets('A UTC chat timestamp is rendered using device local time', (
    tester,
  ) async {
    final sentAt = DateTime.now().toUtc();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MessageBubble(
            message: UserChatMessage(
              id: 'message',
              content: 'Test',
              messageType: MessageType.text,
              createdAt: sentAt,
              user: const User(id: 'qa', email: 'qa@example.test'),
              chatSessionId: 'chat',
            ),
            isOwnMessage: true,
          ),
        ),
      ),
    );
    expect(find.text(DateFormat.jm().format(sentAt.toLocal())), findsOneWidget);
  });

  testWidgets(
    'Community deletes only confirmed posts by the signed-in author',
    (tester) async {
      final requests = <String>[];
      final picture = ui.PictureRecorder();
      ui.Canvas(picture).drawColor(Colors.grey, ui.BlendMode.src);
      final avatar = picture.endRecording().toImageSync(1, 1);
      addTearDown(avatar.dispose);
      for (final id in ['mine', 'other']) {
        final provider = NetworkImage('https://i.pravatar.cc/150?u=$id');
        PaintingBinding.instance.imageCache.putIfAbsent(
          provider,
          () => OneFrameImageStreamCompleter(
            Future.value(ImageInfo(image: avatar.clone())),
          ),
        );
      }
      final records = <Map<String, dynamic>>[
        for (final id in ['mine', 'other'])
          {
            'id': id,
            'content': 'Post $id',
            'attach_type': 'none',
            'is_approved': true,
            'created_at': '2026-01-01T00:00:00Z',
            'user': {
              'id': id,
              'username': id,
              'email': 'qa@example.test',
              'created_at': '2026-01-01T00:00:00Z',
            },
          },
      ];
      final comments = <Map<String, dynamic>>[
        for (final post in records)
          {...post, 'content': 'Comment ${post['id']}'},
      ];
      final dio = _intercept((options) {
        if (options.method == 'DELETE') {
          requests.add(options.path);
          if (options.path.endsWith('/comments/mine')) {
            comments.removeWhere((comment) => comment['id'] == 'mine');
          } else {
            records.removeWhere((post) => post['id'] == 'mine');
          }
        }
        return switch (options.path) {
          '/users/me' => {
            'id': 'mine',
            'username': 'mine',
            'email': 'qa@example.test',
          },
          '/posts/mine/comments' => comments,
          _ => records,
        };
      });
      addTearDown(dio.close);
      await tester.pumpWidget(
        MaterialApp(home: CommunityScreen(apiClient: dio)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.more_horiz).last);
      await tester.pumpAndSettle();
      expect(find.text('Report Post'), findsOneWidget);
      expect(find.text('Delete Post'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.chat_bubble_outline).first);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Delete comment'), findsOneWidget);
      await tester.tap(find.byTooltip('Delete comment'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(requests, ['/posts/mine/comments/mine']);
      expect(find.text('Comment mine'), findsNothing);
      expect(find.text('Comment other'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close).last);
      await tester.pumpAndSettle();
      requests.clear();

      for (final action in ['Cancel', 'Delete']) {
        await tester.tap(find.byIcon(Icons.more_horiz).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete Post'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(TextButton, action).evaluate().isNotEmpty
              ? find.widgetWithText(TextButton, action)
              : find.widgetWithText(FilledButton, action),
        );
        await tester.pumpAndSettle();
        expect(requests, action == 'Cancel' ? isEmpty : ['/posts/mine']);
      }
      expect(find.text('Post mine'), findsNothing);
      expect(find.text('Post other'), findsOneWidget);
    },
  );
}
