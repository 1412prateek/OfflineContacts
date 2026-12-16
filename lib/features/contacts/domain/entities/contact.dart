import 'package:equatable/equatable.dart';

enum ContactSyncStatus {
  synced,
  pending,
  failed;

  static ContactSyncStatus fromString(String value) {
    switch (value) {
      case 'pending':
        return ContactSyncStatus.pending;
      case 'failed':
        return ContactSyncStatus.failed;
      case 'synced':
      default:
        return ContactSyncStatus.synced;
    }
  }
}

class Contact extends Equatable {
  const Contact({
    required this.localId,
    this.remoteId,
    this.firstName,
    this.lastName,
    this.email,
    this.phone,
    this.image,
    this.additionalData = const {},
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = ContactSyncStatus.synced,
    this.isLocal = false,
    this.hasLocalEdits = false,
    this.listVisible = false,
  });

  final String localId;
  final int? remoteId;
  final String? firstName;
  final String? lastName;
  final String? email;
  final String? phone;
  final String? image;
  final Map<String, dynamic> additionalData;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final ContactSyncStatus syncStatus;
  final bool isLocal;
  final bool hasLocalEdits;
  final bool listVisible;

  String get fullName {
    final parts = [
      if (firstName != null && firstName!.trim().isNotEmpty) firstName!.trim(),
      if (lastName != null && lastName!.trim().isNotEmpty) lastName!.trim(),
    ];
    return parts.isEmpty ? 'Unnamed contact' : parts.join(' ');
  }

  String get initials {
    final first = firstName?.trim() ?? '';
    final last = lastName?.trim() ?? '';
    final buffer = StringBuffer();
    if (first.isNotEmpty) {
      buffer.write(String.fromCharCode(first.runes.first).toUpperCase());
    }
    if (last.isNotEmpty) {
      buffer.write(String.fromCharCode(last.runes.first).toUpperCase());
    }
    return buffer.isEmpty ? '?' : buffer.toString();
  }

  Contact copyWith({
    String? localId,
    int? Function()? remoteId,
    String? Function()? firstName,
    String? Function()? lastName,
    String? Function()? email,
    String? Function()? phone,
    String? Function()? image,
    Map<String, dynamic>? additionalData,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isDeleted,
    ContactSyncStatus? syncStatus,
    bool? isLocal,
    bool? hasLocalEdits,
    bool? listVisible,
  }) {
    return Contact(
      localId: localId ?? this.localId,
      remoteId: remoteId != null ? remoteId() : this.remoteId,
      firstName: firstName != null ? firstName() : this.firstName,
      lastName: lastName != null ? lastName() : this.lastName,
      email: email != null ? email() : this.email,
      phone: phone != null ? phone() : this.phone,
      image: image != null ? image() : this.image,
      additionalData: additionalData ?? this.additionalData,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      syncStatus: syncStatus ?? this.syncStatus,
      isLocal: isLocal ?? this.isLocal,
      hasLocalEdits: hasLocalEdits ?? this.hasLocalEdits,
      listVisible: listVisible ?? this.listVisible,
    );
  }

  @override
  List<Object?> get props => [
        localId,
        remoteId,
        firstName,
        lastName,
        email,
        phone,
        image,
        additionalData,
        createdAt,
        updatedAt,
        isDeleted,
        syncStatus,
        isLocal,
        hasLocalEdits,
        listVisible,
      ];
}

