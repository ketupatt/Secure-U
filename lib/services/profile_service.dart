import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Profile photo, kept in the private "avatars" bucket.
class ProfileService {
  static SupabaseClient get _db => Supabase.instance.client;
  static String get _path => '${_db.auth.currentUser!.id}/avatar';

  static Future<void> uploadPhoto(Uint8List bytes, String type) async {
    await _db.storage
        .from('avatars')
        .uploadBinary(
          _path,
          bytes,
          fileOptions: FileOptions(contentType: type, upsert: true),
        );
    await _db.auth.updateUser(UserAttributes(data: {'has_avatar': true}));
  }

  static Future<Uint8List?> downloadPhoto() async {
    if (_db.auth.currentUser?.userMetadata?['has_avatar'] != true) return null;
    return _db.storage.from('avatars').download(_path);
  }

  static Future<void> removePhoto() async {
    await _db.storage.from('avatars').remove([_path]);
    await _db.auth.updateUser(UserAttributes(data: {'has_avatar': false}));
  }

  /// Deletes the account. The database function "delete_my_account" removes
  /// the login and keeps past reports without the person's name or contact.
  static Future<void> deleteAccount() async {
    try {
      await _db.storage.from('avatars').remove([_path]);
    } catch (_) {} // no photo is fine
    await _db.rpc('delete_my_account');
    try {
      await _db.auth.signOut();
    } catch (_) {} // the session is already gone on the server
  }
}
