import 'package:flutter/foundation.dart';

/// Multi-tenant organization metadata with dynamic Arabic UI labels.
///
/// Supported [type] values: `'school'`, `'mosque'`, `'general'`.
@immutable
class OrganizationInfo {
  final String id;
  final String name;
  final String type;

  const OrganizationInfo({
    required this.id,
    required this.name,
    required String type,
  }) : type = type == 'school' || type == 'mosque' ? type : 'general';

  /// Safe fallback used before an organization is loaded or when unassigned.
  static const OrganizationInfo generalFallback = OrganizationInfo(
    id: '',
    name: '',
    type: 'general',
  );

  bool get isSchool => type == 'school';
  bool get isMosque => type == 'mosque';
  bool get isGeneral => type == 'general';

  /// Definite singular Arabic label for a group inside this organization.
  String get groupSingular {
    switch (type) {
      case 'school':
        return 'الفصل';
      case 'mosque':
        return 'الفرقة';
      default:
        return 'المجموعة';
    }
  }

  /// Indefinite singular Arabic label (useful in prompts like "إنشاء فصل").
  String get groupSingularBare {
    switch (type) {
      case 'school':
        return 'فصل';
      case 'mosque':
        return 'فرقة';
      default:
        return 'مجموعة';
    }
  }

  /// Definite plural Arabic label for groups inside this organization.
  String get groupPlural {
    switch (type) {
      case 'school':
        return 'الفصول';
      case 'mosque':
        return 'الفرق';
      default:
        return 'المجموعات';
    }
  }

  /// Possessive Arabic label for the user's own group.
  String get myGroupLabel {
    switch (type) {
      case 'school':
        return 'فصلي';
      case 'mosque':
        return 'فرقتي';
      default:
        return 'مجموعتي';
    }
  }

  /// Singular Arabic label for a member inside this organization.
  String get memberLabel {
    switch (type) {
      case 'school':
        return 'طالب';
      case 'mosque':
        return 'عضو';
      default:
        return 'عضو';
    }
  }

  /// Plural Arabic label for members inside this organization.
  String get memberPlural {
    switch (type) {
      case 'school':
        return 'طلاب';
      default:
        return 'أعضاء';
    }
  }

  /// Human-readable Arabic label for the organization type.
  String get typeLabel {
    switch (type) {
      case 'school':
        return 'مدرسة';
      case 'mosque':
        return 'مسجد';
      default:
        return 'عام';
    }
  }

  /// Preformatted Arabic invite message ready for WhatsApp / messaging apps.
  String buildInviteMessage({
    required String groupName,
    required String joinCode,
  }) {
    final orgClause = name.trim().isNotEmpty ? ' في $name' : '';
    return 'السلام عليكم ورحمة الله وبركاته 🌿\n'
        'يسعدنا انضمامك إلى $groupSingular «$groupName»$orgClause عبر تطبيق صحبة!\n\n'
        '🔑 كود الانضمام: ${joinCode.trim().toUpperCase()}\n\n'
        'افتح تطبيق صحبة وأدخل الكود للانضمام والمنافسة معنا في الطاعات ✨';
  }

  factory OrganizationInfo.fromJson(Map<String, dynamic> json) {
    final rawType = (json['type'] as String?)?.trim().toLowerCase() ?? 'general';
    return OrganizationInfo(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      type: rawType,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OrganizationInfo &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          type == other.type;

  @override
  int get hashCode => Object.hash(id, name, type);
}
