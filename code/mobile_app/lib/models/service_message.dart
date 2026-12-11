/// Message destiné à l'utilisateur : annonce de l'administration, incident,
/// interruption de ligne... (notifications enregistrées par le serveur,
/// GET /notifications).
class ServiceMessage {
  const ServiceMessage({
    required this.title,
    required this.message,
    this.id,
    this.isIncident = false,
  });

  /// Identifiant de la notification côté serveur (null en démonstration).
  final String? id;
  final String title;
  final String message;
  final bool isIncident;

  /// Types de notification qui signalent une perturbation.
  static const _disruptions = {'INCIDENT', 'LINE_INTERRUPTED', 'DELAY'};

  factory ServiceMessage.fromJson(Map<String, dynamic> json) => ServiceMessage(
        id: json['id']?.toString(),
        title: (json['title'] ?? 'Annonce').toString(),
        message: (json['message'] ?? '').toString(),
        isIncident: _disruptions.contains(json['type']),
      );
}
