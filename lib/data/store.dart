import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Snapshot;
import 'package:uuid/uuid.dart';

import '../shared/push_notifications.dart';
import '../app/release_config.dart';
import 'calendar.dart';
import 'models.dart';
import 'demo.dart';

class FalimeesStore extends ChangeNotifier {
  FalimeesStore(this.client, {this.demoEnabled = ReleaseConfig.demoEnabled}) {
    _accountId = client?.auth.currentUser?.id;
    if (client != null) {
      _subscription = client!.auth.onAuthStateChange.listen((event) {
        final nextAccount = event.session?.user.id;
        if (nextAccount != _accountId) {
          ++_generation;
          _accountId = nextAccount;
          snapshot = null;
          sessionProfile = null;
          mfaSecret = null;
          mfaFactor = null;
          passwordRecovery = false;
          _pushStarted = false;
          unawaited(push.stop());
        }
        if (event.event == AuthChangeEvent.passwordRecovery) {
          passwordRecovery = true;
        }
        if (!demo) unawaited(refresh());
      });
    }
  }
  final SupabaseClient? client;
  final bool demoEnabled;
  bool get pushEnabled => ReleaseConfig.pushEnabled;
  StreamSubscription<AuthState>? _subscription;
  final PushNotifications push = PushNotifications();
  final DemoDatabase demoDb = DemoDatabase();
  bool demo = false, loading = false, passwordRecovery = false;
  String? error, mfaSecret, mfaFactor;
  String? _accountId;
  JsonRow? sessionProfile;
  Snapshot? snapshot;
  String demoRole = 'resident';
  int _generation = 0;
  bool _disposed = false, _pushStarted = false;
  bool get configured => client != null;
  String get role => sessionProfile?['role'] ?? 'resident';
  bool get admin => role == 'admin';
  bool get staff => role != 'resident';
  bool get needsMfa => !demo && admin && sessionProfile?['assurance'] != 'aal2';
  bool get needsPassword =>
      !demo &&
      client?.auth.currentUser != null &&
      (passwordRecovery ||
          client!.auth.currentUser!.userMetadata?['password_set'] != true);
  bool get loggedIn => demo || client?.auth.currentSession != null;
  void changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    loading = true;
    error = null;
    changed();
    try {
      if (demo) {
        snapshot = Snapshot(demoDb.snapshot(demoRole));
        sessionProfile = snapshot!.profile;
      } else if (client?.auth.currentSession != null) {
        final raw = await client!.rpc('session_profile');
        if (generation != _generation) return;
        sessionProfile = raw == null ? null : Map<String, dynamic>.from(raw);
        if (sessionProfile == null) {
          throw Exception(
            'No active admission was found. Check the latest invitation or contact Falimees if your offer expired.',
          );
        }
        if (sessionProfile!['status'] != 'active') {
          throw Exception(
            'Your account is inactive. Contact Falimees administration.',
          );
        }
        if (!needsMfa) {
          final data = await client!.rpc('app_snapshot');
          if (generation != _generation) return;
          snapshot = Snapshot(Map<String, dynamic>.from(data));
          if (staff) {
            final desk = await client!.rpc('admission_desk');
            if (generation != _generation) return;
            snapshot!.data.addAll(Map<String, dynamic>.from(desk));
            final holds = {
              for (final h in snapshot!.rows('holds')) h['id']: h['booking_id'],
            };
            snapshot!.data['beds'] = [
              for (final bed in snapshot!.rows('beds'))
                if (holds.containsKey(bed['id']))
                  {...bed, 'occupancy': 'held', 'held_for': holds[bed['id']]}
                else
                  bed,
            ];
            final operations = await client!.rpc('operations_status');
            if (generation != _generation) return;
            snapshot!.data['operations_status'] = operations;
          }
          if (pushEnabled && !_pushStarted && !kIsWeb) {
            _pushStarted = true;
            unawaited(_resumePush());
          }
        } else {
          snapshot = null;
        }
      } else {
        snapshot = null;
        sessionProfile = null;
      }
    } catch (e) {
      if (generation == _generation) {
        error = readableError(e);
        snapshot = null;
      }
    } finally {
      if (generation == _generation) {
        loading = false;
        changed();
      }
    }
  }

  // Poll only the admission queues while staff are viewing them. Fetch the
  // full operational snapshot only when an approval, hold or booking changed.
  Future<void> refreshDesk() async {
    final generation = _generation;
    if (client == null || demo || !staff || snapshot == null || loading) return;
    try {
      final next = await client!.rpc('admission_desk');
      if (generation != _generation || snapshot == null) return;
      if (['applications', 'holds'].any(
        (key) => jsonEncode(next[key]) != jsonEncode(snapshot!.data[key]),
      )) {
        await refresh();
      }
    } catch (_) {
      // Keep the last confirmed snapshot. Manual refresh exposes network errors.
    }
  }

  Future<void> signIn(String email, String password) async {
    if (client == null) {
      throw Exception(
        'Configure Supabase before signing in. You can explore the separate demo.',
      );
    }
    demo = false;
    await client!.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    await refresh();
  }

  Future<void> resetPassword(String email) async {
    if (client == null) throw Exception('Supabase is not configured.');
    await client!.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: kIsWeb
          ? Uri.base.origin
          : 'com.falimees.app://login-callback',
    );
  }

  Future<void> setPassword(String password) async {
    if (password.length < 12) throw Exception('Use at least 12 characters.');
    await client!.auth.updateUser(
      UserAttributes(password: password, data: {'password_set': true}),
    );
    passwordRecovery = false;
    await refresh();
  }

  Future<void> prepareMfa() async {
    final factors = await client!.auth.mfa.listFactors();
    if (factors.totp.isNotEmpty) {
      mfaFactor = factors.totp.first.id;
      mfaSecret = null;
    } else {
      final enrolled = await client!.auth.mfa.enroll(
        factorType: FactorType.totp,
        friendlyName: 'Falimees authenticator',
      );
      mfaFactor = enrolled.id;
      mfaSecret = enrolled.totp?.secret;
    }
    changed();
  }

  Future<void> verifyMfa(String code) async {
    if (mfaFactor == null) await prepareMfa();
    await client!.auth.mfa.challengeAndVerify(
      factorId: mfaFactor!,
      code: code.trim(),
    );
    mfaSecret = null;
    await refresh();
  }

  Future<void> _resumePush() async {
    final owner = client?.auth.currentUser?.id;
    try {
      await push.resume(
        register: (token) async {
          if (!demo && loggedIn && owner == client?.auth.currentUser?.id) {
            await command('device.register', {'token': token});
          }
        },
        refresh: refresh,
      );
    } catch (_) {
      /* In-app inbox remains available without device configuration. */
    }
  }

  Future<void> enablePush() async {
    if (!pushEnabled) {
      throw Exception(
        'Device alerts are not enabled in this build. Your in-app inbox is available.',
      );
    }
    if (demo) {
      throw Exception(
        'Push notifications are available after signing in to a real account.',
      );
    }
    final owner = client?.auth.currentUser?.id;
    await push.enable(
      register: (token) async {
        if (!demo && owner != null && owner == client?.auth.currentUser?.id) {
          await command('device.register', {'token': token});
        }
      },
      refresh: refresh,
    );
  }

  Future<void> enterDemo(String selectedRole) async {
    if (!demoEnabled ||
        !['resident', 'manager', 'admin'].contains(selectedRole)) {
      throw StateError('Demo access is not enabled.');
    }
    demo = true;
    demoRole = selectedRole;
    passwordRecovery = false;
    await refresh();
  }

  Future<void> signOut() async {
    // Invalidate pending reads immediately, before any network cleanup.
    ++_generation;
    snapshot = null;
    sessionProfile = null;
    loading = false;
    changed();
    if (!demo && client?.auth.currentSession != null) {
      try {
        if (push.token != null) {
          await client!.rpc(
            'app_command',
            params: {
              'p_action': 'device.remove',
              'p_payload': {'token': push.token},
              'p_request_id': const Uuid().v4(),
            },
          );
        }
      } catch (_) {
        /* Logout must still work when offline. */
      }
      await push.unregister();
      _pushStarted = false;
      await client!.auth.signOut(scope: SignOutScope.local);
    }
    demo = false;
    ++_generation;
    snapshot = null;
    sessionProfile = null;
    mfaSecret = null;
    mfaFactor = null;
    passwordRecovery = false;
    error = null;
    changed();
  }

  Future<JsonRow> command(
    String action,
    JsonRow payload, {
    String? requestId,
  }) async {
    if (demo) {
      final result = demoDb.command(demoRole, action, payload);
      await refresh();
      return result;
    }
    if (client == null) throw Exception('Not connected.');
    final response = await client!.rpc(
      'app_command',
      params: {
        'p_action': action,
        'p_payload': payload,
        'p_request_id': requestId ?? const Uuid().v4(),
      },
    );
    await refresh();
    return Map<String, dynamic>.from(response);
  }

  Future<JsonRow> api(String action, JsonRow payload) async {
    if (client == null) throw Exception('Not connected.');
    final response = await client!.functions.invoke(
      'api',
      body: {'action': action, ...payload},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    if (data['error'] != null) throw Exception(data['error']);
    return data;
  }

  bool get sampleCatalogue => demo || (client == null && demoEnabled);
  Future<List<JsonRow>> catalogue() async {
    if (sampleCatalogue) return demoDb.catalogue();
    if (client == null) {
      throw Exception('Hostel search is unavailable. Please contact support.');
    }
    final items = await client!.rpc('hostel_catalogue');
    return [for (final item in items) Map<String, dynamic>.from(item)];
  }

  Future<JsonRow> admission(String op, JsonRow values) async {
    final JsonRow result;
    if (sampleCatalogue) {
      result = demoDb.admission(op, values, demoRole);
    } else if (client == null) {
      throw Exception('Admissions are unavailable.');
    } else if (op == 'apply') {
      result = await api('apply', values);
    } else if (op == 'respond') {
      result = {
        'status': await client!.rpc('application_response', params: values),
      };
    } else {
      result = Map<String, dynamic>.from(
        await client!.rpc('admission_action', params: {'op': op, 'p': values}),
      );
    }
    if (result['error'] != null) throw Exception(result['error']);
    if (staff) await refresh();
    return result;
  }

  Future<void> invite(JsonRow payload) async {
    if (!admin || !['manager', 'admin'].contains(payload['role'])) {
      throw Exception('Only administrators can invite staff.');
    }
    if (demo) {
      demoDb.invite(payload);
      await refresh();
      return;
    }
    await api('invite', payload);
    await refresh();
  }

  Future<String> upload(String purpose, String parent, Uint8List bytes) async {
    if (demo) {
      final id = demoDb.upload(demoRole, purpose, parent, bytes);
      await refresh();
      return id;
    }
    final result = await api('upload', {
      'purpose': purpose,
      'parent_id': parent,
      'image': base64Encode(bytes),
    });
    await refresh();
    return result['id'] as String;
  }

  Future<Uint8List> readMedia(String id) async {
    if (demo) return demoDb.media[id]!;
    final data = await api('read_media', {'id': id});
    return base64Decode(data['image'] as String);
  }

  Future<List<JsonRow>> report(
    String from,
    String to,
    String? property, {
    bool export = false,
  }) async {
    checkReportRange(from, to, DateTime.now());
    if (demo) return demoDb.report(demoRole, property, from, to);
    final data = await client!.rpc(
      export ? 'report_export' : 'report_summary',
      params: {'p_from': from, 'p_to': to, 'p_property': property},
    );
    return (data as List).map((x) => Map<String, dynamic>.from(x)).toList();
  }

  Future<JsonRow> activity(String from, String to, String? property) async {
    checkReportRange(from, to, DateTime.now());
    if (demo) return {'months': [], 'managers': []};
    return Map<String, dynamic>.from(
      await client!.rpc(
        'report_activity',
        params: {'p_from': from, 'p_to': to, 'p_property': property},
      ),
    );
  }

  Future<void> loadEntity(String table) async {
    if (demo || snapshot == null) return;
    final generation = _generation;
    final target = snapshot!;
    final existing = target.rows(table);
    final page = await client!.rpc(
      'entity_page',
      params: {'p_table': table, 'p_offset': existing.length},
    );
    if (_disposed ||
        generation != _generation ||
        !identical(target, snapshot)) {
      return;
    }
    final ids = existing.map((e) => e['id']).toSet();
    for (final row in page as List) {
      if (ids.add(row['id'])) existing.add(Map<String, dynamic>.from(row));
    }
    snapshot!.data[table] = existing;
    changed();
  }

  Future<void> loadMore(String kind) async {
    if (demo || snapshot == null) return;
    final generation = _generation;
    final target = snapshot!;
    final existing = snapshot?.records(kind).length ?? 0;
    final data = await client!.rpc(
      'records_page',
      params: {'p_kind': kind, 'p_offset': existing},
    );
    if (_disposed ||
        generation != _generation ||
        !identical(target, snapshot)) {
      return;
    }
    final rows = target.rows('records');
    final ids = rows.map((r) => r['id']).toSet();
    for (final row in data as List) {
      if (ids.add(row['id'])) rows.add(Map<String, dynamic>.from(row));
    }
    snapshot!.data['records'] = rows;
    changed();
  }

  @override
  void dispose() {
    ++_generation;
    _disposed = true;
    _subscription?.cancel();
    unawaited(push.stop());
    super.dispose();
  }
}
