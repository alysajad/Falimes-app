import 'dart:async';
import 'dart:convert';

import 'package:falimees/data/models.dart';
import 'package:falimees/data/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Snapshot;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final records in [false, true]) {
    for (final switchAccount in [false, true]) {
      test(
        '${records ? 'record' : 'entity'} page ${switchAccount ? 'discards old account data' : 'merges current data'}',
        () async {
          final pending = Completer<http.Response>();
          final started = Completer<void>();
          late http.Request received;
          final client = SupabaseClient(
            'https://fixture.invalid',
            'dummy-public-key',
            httpClient: MockClient((request) {
              expect(
                request.url.path,
                endsWith(records ? '/records_page' : '/entity_page'),
              );
              received = request;
              started.complete();
              return pending.future;
            }),
          );
          final store = FalimeesStore(client);
          final table = records ? 'records' : 'profiles';
          store.snapshot = Snapshot({
            table: <JsonRow>[],
            'profile': {'id': 'staff', 'role': 'manager'},
          });
          final load = records
              ? store.loadMore('ticket')
              : store.loadEntity(table);
          await started.future;
          if (switchAccount) {
            // The real sign-out path clears state before the next account arrives.
            await store.signOut();
            store.snapshot = Snapshot({
              table: <JsonRow>[],
              'profile': {'id': 'resident', 'role': 'resident'},
            });
          }
          pending.complete(
            http.Response(
              jsonEncode([
                {
                  'id': 'staff-private-row',
                  'kind': 'ticket',
                  'title': 'Dummy staff record',
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
              request: received,
            ),
          );
          await load;
          expect(
            store.snapshot!.rows(table),
            switchAccount ? isEmpty : hasLength(1),
          );
          store.dispose();
          await client.dispose();
        },
      );
    }
  }
}
