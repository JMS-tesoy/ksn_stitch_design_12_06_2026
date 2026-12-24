import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/config/supabase_config.dart';

void main() {
  group('SupabaseConfig.validate', () {
    test('accepts a complete https configuration', () {
      expect(
        SupabaseConfig.validate(
          url: 'https://example.supabase.co',
          anonKey: 'anon-key',
        ),
        isNull,
      );
    });

    test('reports a missing URL', () {
      expect(
        SupabaseConfig.validate(url: ' ', anonKey: 'anon-key'),
        contains('SUPABASE_URL'),
      );
    });

    test('reports a malformed URL', () {
      expect(
        SupabaseConfig.validate(url: 'not-a-url', anonKey: 'anon-key'),
        contains('valid http(s) URL'),
      );
    });

    test('reports a missing anon key', () {
      expect(
        SupabaseConfig.validate(
          url: 'https://example.supabase.co',
          anonKey: '  ',
        ),
        contains('SUPABASE_ANON_KEY'),
      );
    });
  });
}
