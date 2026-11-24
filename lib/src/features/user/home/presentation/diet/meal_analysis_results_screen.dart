import 'dart:io';
import 'package:da1/src/config/theme/app_colors.dart';
import 'package:da1/src/config/theme/typography.dart';
import 'package:da1/src/features/user/home/data/meal_repository.dart';
import 'package:da1/src/features/user/home/data/models/food_recognition_result.dart';
import 'package:da1/src/features/user/home/presentation/diet/meal_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class MealAnalysisResultsScreen extends StatefulWidget {
  final FoodRecognitionResult recognitionResult;
  final File? imageFile;
  final String? selectedDate;
  final String? mealType;

  const MealAnalysisResultsScreen({
    super.key,
    required this.recognitionResult,
    this.imageFile,
    this.selectedDate,
    this.mealType,
  });

  @override
  State<MealAnalysisResultsScreen> createState() =>
      _MealAnalysisResultsScreenState();
}

class _MealAnalysisResultsScreenState extends State<MealAnalysisResultsScreen> {
  late String _selectedMealType;
  final TextEditingController _searchController = TextEditingController();

  List _results = [];
  bool _isLoading = false;
  String? _errorText;
  String? _lastQuery;

  static const Map<String, String> _labelMap = {
    'banh_mi': 'bánh mì',
    'banh_xeo': 'bánh xèo',
    'banh_trang_tron': 'bánh tráng trộn',
    'bun_bo_hue': 'bún bò huế',
    'hu_tieu': 'hủ tiếu',
    'pho': 'phở',
    'com_tam': 'cơm tấm',
    'com_ga': 'cơm gà',
    'goi_cuon': 'gỏi cuốn',
    'bun_cha': 'bún chả',
  };

  @override
  void initState() {
    super.initState();
    _selectedMealType = widget.mealType ?? 'Breakfast';

    final sug = widget.recognitionResult.suggestion;
    if (widget.recognitionResult.status == 'accepted' &&
        sug != null &&
        sug.label.trim().isNotEmpty) {
      final query = _mapLabel(sug.label);
      _searchController.text = query;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchByName(query);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _mapLabel(String raw) {
    final key = raw.trim().toLowerCase();
    return _labelMap[key] ?? key.replaceAll('_', ' ');
  }

  String _reasonText(String? reason) {
    switch (reason) {
      case 'accepted':
        return 'Suggestion passed policy checks. Confirm or edit below before saving.';
      case 'below_threshold':
        return 'Confidence below policy threshold. Retry or search manually.';
      case 'outside_catalogue':
        return 'Detected item is outside the supported catalogue. Search manually.';
      case 'no_candidate':
        return 'No detection reached the minimum floor. Retry or search manually.';
      case 'no_bright_candidate':
        return 'Brightness check found no matching candidate. Retry or search manually.';
      case 'view_label_disagreement':
        return 'Label changed under brightness check. Retry or search manually.';
      case 'view_box_disagreement':
        return 'Box overlap was too low under brightness check. Retry or search manually.';
      default:
        return reason != null && reason.isNotEmpty
            ? 'Status reason: $reason'
            : 'Please retry or search for your food manually.';
    }
  }

  Future<void> _searchByName(String rawQuery) async {
    final displayQuery = rawQuery.trim();
    final query = _normalizeSearchQuery(displayQuery);
    if (query.isEmpty) {
      setState(() {
        _errorText = 'Please enter a food or ingredient name.';
      });
      return;
    }

    setState(() {
      _lastQuery = displayQuery;
      _isLoading = true;
      _errorText = null;
      _results = [];
    });

    try {
      final repo = context.read<MealRepository>();
      final mealsRes = await repo.searchMeals(query);
      final ingRes = await repo.searchIngredients(query);

      final combined = [];

      mealsRes.fold((_) {}, (list) {
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            combined.add({...item, '_isMeal': true});
          }
        }
      });

      ingRes.fold((_) {}, (list) {
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            combined.add({...item, '_isMeal': false});
          }
        }
      });

      if (!mounted) return;
      setState(() {
        _results = combined;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorText = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.recognitionResult;
    final sug = res.suggestion;
    final hasAcceptedSuggestion = res.status == 'accepted' && sug != null;

    return Scaffold(
      backgroundColor: Colors.grey[200],
      appBar: AppBar(
        backgroundColor: Colors.grey[200],
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(LucideIcons.chevronLeft, color: Colors.black),
          onPressed: () => context.pop(),
        ),
        title: DropdownButton<String>(
          value: _selectedMealType,
          items:
              const ['Breakfast', 'Lunch', 'Dinner', 'Snack']
                  .map(
                    (v) => DropdownMenuItem<String>(value: v, child: Text(v)),
                  )
                  .toList(),
          onChanged: (val) {
            if (val != null) setState(() => _selectedMealType = val);
          },
          style: AppTypography.headline,
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            if (widget.imageFile != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  widget.imageFile!,
                  height: 130,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ],
            const SizedBox(height: 10),
            _buildBanner(hasAcceptedSuggestion, res.status, sug),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _searchByName,
                    decoration: InputDecoration(
                      hintText: 'Search meal or ingredient...',
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => _searchByName(_searchController.text),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Icon(LucideIcons.search, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: _buildListBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBanner(bool accepted, String status, FoodDetectionItem? sug) {
    final reason = _reasonText(widget.recognitionResult.reason);
    final rawReason = widget.recognitionResult.reason;

    Color bgColor;
    Color accentColor;
    IconData icon;
    String statusTitle;

    if (accepted && sug != null) {
      bgColor = AppColors.primary.withValues(alpha: 0.12);
      accentColor = AppColors.primary;
      icon = LucideIcons.circleCheck;
      final conf =
          sug.confidence != null
              ? ' (${(sug.confidence! * 100).toStringAsFixed(1)}%)'
              : '';
      statusTitle = 'Suggested: ${sug.label}$conf';
    } else if (status == 'no_detection') {
      bgColor = Colors.red.withValues(alpha: 0.12);
      accentColor = Colors.red;
      icon = LucideIcons.searchX;
      statusTitle = 'No food detected';
    } else {
      bgColor = Colors.amber.withValues(alpha: 0.2);
      accentColor = Colors.orange;
      icon = LucideIcons.circleAlert;
      statusTitle = 'Uncertain recognition';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusTitle,
                  style: AppTypography.headline.copyWith(fontSize: 14),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: AppTypography.body.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          if (rawReason != null && rawReason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Reason: $rawReason',
              style: AppTypography.body.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            reason,
            style: AppTypography.body.copyWith(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (accepted && sug != null) ...[
                TextButton.icon(
                  onPressed: () {
                    final mapped = _mapLabel(sug.label);
                    _searchController.text = mapped;
                    _searchByName(mapped);
                  },
                  icon: const Icon(LucideIcons.check, size: 16),
                  label: const Text('Confirm & Search'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: EdgeInsets.zero,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              TextButton.icon(
                onPressed: () => context.pop(),
                icon: const Icon(LucideIcons.rotateCcw, size: 15),
                label: const Text('Retry'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  padding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildListBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_errorText != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            _errorText!,
            textAlign: TextAlign.center,
            style: AppTypography.body.copyWith(color: Colors.red, fontSize: 13),
          ),
        ),
      );
    }
    if (_lastQuery == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No automatic suggestion. Type a food name above to search manually.',
            textAlign: TextAlign.center,
            style: AppTypography.body.copyWith(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
      );
    }
    if (_results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No results for "$_lastQuery". Try another keyword.',
            textAlign: TextAlign.center,
            style: AppTypography.body.copyWith(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _results.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = _results[index];
        final name = item['name']?.toString() ?? 'Unknown';
        final kcalRaw = item['kcal_per_100gr'];
        final kcal = kcalRaw is num ? kcalRaw.round() : 0;
        final isMeal = item['_isMeal'] == true;
        final imageUrl = item['image_url']?.toString();

        return ListTile(
          leading:
              (imageUrl != null && imageUrl.isNotEmpty)
                  ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      imageUrl,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _iconBox(isMeal),
                    ),
                  )
                  : _iconBox(isMeal),
          title: Text(
            name,
            style: AppTypography.headline.copyWith(fontSize: 14),
          ),
          subtitle: Text(
            '$kcal cals per 100g · ${isMeal ? 'Meal' : 'Ingredient'}',
            style: AppTypography.body.copyWith(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          trailing: const Icon(Icons.add_circle, color: AppColors.primary),
          onTap: () async {
            final navigator = Navigator.of(context);
            final saved = await navigator.push(
              MaterialPageRoute(
                builder:
                    (_) => MealDetailScreen(
                      meal: item,
                      mealType: _selectedMealType,
                      selectedDate: widget.selectedDate,
                    ),
              ),
            );
            if (saved == true && mounted) {
              navigator.pop(true);
            }
          },
        );
      },
    );
  }

  Widget _iconBox(bool isMeal) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        isMeal ? Icons.restaurant : LucideIcons.apple,
        color: Colors.grey[600],
        size: 24,
      ),
    );
  }
}

String _normalizeSearchQuery(String input) {
  const vietnameseMap = {
    'àáạảãâầấậẩẫăằắặẳẵ': 'a',
    'èéẹẻẽêềếệểễ': 'e',
    'ìíịỉĩ': 'i',
    'òóọỏõôồốộổỗơờớợởỡ': 'o',
    'ùúụủũưừứựửữ': 'u',
    'ỳýỵỷỹ': 'y',
    'đ': 'd',
  };

  var result = input.toLowerCase().trim();

  vietnameseMap.forEach((chars, replacement) {
    for (final char in chars.characters) {
      result = result.replaceAll(char, replacement);
    }
  });

  return result;
}
