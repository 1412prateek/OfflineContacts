import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/contacts/presentation/screens/contact_detail_screen.dart';
import '../features/contacts/presentation/screens/contact_form_screen.dart';
import '../features/contacts/presentation/screens/contacts_home_screen.dart';
import '../features/contacts/presentation/screens/sync_status_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const ContactsHomeScreen(),
      ),
      GoRoute(
        path: '/contact/new',
        builder: (context, state) => const ContactFormScreen(),
      ),
      GoRoute(
        path: '/contact/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ContactDetailScreen(localId: id);
        },
      ),
      GoRoute(
        path: '/contact/:id/edit',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ContactFormScreen(localId: id);
        },
      ),
      GoRoute(
        path: '/sync',
        builder: (context, state) => const SyncStatusScreen(),
      ),
    ],
  );
});

