import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Phase-1 initial languages that have ARB files. The remaining launch
/// languages (fr, es, de, tr, pt, ru, zh, ja, hi) are added as ARB files in
/// Phase 8 without code changes.
const supportedLocales = [Locale('ar'), Locale('en')];

/// null = follow the device locale.
final localeProvider = StateProvider<Locale?>((ref) => null);
