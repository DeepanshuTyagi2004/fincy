import 'dart:io';

import 'package:fincy_engine/src/parse/bundle.dart';

/// Raw text of the shipped parser bundle (path is relative to the package root).
String bundleJson() =>
    File('../../assets/parser/bundle.json').readAsStringSync();

ParserBundle loadBundle() => ParserBundle.fromJson(bundleJson());
