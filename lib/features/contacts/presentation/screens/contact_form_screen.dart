import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/validators.dart';
import '../../domain/entities/contact.dart';
import '../providers/contacts_providers.dart';

class ContactFormScreen extends ConsumerStatefulWidget {
  const ContactFormScreen({super.key, this.localId});

  final String? localId;

  bool get isEditing => localId != null;

  @override
  ConsumerState<ContactFormScreen> createState() => _ContactFormScreenState();
}

class _ContactFormScreenState extends ConsumerState<ContactFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _prefilled = false;

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _prefillIfNeeded(Contact? contact) {
    if (_prefilled || contact == null) return;
    _prefilled = true;
    _firstNameCtrl.text = contact.firstName ?? '';
    _lastNameCtrl.text = contact.lastName ?? '';
    _emailCtrl.text = contact.email ?? '';
    _phoneCtrl.text = contact.phone ?? '';
  }

  Future<void> _onSubmit() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final saved = await ref.read(contactFormControllerProvider.notifier).submit(
          localId: widget.localId,
          firstName: _firstNameCtrl.text,
          lastName: _lastNameCtrl.text,
          email: _emailCtrl.text,
          phone: _phoneCtrl.text,
        );

    if (!mounted) return;
    if (saved != null) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/');
      }
    } else {
      final err = ref.read(contactFormControllerProvider).errorMessage;
      if (err != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(err)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(contactFormControllerProvider);

    if (widget.isEditing) {
      final contactAsync =
          ref.watch(contactDetailStreamProvider(widget.localId!));
      if (contactAsync.isLoading && !_prefilled) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit Contact')),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      _prefillIfNeeded(contactAsync.value);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Contact' : 'New Contact'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _firstNameCtrl,
                  enabled: !formState.isSaving,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'First name *',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: Validators.validateFirstName,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _lastNameCtrl,
                  enabled: !formState.isSaving,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Last name',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _emailCtrl,
                  enabled: !formState.isSaving,
                  textInputAction: TextInputAction.next,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email *',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: Validators.validateEmail,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phoneCtrl,
                  enabled: !formState.isSaving,
                  textInputAction: TextInputAction.done,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone *',
                    prefixIcon: Icon(Icons.phone_outlined),
                    hintText: '+1 555 010 9999',
                  ),
                  validator: Validators.validatePhone,
                  onFieldSubmitted: (_) {
                    if (!formState.isSaving) {
                      _onSubmit();
                    }
                  },
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: formState.isSaving ? null : _onSubmit,
                    child: formState.isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(widget.isEditing ? 'Save Changes' : 'Save Contact'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

