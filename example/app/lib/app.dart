import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'router.dart';

/// The root widget. Expects the app-lifetime dependencies to be registered
/// (see `registerAppDependencies`).
class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  late final GoRouter _router = createRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Multistep flow',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
    routerConfig: _router,
  );
}
