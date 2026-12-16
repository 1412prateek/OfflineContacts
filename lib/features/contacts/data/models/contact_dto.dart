import 'dart:developer' as developer;

import '../../../../core/constants/api_constants.dart';

class ContactDto {
  const ContactDto({
    required this.id,
    this.firstName,
    this.lastName,
    this.email,
    this.phone,
    this.image,
    this.additionalData = const {},
  });

  final int id;
  final String? firstName;
  final String? lastName;
  final String? email;
  final String? phone;
  final String? image;
  final Map<String, dynamic> additionalData;

  static const Set<String> _safeExtraKeys = {
    'age',
    'gender',
    'birthDate',
    'username',
    'maidenName',
    'bloodGroup',
    'height',
    'weight',
    'eyeColor',
    'hair',
    'address',
    'university',
    'company',
    'role',
  };

  static ContactDto? tryFromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) {
      developer.log('Skipping malformed user item: not a JSON object', name: 'ContactDto');
      return null;
    }
    final rawId = raw['id'];
    final int? id = rawId is int ? rawId : (rawId is num ? rawId.toInt() : null);
    if (id == null) {
      developer.log('Skipping malformed user item: missing numeric id', name: 'ContactDto');
      return null;
    }

    final extras = <String, dynamic>{};
    for (final key in _safeExtraKeys) {
      if (ApiConstants.sensitiveFields.contains(key)) continue;
      final value = raw[key];
      if (value != null) {
        extras[key] = value;
      }
    }

    return ContactDto(
      id: id,
      firstName: _asTrimmedNullableString(raw['firstName']),
      lastName: _asTrimmedNullableString(raw['lastName']),
      email: _asTrimmedNullableString(raw['email']),
      phone: _asTrimmedNullableString(raw['phone']),
      image: _asTrimmedNullableString(raw['image']),
      additionalData: extras,
    );
  }

  static String? _asTrimmedNullableString(dynamic value) {
    if (value == null) return null;
    final str = value.toString().trim();
    return str.isEmpty ? null : str;
  }
}

class UsersPageDto {
  const UsersPageDto({
    required this.users,
    required this.total,
    required this.skip,
    required this.limit,
  });

  final List<ContactDto> users;
  final int total;
  final int skip;
  final int limit;

  factory UsersPageDto.fromJson(Map<String, dynamic> json) {
    final rawList = json['users'];
    final parsed = <ContactDto>[];
    if (rawList is List) {
      for (final item in rawList) {
        final dto = ContactDto.tryFromJson(item);
        if (dto != null) {
          parsed.add(dto);
        }
      }
    }

    int parseInt(dynamic v, int fallback) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? fallback;
      return fallback;
    }

    return UsersPageDto(
      users: parsed,
      total: parseInt(json['total'], parsed.length),
      skip: parseInt(json['skip'], 0),
      limit: parseInt(json['limit'], parsed.length),
    );
  }
}

