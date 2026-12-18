
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();

  static const _url = String.fromEnvironment('SUPABASE_URL');
  static const _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get hasConfiguration => _url.trim().isNotEmpty && _key.trim().isNotEmpty;

  static Future<void> initialize() async {
    final supabaseUrl = _url.trim();
    final supabasePublishableKey = _key.trim();

    if (supabaseUrl.isEmpty || supabasePublishableKey.isEmpty) {
      throw StateError(
        'Supabase credentials are missing. '
            'Provide SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY.',
      );
    }

    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
  }

  static SupabaseClient get client => Supabase.instance.client;
}
