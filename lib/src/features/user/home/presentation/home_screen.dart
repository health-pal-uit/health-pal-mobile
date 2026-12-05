import 'package:da1/src/config/theme/app_colors.dart';
import 'package:da1/src/config/theme/typography.dart';
import 'package:da1/src/core/services/local_notification_service.dart';
import 'package:da1/src/features/shared/auth/data/fitness_goal_repository.dart';
import 'package:da1/src/features/user/home/data/activity_record_repository.dart';
import 'package:da1/src/features/user/home/data/challenge_repository.dart';
import 'package:da1/src/features/user/home/data/daily_log_repository.dart';
import 'package:da1/src/features/user/home/data/diet_type_repository.dart';
import 'package:da1/src/features/user/home/data/medal_repository.dart';
import 'package:da1/src/features/user/home/presentation/widgets/charts/kcal_circular_progress.dart';
import 'package:da1/src/features/user/home/presentation/widgets/workout_card.dart';
import 'package:da1/src/features/user/home/presentation/widgets/meal_diary_card.dart';
import 'package:da1/src/features/user/home/presentation/widgets/diary_amount_dialog.dart';
import 'package:da1/src/features/user/home/presentation/widgets/diet_type_bottom_sheet.dart';
import 'package:da1/src/features/user/home/domain/diet_type.dart';
import 'package:da1/src/features/user/home/presentation/exercise/challenges_screen.dart';
import 'package:da1/src/features/user/home/presentation/fitness_recommendations_screen.dart';
import 'package:da1/src/features/user/home/presentation/widgets/health_alert_card.dart';
import 'package:da1/src/features/user/notifications/data/notification_repository.dart';
import 'package:da1/src/features/user/profile/data/fitness_profile_repository.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:da1/src/core/bloc/auth/auth.dart';
import 'package:da1/src/core/models/user.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.diaryChanges});

  final Listenable? diaryChanges;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DateTime selectedDate = DateTime.now().toUtc();
  double? tdeeKcal;
  bool isLoadingTdee = true;
  Map<String, dynamic>? dailyLog;
  bool isLoadingDailyLog = true;
  Map<String, dynamic>? fitnessGoal;
  bool isLoadingFitnessGoal = true;
  List<DietType> dietTypes = [];
  bool isLoadingDietTypes = true;
  Map<String, dynamic>? fitnessProfile;
  bool hasClaimableItems = false;
  bool hasUnreadNotifications = false;
  List<dynamic> activityRecords = [];
  bool isLoadingActivityRecords = true;
  bool isSavingActivity = false;
  int _dailyLogRequest = 0;

  @override
  void initState() {
    super.initState();
    widget.diaryChanges?.addListener(_onDiaryChanged);
    if (context.read<AuthBloc>().state is Authenticated) {
      _loadHomeData();
    }
  }

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.diaryChanges != widget.diaryChanges) {
      oldWidget.diaryChanges?.removeListener(_onDiaryChanged);
      widget.diaryChanges?.addListener(_onDiaryChanged);
    }
  }

  @override
  void dispose() {
    widget.diaryChanges?.removeListener(_onDiaryChanged);
    super.dispose();
  }

  void _onDiaryChanged() {
    if (context.read<AuthBloc>().state is Authenticated) _loadDailyLog();
  }

  Future<void> _loadHomeData() async {
    await Future.wait<void>([
      _loadFitnessProfile(),
      _loadDailyLog(),
      _loadFitnessGoal(),
      _loadDietTypes(),
      _checkClaimableItems(),
      _checkUnreadNotifications(),
    ]);
  }

  Future<void> _checkClaimableItems() async {
    // Check challenges
    final challengeRepo = context.read<ChallengeRepository>();
    final medalRepo = context.read<MedalRepository>();
    final challengeResult = await challengeRepo.getChallenges();

    bool hasClaimable = challengeResult.fold(
      (_) => false,
      (challenges) => challenges.any((c) => c.canClaim),
    );

    if (!hasClaimable) {
      final medalResult = await medalRepo.getMedals();

      medalResult.fold((error) {}, (medals) {
        hasClaimable = medals.any((m) => m.canClaim);
      });
    }

    if (mounted) {
      setState(() {
        hasClaimableItems = hasClaimable;
      });
    }
  }

  Future<void> _checkUnreadNotifications() async {
    final notificationRepo = context.read<NotificationRepository>();

    final result = await notificationRepo.getNotifications(page: 1, limit: 10);
    result.fold((error) {}, (data) {
      final notifications = (data['data'] as List).cast<Map<String, dynamic>>();
      final hasUnread = notifications.any((n) => n['is_read'] == false);
      if (mounted) {
        setState(() {
          hasUnreadNotifications = hasUnread;
        });
      }
    });
  }

  Future<void> _loadDietTypes() async {
    final repository = context.read<DietTypeRepository>();

    try {
      final result = await repository.getDietTypes();
      result.fold(
        (failure) {
          if (mounted) {
            setState(() {
              isLoadingDietTypes = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to load diet types: ${failure.message}'),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        (types) {
          if (mounted) {
            setState(() {
              dietTypes = types;
              isLoadingDietTypes = false;
            });
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoadingDietTypes = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading diet types: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showDietTypeBottomSheet() {
    if (dietTypes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Loading diet types, please wait...'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Get current diet type ID from fitness profile
    String? currentDietTypeId;

    if (fitnessProfile != null && fitnessProfile!['diet_type'] != null) {
      final dietType = fitnessProfile!['diet_type'] as Map<String, dynamic>?;
      currentDietTypeId = dietType?['id'] as String?;
    }

    final targetKcal =
        fitnessGoal != null
            ? (fitnessGoal!['target_kcal'] as num?)?.toInt() ?? 2000
            : 2000;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (context) => DietTypeBottomSheet(
            dietTypes: dietTypes,
            currentDietTypeId: currentDietTypeId,
            totalKcal: targetKcal,
          ),
    ).then((selectedDietType) {
      if (selectedDietType != null && selectedDietType is DietType) {
        _updateFitnessGoalDietType(selectedDietType);
      }
    });
  }

  Future<void> _navigateToRecommendations() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const FitnessRecommendationsScreen(),
      ),
    );

    // Reload fitness goal if recommendations were applied
    if (result == true && mounted) {
      _loadFitnessGoal();
      _loadDailyLog();
    }
  }

  Future<void> _updateFitnessGoalDietType(DietType dietType) async {
    final repository = context.read<FitnessProfileRepository>();

    try {
      final payload = {'diet_type_id': dietType.id};

      final result = await repository.updateFitnessProfile(payload);
      result.fold(
        (failure) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error: ${failure.message}'),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        (response) {
          if (mounted) {
            _loadFitnessProfile();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Diet type updated to: ${dietType.name}'),
                backgroundColor: Colors.green,
              ),
            );
          }
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating diet type: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadFitnessProfile() async {
    final repository = context.read<FitnessProfileRepository>();

    try {
      final result = await repository.getMyFitnessProfile();
      result.fold(
        (failure) {
          if (mounted) {
            setState(() {
              isLoadingTdee = false;
            });
          }
        },
        (response) {
          if (mounted) {
            dynamic profileData = response['data'];
            Map<String, dynamic>? profile;

            if (profileData is List && profileData.isNotEmpty) {
              final profiles = List<Map<String, dynamic>>.from(profileData);
              profiles.sort((a, b) {
                final dateA = DateTime.parse(a['created_at'] as String);
                final dateB = DateTime.parse(b['created_at'] as String);
                return dateB.compareTo(dateA);
              });
              profile = profiles.first;
            } else if (profileData is Map<String, dynamic>) {
              profile = profileData;
            }

            if (profile != null) {
              setState(() {
                fitnessProfile = profile;
                tdeeKcal = profile!['tdee_kcal']?.toDouble();
                isLoadingTdee = false;
              });
            } else {
              setState(() {
                isLoadingTdee = false;
              });
            }
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoadingTdee = false;
        });
      }
    }
  }

  Future<void> _loadDailyLog() async {
    final request = ++_dailyLogRequest;
    final repository = context.read<DailyLogRepository>();
    setState(() {
      isLoadingDailyLog = true;
      isLoadingActivityRecords = true;
    });

    final day = selectedDate.day.toString().padLeft(2, '0');
    final month = selectedDate.month.toString().padLeft(2, '0');
    final dateStr = '$day-$month-${selectedDate.year}';
    final result = await repository.getDailyLog(dateStr);
    if (!mounted || request != _dailyLogRequest) return;

    setState(() {
      dailyLog = result.fold((_) => null, (log) => log);
      isLoadingDailyLog = false;
    });

    final logId = dailyLog?['id'] as String?;
    if (logId == null) {
      setState(() {
        activityRecords = [];
        isLoadingActivityRecords = false;
      });
      return;
    }

    final records = await context
        .read<ActivityRecordRepository>()
        .getActivityRecordsByDailyLog(logId);
    if (!mounted || request != _dailyLogRequest) return;

    setState(() {
      activityRecords = records.fold((_) => [], (data) => data);
      isLoadingActivityRecords = false;
    });
  }

  void _showActivityOptions(Map<String, dynamic> record) {
    if (isSavingActivity || isLoadingActivityRecords) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (context) => Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(
                    LucideIcons.pencil,
                    color: AppColors.primary,
                  ),
                  title: const Text('Edit Duration'),
                  onTap: () {
                    Navigator.pop(context);
                    _editActivityDuration(record);
                  },
                ),
                ListTile(
                  leading: const Icon(LucideIcons.trash2, color: Colors.red),
                  title: const Text(
                    'Delete Activity',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _deleteActivityRecord(record);
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
    );
  }

  Future<void> _editActivityDuration(Map<String, dynamic> record) async {
    final recordId = record['id'] as String?;
    final activity = record['activity'] as Map<String, dynamic>?;
    final currentDuration = (record['duration_minutes'] as num?)?.toInt() ?? 0;

    if (recordId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot edit activity: missing ID'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final newDuration = await showDiaryAmountDialog(
      context: context,
      title: 'Edit ${activity?['name'] ?? 'Activity'}',
      label: 'Duration',
      unit: 'min',
      currentValue: currentDuration > 0 ? currentDuration : null,
      wholeNumber: true,
    );
    if (!mounted ||
        isSavingActivity ||
        newDuration == null ||
        newDuration == currentDuration) {
      return;
    }
    await _updateActivityDuration(
      recordId,
      newDuration.toInt(),
      activity?['name'] ?? 'Activity',
    );
  }

  Future<void> _updateActivityDuration(
    String recordId,
    int durationMinutes,
    String activityName,
  ) async {
    setState(() {
      isSavingActivity = true;
    });

    final repository = context.read<ActivityRecordRepository>();

    try {
      final result = await repository.updateActivityRecord(
        activityRecordId: recordId,
        durationMinutes: durationMinutes,
      );

      result.fold(
        (failure) {
          if (mounted) {
            setState(() {
              isSavingActivity = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Could not update the activity. Try again.'),
                backgroundColor: Colors.red,
              ),
            );

            LocalNotificationService().showErrorNotification(
              title: 'Update Failed',
              body: 'Failed to update $activityName',
            );
          }
        },
        (response) {
          if (mounted) {
            setState(() {
              isSavingActivity = false;
            });

            LocalNotificationService().showSuccessNotification(
              title: 'Activity Updated',
              body:
                  '$activityName duration updated to $durationMinutes minutes',
            );

            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Activity updated successfully'),
                backgroundColor: Colors.green,
              ),
            );

            _loadDailyLog();
          }
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          isSavingActivity = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not update the activity. Try again.'),
            backgroundColor: Colors.red,
          ),
        );

        LocalNotificationService().showErrorNotification(
          title: 'Update Failed',
          body: 'Error updating $activityName',
        );
      }
    }
  }

  Future<void> _deleteActivityRecord(Map<String, dynamic> record) async {
    final repository = context.read<ActivityRecordRepository>();
    final recordId = record['id'] as String?;
    if (recordId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot delete activity: missing ID'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Delete Activity'),
            content: const Text(
              'Are you sure you want to delete this activity?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Delete'),
              ),
            ],
          ),
    );

    if (!mounted || isSavingActivity || confirmed != true) return;

    setState(() {
      isSavingActivity = true;
    });

    try {
      final result = await repository.deleteActivityRecord(recordId);
      result.fold(
        (failure) {
          if (mounted) {
            setState(() {
              isSavingActivity = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Could not delete the activity. Try again.'),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        (response) {
          if (mounted) {
            setState(() {
              activityRecords.removeWhere((r) => r['id'] == recordId);
              isSavingActivity = false;
            });

            final activity = record['activity'] as Map<String, dynamic>?;
            final activityName = activity?['name'] ?? 'Activity';

            LocalNotificationService().showSuccessNotification(
              title: 'Activity Deleted',
              body: '$activityName has been removed from your diary',
            );

            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Activity deleted successfully'),
                backgroundColor: Colors.green,
              ),
            );

            _loadDailyLog();
          }
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          isSavingActivity = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not delete the activity. Try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadFitnessGoal() async {
    final repository = context.read<FitnessGoalRepository>();

    try {
      final result = await repository.getFitnessGoal();
      result.fold(
        (failure) {
          if (mounted) {
            setState(() {
              isLoadingFitnessGoal = false;
            });
          }
        },
        (goal) {
          if (mounted) {
            setState(() {
              fitnessGoal = goal['data'];
              isLoadingFitnessGoal = false;
            });
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoadingFitnessGoal = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    return BlocListener<AuthBloc, AuthState>(
      listenWhen:
          (previous, current) =>
              previous is! Authenticated && current is Authenticated,
      listener: (context, state) => _loadHomeData(),
      child:
          authState is Authenticated
              ? _buildHome(context, authState.user)
              : const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
    );
  }

  Widget _buildHome(BuildContext context, User user) {
    final String todayDate =
        DateFormat('d MMMM').format(selectedDate).toUpperCase();
    final log = dailyLog;
    final diaryEntries =
        log == null
            ? null
            : [
              ...?log['daily_meals'] as List<dynamic>?,
              for (final entry
                  in (log['daily_ingres'] as List<dynamic>? ?? [])
                      .whereType<Map<String, dynamic>>())
                {...entry, 'meal': entry['ingredient'], '_isMeal': false},
            ];

    return Stack(
      children: [
        Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: _loadHomeData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(context, user, todayDate),
                    const SizedBox(height: 20),
                    _buildDaysList(),
                    const SizedBox(height: 30),
                    _buildKcalCard(),
                    const SizedBox(height: 20),
                    MealDiaryCard(
                      key: ValueKey(dailyLog?['id'] ?? 'no-log'),
                      dailyMeals: isLoadingDailyLog ? null : diaryEntries,
                      onMealsChanged: _loadDailyLog,
                      selectedDate:
                          '${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}',
                      onAddMeal: (mealType) async {
                        final dateStr =
                            '${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}';
                        final result = await context.push(
                          '/foodSearch?mealType=$mealType&date=$dateStr',
                        );

                        if (result is Map &&
                            result['success'] == true &&
                            mounted) {
                          // Get the date that was logged
                          final loggedDate = result['date'] as String?;

                          if (loggedDate != null) {
                            // Parse the date DD/MM/YYYY
                            final parts = loggedDate.split('/');
                            if (parts.length == 3) {
                              final day = int.parse(parts[0]);
                              final month = int.parse(parts[1]);
                              final year = int.parse(parts[2]);

                              // Navigate to that day in UTC
                              setState(() {
                                selectedDate = DateTime.utc(year, month, day);
                              });
                            }
                          }

                          // Reload daily log to refresh the meal list
                          await _loadDailyLog();
                        }
                      },
                    ),
                    const SizedBox(height: 20),
                    _buildActivityDiaryCard(),
                    const SizedBox(height: 30),
                    _buildWorkoutSection(context),
                    const SizedBox(height: 24),
                    HealthAlertCard(selectedDate: selectedDate),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (isSavingActivity)
          Container(
            color: Colors.black.withValues(alpha: 0.3),
            child: const Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, User? user, String todayDate) {
    final now = DateTime.now().toUtc();
    final isToday =
        selectedDate.year == now.year &&
        selectedDate.month == now.month &&
        selectedDate.day == now.day;
    final dateLabel =
        isToday
            ? 'TODAY'
            : DateFormat('EEEE').format(selectedDate).toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                '$dateLabel, $todayDate',
                style: AppTypography.body,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Row(
              children: [
                Stack(
                  children: [
                    IconButton(
                      icon: Icon(
                        LucideIcons.medal,
                        color: AppColors.textPrimary,
                      ),
                      onPressed: () async {
                        final result = await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => const ChallengesScreen(),
                          ),
                        );
                        // Refresh notification status when returning
                        if (result == true || result == null) {
                          _checkClaimableItems();
                        }
                      },
                    ),
                    if (hasClaimableItems)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
                IconButton(
                  icon: Icon(
                    LucideIcons.calendar,
                    color: AppColors.textPrimary,
                  ),
                  onPressed: null,
                ),
                Stack(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.notifications_none_outlined,
                        color: AppColors.textPrimary,
                      ),
                      onPressed: () async {
                        await context.push('/notifications');
                        // Refresh notification status when returning
                        _checkUnreadNotifications();
                      },
                    ),
                    if (hasUnreadNotifications)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            text: 'Welcome back, ',
            style: AppTypography.body.copyWith(color: AppColors.textSecondary),
            children: [
              TextSpan(
                text: user?.username ?? user?.fullName ?? 'User',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDaysList() {
    final now = DateTime.now().toUtc();
    final currentWeekStart = now.subtract(Duration(days: now.weekday - 1));
    final totalWeeks = 41;
    final initialWeek = 20;

    return SizedBox(
      height: 70,
      child: PageView.builder(
        itemCount: totalWeeks,
        controller: PageController(
          initialPage: initialWeek,
          viewportFraction: 1.0,
        ),
        itemBuilder: (context, weekIndex) {
          final weekStart = currentWeekStart.add(
            Duration(days: (weekIndex - initialWeek) * 7),
          );

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(7, (dayIndex) {
              final date = weekStart.add(Duration(days: dayIndex));
              final isSelected =
                  date.day == selectedDate.day &&
                  date.month == selectedDate.month &&
                  date.year == selectedDate.year;
              final isToday =
                  date.day == now.day &&
                  date.month == now.month &&
                  date.year == now.year;

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      selectedDate = date;
                    });
                    _loadDailyLog();
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: 65,
                    decoration: BoxDecoration(
                      color:
                          isSelected ? AppColors.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(35),
                      border: Border.all(
                        color:
                            isSelected
                                ? AppColors.primary
                                : AppColors.textSecondary.withValues(
                                  alpha: 0.3,
                                ),
                        width: 1,
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              DateFormat(
                                'E',
                              ).format(date).substring(0, 2).toUpperCase(),
                              style: AppTypography.body.copyWith(
                                fontSize: 11,
                                color:
                                    isSelected
                                        ? Colors.white
                                        : AppColors.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${date.day}',
                              style: AppTypography.headline.copyWith(
                                fontSize: 16,
                                color:
                                    isSelected
                                        ? Colors.white
                                        : AppColors.textPrimary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                        if (isToday && !isSelected)
                          Positioned(
                            bottom: 8,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }

  Widget _buildKcalCard() {
    final needed =
        fitnessGoal != null
            ? (fitnessGoal!['target_kcal'] as num?)?.toInt() ?? 2000
            : tdeeKcal?.toInt() ?? 2000;

    final consumed =
        dailyLog != null ? (dailyLog!['total_kcal_eaten'] ?? 0).toInt() : 0;

    final burned =
        dailyLog != null ? (dailyLog!['total_kcal_burned'] ?? 0).toInt() : 0;

    final protein =
        dailyLog != null
            ? (dailyLog!['total_protein_gr'] as num?)?.toDouble()
            : null;
    final fat =
        dailyLog != null
            ? (dailyLog!['total_fat_gr'] as num?)?.toDouble()
            : null;
    final carbs =
        dailyLog != null
            ? (dailyLog!['total_carbs_gr'] as num?)?.toDouble()
            : null;
    final fiber =
        dailyLog != null
            ? (dailyLog!['total_fiber_gr'] as num?)?.toDouble()
            : null;

    String? dietTypeName;
    int? proteinPercentages;
    int? fatPercentages;
    int? carbsPercentages;

    if (fitnessProfile != null && fitnessProfile!['diet_type'] != null) {
      final dietType = fitnessProfile!['diet_type'] as Map<String, dynamic>?;
      dietTypeName = dietType?['name'] as String?;
      proteinPercentages = (dietType?['protein_percentages'] as num?)?.toInt();
      fatPercentages = (dietType?['fat_percentages'] as num?)?.toInt();
      carbsPercentages = (dietType?['carbs_percentages'] as num?)?.toInt();
    }

    return KcalCircularProgressCard(
      consumed: consumed,
      needed: needed,
      burned: burned,
      protein: protein,
      fat: fat,
      carbs: carbs,
      fiber: fiber,
      proteinGoal:
          fitnessGoal != null
              ? (fitnessGoal!['target_protein_gr'] as num?)?.toInt()
              : null,
      fatGoal:
          fitnessGoal != null
              ? (fitnessGoal!['target_fat_gr'] as num?)?.toInt()
              : null,
      carbsGoal:
          fitnessGoal != null
              ? (fitnessGoal!['target_carbs_gr'] as num?)?.toInt()
              : null,
      fiberGoal:
          fitnessGoal != null
              ? (fitnessGoal!['target_fiber_gr'] as num?)?.toInt()
              : null,
      goalType:
          fitnessGoal != null ? fitnessGoal!['goal_type'] as String? : null,
      dietTypeName: dietTypeName,
      proteinPercentages: proteinPercentages,
      fatPercentages: fatPercentages,
      carbsPercentages: carbsPercentages,
      onDietTypePressed: _showDietTypeBottomSheet,
      onRecommendationsPressed: _navigateToRecommendations,
    );
  }

  Future<void> _openAddActivity() async {
    final added = await context.push<bool>('/add-activity');
    if (mounted && added == true) await _loadDailyLog();
  }

  Widget _buildWorkoutSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Find Your Activity",
          style: AppTypography.headline.copyWith(fontSize: 20),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: WorkoutCard(
                title: 'Workouts',
                subtitle: 'Sweating is self-care',
                icon: Icons.fitness_center,
                color: AppColors.primary,
                onTap: _openAddActivity,
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: WorkoutCard(
                title: 'Activity',
                subtitle: 'Track your progress',
                icon: Icons.analytics_outlined,
                color: Colors.blue,
                onTap: () => context.push('/activity-analytics'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: WorkoutCard(
                title: 'Log Food',
                subtitle: 'Track your meals',
                icon: LucideIcons.carrot,
                color: AppColors.primary,
                onTap: () async {
                  final result = await context.push('/foodSearch');
                  if (result is Map && result['success'] == true && mounted) {
                    await _loadDailyLog();
                  }
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActivityDiaryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Activity Diary',
                style: AppTypography.headline.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                icon: const Icon(LucideIcons.plus, size: 20),
                tooltip: 'Add activity',
                onPressed: _openAddActivity,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                  foregroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (isLoadingActivityRecords)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20.0),
                child: CircularProgressIndicator(),
              ),
            )
          else if (activityRecords.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Icon(
                      LucideIcons.activity,
                      size: 48,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No activities recorded yet',
                      style: AppTypography.body.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: activityRecords.length,
              separatorBuilder: (context, index) => const Divider(height: 24),
              itemBuilder: (context, index) {
                final record = activityRecords[index] as Map<String, dynamic>;
                final activity = record['activity'] as Map<String, dynamic>?;
                final durationMinutes =
                    (record['duration_minutes'] as num?)?.toInt() ?? 0;
                final kcalBurned =
                    (record['kcal_burned'] as num?)?.toDouble() ?? 0.0;

                return GestureDetector(
                  onLongPress: () => _showActivityOptions(record),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          LucideIcons.activity,
                          color: AppColors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activity?['name'] ?? 'Unknown Activity',
                              style: AppTypography.headline.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$durationMinutes min • ${kcalBurned.toStringAsFixed(1)} kcal',
                              style: AppTypography.body.copyWith(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Activity options',
                        icon: const Icon(Icons.more_vert),
                        onPressed:
                            isSavingActivity
                                ? null
                                : () => _showActivityOptions(record),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
