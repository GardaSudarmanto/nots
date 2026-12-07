import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Jam saat ini — di-override di test agar hasil deterministik.
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);
