import 'package:supabase_flutter/supabase_flutter.dart';

/// Your age group, as the server works it out from your birth date (which
/// nobody, you included, can read back). The Arena's rule, shared here.
class Safety {
  Safety._();
  static final instance = Safety._();

  static const minimumAge = 13;

  /// 'teen', 'adult', or null when there's no birth date on file yet.
  String? ageGroup;
  bool get isAdult => ageGroup == 'adult';

  SupabaseClient get _db => Supabase.instance.client;

  /// Throws if the server can't be reached, so a missing birth date is never
  /// mistaken for one that's there.
  Future<String?> load() async => ageGroup = await _db.rpc('my_age_group') as String?;

  Future<void> setBirthDate(DateTime birth) async =>
      ageGroup = await _db.rpc('set_birth_date', params: {'birth': isoDay(birth)}) as String?;
}

String isoDay(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Whole years old on [today].
int ageOn(DateTime birth, DateTime today) {
  var years = today.year - birth.year;
  if (today.month < birth.month || (today.month == birth.month && today.day < birth.day)) years--;
  return years;
}
