
class IncidentReport {
  // Unique report identification
  final String id;
  final String caseId;

  // Incident information
  final String title;
  final String category;
  final String description;
  final String location;

  // Report status and submission date
  final String status;
  final DateTime date;

  // Evidence attachments
  final List<String> evidenceUrls;

  const IncidentReport({
    required this.id,
    required this.caseId,
    required this.title,
    this.category = 'General',
    required this.description,
    required this.location,
    required this.status,
    required this.date,
    this.evidenceUrls = const [],
  });
}
