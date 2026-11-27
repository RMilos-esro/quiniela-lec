import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

GoRouter createAppRouter({required Widget home}) {
  return GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => home,
      ),
    ],
  );
}
