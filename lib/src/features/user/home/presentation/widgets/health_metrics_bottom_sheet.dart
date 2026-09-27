import 'package:da1/src/config/theme/app_colors.dart';
import 'package:da1/src/features/user/home/data/health_alert_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class HealthMetricsBottomSheet extends StatefulWidget {
  final DateTime selectedDate;
  final VoidCallback? onSaved;

  const HealthMetricsBottomSheet({
    super.key,
    required this.selectedDate,
    this.onSaved,
  });

  @override
  State<HealthMetricsBottomSheet> createState() =>
      _HealthMetricsBottomSheetState();
}

class _HealthMetricsBottomSheetState extends State<HealthMetricsBottomSheet> {
  final _repo = HealthAlertRepository();
  final _avgHrController = TextEditingController();
  final _restingHrController = TextEditingController();
  final _sleepDurationController = TextEditingController();
  int _sleepQuality = 0;
  bool _isSaving = false;

  String get _formattedDate {
    final d = widget.selectedDate;
    return '${d.day.toString().padLeft(2, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.year}';
  }

  String get _dateLabel {
    final now = DateTime.now();
    final d = widget.selectedDate;
    final isToday =
        d.year == now.year && d.month == now.month && d.day == now.day;
    final isYesterday =
        d.year == now.year && d.month == now.month && d.day == now.day - 1;
    if (isToday) return 'Today, ${DateFormat('MMM d').format(d)}';
    if (isYesterday) return 'Yesterday, ${DateFormat('MMM d').format(d)}';
    return DateFormat('EEEE, MMM d').format(d);
  }

  bool get _hasAnyValue =>
      _avgHrController.text.trim().isNotEmpty ||
      _restingHrController.text.trim().isNotEmpty ||
      _sleepDurationController.text.trim().isNotEmpty ||
      _sleepQuality > 0;

  String? _validate() {
    final avgHrText = _avgHrController.text.trim();
    final restingHrText = _restingHrController.text.trim();
    final sleepText = _sleepDurationController.text.trim();

    if (avgHrText.isNotEmpty) {
      final v = int.tryParse(avgHrText);
      if (v == null) return 'Avg BPM must be a whole number.';
      if (v < 30 || v > 250) return 'Avg BPM must be between 30 and 250.';
    }
    if (restingHrText.isNotEmpty) {
      final v = int.tryParse(restingHrText);
      if (v == null) return 'Resting BPM must be a whole number.';
      if (v < 30 || v > 250) return 'Resting BPM must be between 30 and 250.';
    }
    if (sleepText.isNotEmpty) {
      final v = double.tryParse(sleepText);
      if (v == null) return 'Sleep duration must be a number (e.g. 7.5).';
      if (v < 0 || v > 24) return 'Sleep duration must be between 0 and 24.';
    }
    if (!_hasAnyValue) return 'Please fill in at least one field.';
    return null;
  }

  Future<void> _save() async {
    final error = _validate();
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.orange),
      );
      return;
    }

    final avgHr = int.tryParse(_avgHrController.text.trim());
    final restingHr = int.tryParse(_restingHrController.text.trim());
    final sleepDuration = double.tryParse(_sleepDurationController.text.trim());

    setState(() => _isSaving = true);
    try {
      await _repo.logHealthMetrics(
        date: _formattedDate,
        avgHeartRateBpm: avgHr,
        restingHeartRateBpm: restingHr,
        sleepDurationHours: sleepDuration,
        sleepQuality: _sleepQuality > 0 ? _sleepQuality : null,
      );

      if (!mounted) return;
      Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Health metrics saved successfully!'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );

      widget.onSaved?.call();
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _avgHrController.dispose();
    _restingHrController.dispose();
    _sleepDurationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 20),
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),

              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.health_and_safety,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Log Health Metrics',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _dateLabel,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Heart Rate section
              _buildSectionHeader(Icons.favorite, Colors.red, 'Heart Rate'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildNumberField(
                      controller: _avgHrController,
                      label: 'Avg BPM',
                      hint: 'e.g. 90',
                      suffix: 'bpm',
                      min: 30,
                      max: 250,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildNumberField(
                      controller: _restingHrController,
                      label: 'Resting BPM',
                      hint: 'e.g. 62',
                      suffix: 'bpm',
                      min: 30,
                      max: 250,
                      isOptional: true,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Sleep section
              _buildSectionHeader(Icons.bedtime, Colors.indigo, 'Sleep'),
              const SizedBox(height: 12),
              _buildNumberField(
                controller: _sleepDurationController,
                label: 'Duration',
                hint: 'e.g. 7.5',
                suffix: 'hrs',
                min: 0,
                max: 24,
                allowDecimal: true,
              ),
              const SizedBox(height: 16),
              Text(
                'Quality',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              _buildQualitySelector(),

              const SizedBox(height: 32),

              // Save button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child:
                      _isSaving
                          ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                          : const Text(
                            'Save Metrics',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(IconData icon, Color color, String title) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
      ],
    );
  }

  Widget _buildNumberField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required String suffix,
    required num min,
    required num max,
    bool allowDecimal = false,
    bool isOptional = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (isOptional) ...[
              const SizedBox(width: 4),
              Text(
                '(optional)',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade400),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: TextInputType.numberWithOptions(decimal: allowDecimal),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              allowDecimal ? RegExp(r'^\d*\.?\d*') : RegExp(r'^\d*'),
            ),
          ],
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            suffixText: suffix,
            suffixStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQualitySelector() {
    const labels = ['Very Poor', 'Poor', 'Fair', 'Good', 'Excellent'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: List.generate(5, (i) {
            final selected = i < _sleepQuality;
            return GestureDetector(
              onTap: () => setState(() => _sleepQuality = i + 1),
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  selected ? Icons.star_rounded : Icons.star_border_rounded,
                  color: selected ? Colors.amber : Colors.grey.shade300,
                  size: 36,
                ),
              ),
            );
          }),
        ),
        if (_sleepQuality > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              labels[_sleepQuality - 1],
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}
