import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/providers.dart';
import '../../domain/entities/contact.dart';
import '../providers/contacts_providers.dart';
import '../widgets/contact_avatar.dart';
import '../widgets/delete_confirmation_dialog.dart';
import '../widgets/sync_status_badge.dart';

class ContactDetailScreen extends ConsumerWidget {
  const ContactDetailScreen({super.key, required this.localId});

  final String localId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contactAsync = ref.watch(contactDetailStreamProvider(localId));

    ref.listen<AsyncValue<Contact?>>(
      contactDetailStreamProvider(localId),
      (prev, next) {
        if (next is AsyncData<Contact?> && next.value == null && context.mounted) {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/');
          }
        }
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Contact Details'),
        actions: contactAsync.maybeWhen(
          data: (contact) => contact == null
              ? null
              : [
                  IconButton(
                    tooltip: 'Edit contact',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () =>
                        context.push('/contact/${contact.localId}/edit'),
                  ),
                  IconButton(
                    tooltip: 'Delete contact',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () async {
                      final confirmed = await showDeleteConfirmationDialog(
                        context,
                        contactName: contact.fullName,
                      );
                      if (!confirmed) return;
                      await ref
                          .read(deleteContactUseCaseProvider)
                          .call(contact.localId);
                    },
                  ),
                ],
          orElse: () => null,
        ),
      ),
      body: SafeArea(
        child: contactAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Error: $err')),
          data: (contact) {
            if (contact == null) {
              return const SizedBox.shrink();
            }
            return _DetailBody(contact: contact);
          },
        ),
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.contact});

  final Contact contact;

  String? _str(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty || s == 'null' ? null : s;
  }

  Future<void> _launchAction(
    BuildContext context,
    Uri uri,
    String failureMessage,
  ) async {
    var launched = false;
    try {
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri);
      }
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extras = contact.additionalData;
    final phone = _str(contact.phone);
    final email = _str(contact.email);

    final company = extras['company'] is Map<String, dynamic>
        ? extras['company'] as Map<String, dynamic>
        : null;
    final address = extras['address'] is Map<String, dynamic>
        ? extras['address'] as Map<String, dynamic>
        : null;
    final hair = extras['hair'] is Map<String, dynamic>
        ? extras['hair'] as Map<String, dynamic>
        : null;

    final formattedAddress = address == null
        ? null
        : [
            _str(address['address']),
            _str(address['city']),
            _str(address['state']),
            _str(address['postalCode']),
            _str(address['country']),
          ].whereType<String>().join(', ');

    final formattedHair = hair == null
        ? null
        : [_str(hair['color']), _str(hair['type'])]
            .whereType<String>()
            .join(' · ');

    final contactRows = <_InfoItem>[
      if (_str(contact.email) != null)
        _InfoItem(Icons.email_outlined, 'Email', _str(contact.email)!),
      if (_str(contact.phone) != null)
        _InfoItem(Icons.phone_outlined, 'Phone', _str(contact.phone)!),
      if (_str(extras['username']) != null)
        _InfoItem(Icons.alternate_email_rounded, 'Username',
            _str(extras['username'])!),
      if (formattedAddress != null && formattedAddress.isNotEmpty)
        _InfoItem(Icons.location_on_outlined, 'Address', formattedAddress),
    ];

    final workRows = <_InfoItem>[
      if (company != null && _str(company['name']) != null)
        _InfoItem(Icons.business_outlined, 'Company', _str(company['name'])!),
      if (company != null && _str(company['title']) != null)
        _InfoItem(Icons.badge_outlined, 'Title', _str(company['title'])!),
      if (company != null && _str(company['department']) != null)
        _InfoItem(Icons.apartment_outlined, 'Department',
            _str(company['department'])!),
      if (_str(extras['university']) != null)
        _InfoItem(
            Icons.school_outlined, 'University', _str(extras['university'])!),
      if (_str(extras['role']) != null)
        _InfoItem(Icons.security_outlined, 'Role', _str(extras['role'])!),
    ];

    final personalRows = <_InfoItem>[
      if (_str(extras['maidenName']) != null)
        _InfoItem(Icons.person_outline, 'Maiden name',
            _str(extras['maidenName'])!),
      if (_str(extras['age']) != null)
        _InfoItem(Icons.cake_outlined, 'Age', _str(extras['age'])!),
      if (_str(extras['birthDate']) != null)
        _InfoItem(
            Icons.calendar_today_outlined, 'Birth date', _str(extras['birthDate'])!),
      if (_str(extras['gender']) != null)
        _InfoItem(Icons.wc_outlined, 'Gender', _str(extras['gender'])!),
      if (_str(extras['bloodGroup']) != null)
        _InfoItem(Icons.bloodtype_outlined, 'Blood group',
            _str(extras['bloodGroup'])!),
      if (_str(extras['height']) != null)
        _InfoItem(Icons.height_rounded, 'Height', '${_str(extras['height'])} cm'),
      if (_str(extras['weight']) != null)
        _InfoItem(Icons.monitor_weight_outlined, 'Weight',
            '${_str(extras['weight'])} kg'),
      if (_str(extras['eyeColor']) != null)
        _InfoItem(Icons.visibility_outlined, 'Eye color',
            _str(extras['eyeColor'])!),
      if (formattedHair != null && formattedHair.isNotEmpty)
        _InfoItem(Icons.face_retouching_natural, 'Hair', formattedHair),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  ContactAvatar(
                    initials: contact.initials,
                    fullName: contact.fullName,
                    imageUrl: contact.image,
                    radius: 44,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    contact.fullName,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  SyncStatusBadge(status: contact.syncStatus, compact: false),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _QuickActionRow(
            onCall: phone == null
                ? null
                : () => _launchAction(
                      context,
                      Uri(scheme: 'tel', path: phone),
                      'No phone app available to place a call',
                    ),
            onEmail: email == null
                ? null
                : () => _launchAction(
                      context,
                      Uri(scheme: 'mailto', path: email),
                      'No email app available to send an email',
                    ),
          ),
          if (contactRows.isNotEmpty) ...[
            const SizedBox(height: 12),
            _InfoSectionCard(title: 'Contact Info', items: contactRows),
          ],
          if (workRows.isNotEmpty) ...[
            const SizedBox(height: 12),
            _InfoSectionCard(title: 'Work & Education', items: workRows),
          ],
          if (personalRows.isNotEmpty) ...[
            const SizedBox(height: 12),
            _InfoSectionCard(title: 'Personal Details', items: personalRows),
          ],
        ],
      ),
    );
  }
}

class _QuickActionRow extends StatelessWidget {
  const _QuickActionRow({
    required this.onCall,
    required this.onEmail,
  });

  final VoidCallback? onCall;
  final VoidCallback? onEmail;

  @override
  Widget build(BuildContext context) {
    final buttonStyle = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );

    return Row(
      children: [
        Expanded(
          child: FilledButton.tonalIcon(
            style: buttonStyle,
            onPressed: onCall,
            icon: const Icon(Icons.call_outlined, size: 20),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Call', maxLines: 1),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.tonalIcon(
            style: buttonStyle,
            onPressed: onEmail,
            icon: const Icon(Icons.mail_outline, size: 20),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Email', maxLines: 1),
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoItem {
  const _InfoItem(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;
}

class _InfoSectionCard extends StatelessWidget {
  const _InfoSectionCard({required this.title, required this.items});

  final String title;
  final List<_InfoItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const Divider(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    items[i].icon,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          items[i].value,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

