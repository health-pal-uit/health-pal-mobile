class FoodDetectionItem {
  final int? classId;
  final String label;
  final double? confidence;
  final List<double>? bboxXyxy;

  const FoodDetectionItem({
    this.classId,
    required this.label,
    this.confidence,
    this.bboxXyxy,
  });

  factory FoodDetectionItem.fromJson(Map<String, dynamic> json) {
    final rawBbox = json['bbox_xyxy'];
    List<double>? parsedBbox;
    if (rawBbox is List) {
      parsedBbox = rawBbox
          .whereType<num>()
          .map((e) => e.toDouble())
          .toList(growable: false);
    }

    final rawConf = json['confidence'];
    return FoodDetectionItem(
      classId: (json['class_id'] as num?)?.toInt(),
      label: (json['label'] as String?) ?? '',
      confidence: rawConf is num ? rawConf.toDouble() : null,
      bboxXyxy: parsedBbox,
    );
  }
}

class RecognitionImageMeta {
  final int? width;
  final int? height;
  final String? coordinateSpace;

  const RecognitionImageMeta({this.width, this.height, this.coordinateSpace});

  factory RecognitionImageMeta.fromJson(Map<String, dynamic> json) {
    return RecognitionImageMeta(
      width: (json['width'] as num?)?.toInt(),
      height: (json['height'] as num?)?.toInt(),
      coordinateSpace: json['coordinate_space'] as String?,
    );
  }
}

class FoodRecognitionResult {
  final String? policy;
  final String status; // 'accepted' | 'uncertain' | 'no_detection'
  final String? reason;
  final FoodDetectionItem? suggestion;
  final FoodDetectionItem? candidate;
  final RecognitionImageMeta? image;
  final String? modelVersion;
  final String? modelSha256;
  final String? policyVersion;
  final String? catalogueVersion;
  final String? requestId;
  final bool userConfirmationRequired;

  const FoodRecognitionResult({
    this.policy,
    required this.status,
    this.reason,
    this.suggestion,
    this.candidate,
    this.image,
    this.modelVersion,
    this.modelSha256,
    this.policyVersion,
    this.catalogueVersion,
    this.requestId,
    this.userConfirmationRequired = true,
  });

  factory FoodRecognitionResult.fromJson(Map<String, dynamic> json) {
    return FoodRecognitionResult(
      policy: json['policy'] as String?,
      status: (json['status'] as String?) ?? 'no_detection',
      reason: json['reason'] as String?,
      suggestion:
          json['suggestion'] is Map<String, dynamic>
              ? FoodDetectionItem.fromJson(
                json['suggestion'] as Map<String, dynamic>,
              )
              : null,
      candidate:
          json['candidate'] is Map<String, dynamic>
              ? FoodDetectionItem.fromJson(
                json['candidate'] as Map<String, dynamic>,
              )
              : null,
      image:
          json['image'] is Map<String, dynamic>
              ? RecognitionImageMeta.fromJson(
                json['image'] as Map<String, dynamic>,
              )
              : null,
      modelVersion: json['model_version'] as String?,
      modelSha256: json['model_sha256'] as String?,
      policyVersion: json['policy_version'] as String?,
      catalogueVersion: json['catalogue_version'] as String?,
      requestId: json['request_id'] as String?,
      userConfirmationRequired:
          (json['user_confirmation_required'] as bool?) ?? true,
    );
  }
}
