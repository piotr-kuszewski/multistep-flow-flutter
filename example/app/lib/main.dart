import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import 'app.dart';
import 'di/app_config.dart';
import 'di/app_dependencies.dart';

void main() {
  registerAppDependencies(GetIt.I, const AppConfig());
  runApp(const ExampleApp());
}
