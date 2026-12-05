import 'dart:async';

import 'package:da1/src/core/bloc/auth/auth_bloc.dart';
import 'package:da1/src/core/bloc/auth/auth_state.dart';
import 'package:da1/src/core/models/user.dart';
import 'package:da1/src/features/shared/auth/data/auth_repository.dart';
import 'package:da1/src/features/shared/auth/data/datasources/fitness_goal_remote_data_source.dart';
import 'package:da1/src/features/shared/auth/data/fitness_goal_repository.dart';
import 'package:da1/src/features/user/home/data/activity_record_repository.dart';
import 'package:da1/src/features/user/home/data/challenge_repository.dart';
import 'package:da1/src/features/user/home/data/daily_log_repository.dart';
import 'package:da1/src/features/user/home/data/daily_meal_repository.dart';
import 'package:da1/src/features/user/home/data/datasources/activity_record_remote_data_source.dart';
import 'package:da1/src/features/user/home/data/datasources/challenge_remote_data_source.dart';
import 'package:da1/src/features/user/home/data/datasources/daily_log_remote_data_source.dart';
import 'package:da1/src/features/user/home/data/datasources/daily_meal_remote_data_source.dart';
import 'package:da1/src/features/user/home/data/datasources/diet_type_remote_data_source.dart';
import 'package:da1/src/features/user/home/data/datasources/meal_remote_data_source.dart';
import 'package:da1/src/features/user/home/data/datasources/medal_remote_data_source.dart';
import 'package:da1/src/features/user/home/data/diet_type_repository.dart';
import 'package:da1/src/features/user/home/data/meal_repository.dart';
import 'package:da1/src/features/user/home/data/medal_repository.dart';
import 'package:da1/src/features/user/home/presentation/diet/food_search_screen.dart';
import 'package:da1/src/features/user/home/presentation/home_screen.dart';
import 'package:da1/src/features/user/home/presentation/widgets/charts/kcal_circular_progress.dart';
import 'package:da1/src/features/user/home/presentation/widgets/diary_amount_dialog.dart';
import 'package:da1/src/features/user/home/presentation/widgets/meal_diary_card.dart';
import 'package:da1/src/features/user/notifications/data/datasources/notification_remote_data_source.dart';
import 'package:da1/src/features/user/notifications/data/notification_repository.dart';
import 'package:da1/src/features/user/profile/data/datasources/fitness_profile_remote_data_source.dart';
import 'package:da1/src/features/user/profile/data/fitness_profile_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

class _UnusedAuthRepository implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SignedInAuthBloc extends AuthBloc {
  _SignedInAuthBloc() : super(authRepository: _UnusedAuthRepository()) {
    emit(const Authenticated(User(id: 'test-user', email: 'qa@example.test')));
  }
}

void main() {
  test(
    'Food search starts both requests and preserves the food type',
    () async {
      final requests = <String>[];
      final bothStarted = Completer<void>();
      final dio =
          Dio()
            ..interceptors.add(
              InterceptorsWrapper(
                onRequest: (options, handler) async {
                  requests.add(options.path);
                  if (requests.length == 2) bothStarted.complete();
                  await bothStarted.future.timeout(const Duration(seconds: 2));
                  final isMeal = options.path == '/meals/search';
                  handler.resolve(
                    Response(
                      requestOptions: options,
                      statusCode: 200,
                      data: {
                        'data': {
                          'data': [
                            {'id': isMeal ? 'meal' : 'ingredient'},
                          ],
                        },
                      },
                    ),
                  );
                },
              ),
            );
      addTearDown(dio.close);
      final repository = MealRepositoryImpl(
        remoteDataSource: MealRemoteDataSourceImpl(dio: dio),
      );

      final result = await repository.searchFoods('edamame');

      expect(
        requests,
        unorderedEquals(['/meals/search', '/ingredients/search']),
      );
      expect(result.fold((error) => error.message, (foods) => foods), [
        {'id': 'meal', '_isMeal': true},
        {'id': 'ingredient', '_isMeal': false},
      ]);
    },
  );

  testWidgets('Manual search can find and log Edamame as an ingredient', (
    tester,
  ) async {
    final requests = <RequestOptions>[];
    final dio =
        Dio()
          ..interceptors.add(
            InterceptorsWrapper(
              onRequest: (options, handler) {
                requests.add(options);
                handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: options.method == 'POST' ? 201 : 200,
                    data: {
                      'data': switch (options.path) {
                        '/ingredients/search' => {
                          'data': [
                            {
                              'id': 'edamame',
                              'name': 'Edamame, Frz',
                              'kcal_per_100gr': 121,
                            },
                          ],
                        },
                        '/daily-ingres' => {'id': 'logged-ingredient'},
                        _ => {'data': <Map<String, dynamic>>[]},
                      },
                    },
                  ),
                );
              },
            ),
          );
    addTearDown(dio.close);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<MealRepository>.value(
            value: MealRepositoryImpl(
              remoteDataSource: MealRemoteDataSourceImpl(dio: dio),
            ),
          ),
          RepositoryProvider<DailyMealRepository>.value(
            value: DailyMealRepositoryImpl(
              remoteDataSource: DailyMealRemoteDataSourceImpl(dio: dio),
            ),
          ),
        ],
        child: ScreenUtilInit(
          builder: (_, child) => MaterialApp(home: child),
          child: const FoodSearchScreen(
            initialMealType: 'Lunch',
            selectedDate: '04/12/2026',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Edamame');
    await tester.pumpAndSettle();
    expect(find.text('Ingredient · per 100 g'), findsOneWidget);
    await tester.tap(find.text('Edamame, Frz'));
    await tester.pumpAndSettle();
    expect(
      requests.where((request) => request.path.startsWith('/daily-')),
      isEmpty,
    );
    await tester.tap(find.text('Add to Lunch'));
    await tester.pumpAndSettle();

    final entry = requests.singleWhere(
      (request) => request.path.startsWith('/daily-'),
    );
    expect(entry.method, 'POST');
    expect(entry.path, '/daily-ingres');
    expect(entry.data, {
      'ingredient_id': 'edamame',
      'meal_type': 'lunch',
      'quantity_kg': 0.1,
      'logged_at': '04/12/2026',
    });
  });

  testWidgets('Home waits for authentication before loading protected data', (
    tester,
  ) async {
    final auth = AuthBloc(authRepository: _UnusedAuthRepository());
    addTearDown(auth.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: auth,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Pulling down reloads Home totals and activities for the same date',
    (tester) async {
      dotenv.loadFromString(envString: 'BACKEND_API_URL=http://localhost');
      addTearDown(dotenv.clean);
      final auth = _SignedInAuthBloc();
      addTearDown(auth.close);
      final dayRequests = <String>[];
      final refreshedActivities = Completer<void>();
      int consumed = 0;
      final dio =
          Dio()
            ..interceptors.add(
              InterceptorsWrapper(
                onRequest: (options, handler) async {
                  final path = options.path;
                  Object? data;
                  if (path.startsWith('/daily-logs/date/')) {
                    dayRequests.add(path);
                    data = {'id': 'test-day', 'total_kcal_eaten': consumed};
                  } else if (path == '/activity-records/daily-logs/test-day') {
                    if (consumed > 0) await refreshedActivities.future;
                    data = [
                      if (consumed > 0)
                        {
                          'activity': {'name': 'Refreshed walking'},
                          'duration_minutes': 20,
                        },
                    ];
                  } else {
                    data = switch (path) {
                      '/notifications' ||
                      '/diet-types' ||
                      '/medals/with-progress' => {
                        'data': <Map<String, dynamic>>[],
                      },
                      '/fitness-profiles/me' => {'tdee_kcal': 2000},
                      '/fitness-goals/current' => {'target_kcal': 1800},
                      _ => <dynamic>[],
                    };
                  }
                  handler.resolve(
                    Response(
                      requestOptions: options,
                      statusCode: 200,
                      data: {'data': data},
                    ),
                  );
                },
              ),
            );
      addTearDown(dio.close);
      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<DailyLogRepository>.value(
              value: DailyLogRepositoryImpl(
                remoteDataSource: DailyLogRemoteDataSourceImpl(dio: dio),
              ),
            ),
            RepositoryProvider<ActivityRecordRepository>.value(
              value: ActivityRecordRepositoryImpl(
                remoteDataSource: ActivityRecordRemoteDataSourceImpl(dio: dio),
              ),
            ),
            RepositoryProvider<ChallengeRepository>.value(
              value: ChallengeRepositoryImpl(
                remoteDataSource: ChallengeRemoteDataSourceImpl(dio: dio),
              ),
            ),
            RepositoryProvider<MedalRepository>.value(
              value: MedalRepositoryImpl(
                remoteDataSource: MedalRemoteDataSourceImpl(dio: dio),
              ),
            ),
            RepositoryProvider<DietTypeRepository>.value(
              value: DietTypeRepositoryImpl(
                remoteDataSource: DietTypeRemoteDataSourceImpl(dio: dio),
              ),
            ),
            RepositoryProvider<NotificationRepository>.value(
              value: NotificationRepositoryImpl(
                remoteDataSource: NotificationRemoteDataSourceImpl(dio: dio),
              ),
            ),
            RepositoryProvider<FitnessGoalRepository>.value(
              value: FitnessGoalRepositoryImpl(
                remoteDataSource: FitnessGoalRemoteDataSourceImpl(dio: dio),
              ),
            ),
            RepositoryProvider<FitnessProfileRepository>.value(
              value: FitnessProfileRepositoryImpl(
                remoteDataSource: FitnessProfileRemoteDataSourceImpl(dio: dio),
              ),
            ),
          ],
          child: BlocProvider<AuthBloc>.value(
            value: auth,
            child: ScreenUtilInit(
              builder: (_, child) => MaterialApp(home: child),
              child: const HomeScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final calories = find.byType(KcalCircularProgressCard);
      expect(tester.widget<KcalCircularProgressCard>(calories).consumed, 0);
      final date = dayRequests.single;

      consumed = 120;
      final refresh = find.byType(RefreshIndicator);
      await tester.timedDragFrom(
        const Offset(40, 30),
        const Offset(0, 450),
        const Duration(milliseconds: 500),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 50));
      expect(dayRequests, [date, date]);
      expect(
        find.descendant(
          of: refresh,
          matching: find.byType(RefreshProgressIndicator),
        ),
        findsOneWidget,
      );

      refreshedActivities.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(find.byType(RefreshProgressIndicator), findsNothing);
      expect(tester.widget<KcalCircularProgressCard>(calories).consumed, 120);
      expect(find.text('Refreshed walking'), findsOneWidget);
    },
  );

  for (final isIngredient in [false, true]) {
    final kind = isIngredient ? 'Ingredient' : 'Meal';
    final endpoint = isIngredient ? '/daily-ingres' : '/daily-meals';
    testWidgets(
      '$kind menu saves a 1 g edit and refreshes after edit or delete',
      (tester) async {
        AndroidFlutterLocalNotificationsPlugin.registerWith();
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        const notifications = MethodChannel(
          'dexterous.com/flutter/local_notifications',
        );
        const permissions = MethodChannel(
          'flutter.baseflow.com/permissions/methods',
        );
        messenger.setMockMethodCallHandler(notifications, (_) async => true);
        messenger.setMockMethodCallHandler(permissions, (_) async => 1);
        addTearDown(() {
          messenger.setMockMethodCallHandler(notifications, null);
          messenger.setMockMethodCallHandler(permissions, null);
        });

        final meal = <String, dynamic>{
          'id': 'logged-meal',
          'meal_type': 'lunch',
          'quantity_kg': 0.1,
          'total_kcal': 200,
          'meal': {'name': isIngredient ? 'Edamame' : 'Rice'},
          if (isIngredient) '_isMeal': false,
        };
        final requests = <RequestOptions>[];
        final dio =
            Dio()
              ..interceptors.add(
                InterceptorsWrapper(
                  onRequest: (options, handler) {
                    requests.add(options);
                    handler.resolve(
                      Response(
                        requestOptions: options,
                        statusCode: 200,
                        data: {
                          'data':
                              isIngredient
                                  ? {
                                    'id': 'logged-meal',
                                    'meal_type': 'lunch',
                                    'quantity_kg': 0.101,
                                    'total_kcal': 202,
                                    'ingredient': {'name': 'Edamame'},
                                  }
                                  : meal,
                        },
                      ),
                    );
                  },
                ),
              );
        addTearDown(dio.close);
        int refreshes = 0;
        await tester.pumpWidget(
          RepositoryProvider<DailyMealRepository>.value(
            value: DailyMealRepositoryImpl(
              remoteDataSource: DailyMealRemoteDataSourceImpl(dio: dio),
            ),
            child: ScreenUtilInit(
              builder: (_, child) => MaterialApp(home: Scaffold(body: child)),
              child: MealDiaryCard(
                dailyMeals: [meal],
                onMealsChanged: () async {
                  refreshes++;
                },
              ),
            ),
          ),
        );

        Future<void> tap(Finder finder) async {
          await tester.tap(finder.hitTestable());
          // MealDiaryCard animates continuously when the detail route is closed.
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          await tester.pump();
        }

        await tap(find.text('Manage Logged Meals'));
        final options = find.byTooltip('$kind options');
        await tap(options);
        await tap(find.text('Edit Portion'));
        await tester.enterText(find.byType(TextFormField), 'Infinity');
        await tap(find.text('Save'));
        expect(find.text('Enter a positive amount.'), findsOneWidget);
        expect(requests, isEmpty);

        await tester.enterText(find.byType(TextFormField), '101');
        await tap(find.text('Save'));
        expect(requests.single.method, 'PATCH');
        expect(requests.single.path, '$endpoint/logged-meal');
        expect(requests.single.data, {'quantity_kg': 0.101});
        expect(refreshes, 1);

        await tap(find.text('Manage Logged Meals'));
        await tap(options);
        await tap(find.text('Delete $kind'));
        await tap(find.text('Cancel'));
        expect(requests, hasLength(1));

        await tap(options);
        await tap(find.text('Delete $kind'));
        await tap(find.text('Delete'));
        expect(requests, hasLength(2));
        expect(requests.last.method, 'DELETE');
        expect(requests.last.path, '$endpoint/logged-meal');
        expect(refreshes, 2);
      },
    );
  }

  testWidgets('Activity duration requires a positive whole minute', (
    tester,
  ) async {
    num? duration;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder:
                (context) => TextButton(
                  onPressed: () async {
                    duration = await showDiaryAmountDialog(
                      context: context,
                      title: 'Edit Walking',
                      label: 'Duration',
                      unit: 'min',
                      currentValue: 15,
                      wholeNumber: true,
                    );
                  },
                  child: const Text('Edit Duration'),
                ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit Duration'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '1.5');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a positive whole number.'), findsOneWidget);
    expect(duration, isNull);

    await tester.enterText(find.byType(TextFormField), '20');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(duration, 20);
  });
}
