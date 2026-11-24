import 'backend_failure.dart';

enum BackendRole { student, teacher, admin }

class BackendAccount {
  final String id;
  final BackendRole role;
  final DateTime createdAt;

  const BackendAccount(
      {required this.id, required this.role, required this.createdAt});

  factory BackendAccount.fromJson(Map<String, dynamic> data) {
    final id = data['id'];
    final date = data['createdAt'];
    final role = BackendRole.values
        .where((role) => role.name == data['role'])
        .firstOrNull;
    final createdAt = date is String ? DateTime.tryParse(date) : null;
    if (id is! String ||
        !RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
            .hasMatch(id) ||
        role == null ||
        data['status'] != 'active' ||
        createdAt == null ||
        !createdAt.isUtc) {
      throw const BackendFailure(BackendFailureKind.invalidResponse);
    }
    return BackendAccount(id: id, role: role, createdAt: createdAt);
  }
}
