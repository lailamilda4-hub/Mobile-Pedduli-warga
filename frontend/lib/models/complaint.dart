class ComplaintStatusUpdate {
  const ComplaintStatusUpdate({
    required this.status,
    required this.note,
    required this.createdAt,
  });

  final String status;
  final String note;
  final DateTime createdAt;

  factory ComplaintStatusUpdate.fromJson(Map<String, dynamic> json) =>
      ComplaintStatusUpdate(
        status: json['status'] as String,
        note: json['note'] as String? ?? '',
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class Complaint {
  Complaint({
    required this.id,
    required this.reporterName,
    required this.title,
    required this.category,
    required this.location,
    required this.description,
    required this.status,
    required this.response,
    required this.createdAt,
    this.history = const [],
    this.hasPhoto = false,
    this.hasCompletionPhoto = false,
  });

  final int id;
  final String reporterName;
  final String title;
  final String category;
  final String location;
  final String description;
  final String status;
  final String response;
  final DateTime createdAt;
  final List<ComplaintStatusUpdate> history;
  final bool hasPhoto;
  final bool hasCompletionPhoto;

  String get date {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final local = createdAt.toLocal();
    return '${local.day.toString().padLeft(2, '0')} '
        '${months[local.month - 1]} ${local.year}';
  }

  factory Complaint.fromJson(Map<String, dynamic> json) => Complaint(
        id: int.parse(json['id'].toString()),
        reporterName: json['reporter_name'] as String,
        title: json['title'] as String,
        category: json['category'] as String,
        location: json['location'] as String,
        description: json['description'] as String,
        status: json['status'] as String,
        response: json['response'] as String? ?? '',
        createdAt: DateTime.parse(json['created_at'] as String),
        history: (json['history'] as List<dynamic>? ?? [])
            .map((item) =>
                ComplaintStatusUpdate.fromJson(item as Map<String, dynamic>))
            .toList(),
        hasPhoto: json['has_photo'] == true || json['has_photo'] == 1,
        hasCompletionPhoto: json['has_completion_photo'] == true ||
            json['has_completion_photo'] == 1,
      );
}
