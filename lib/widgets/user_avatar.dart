import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/models.dart';
import '../services/account_db.dart';

/// Profile photos kept in memory, so the avatar doesn't download again on every screen.
class UserPhotoCache {
  UserPhotoCache._();
  static final _cache = <String, Uint8List?>{};
  static final _pending = <String, Future<Uint8List?>>{};

  static String key(String uid, int version) => '$uid@$version';
  static Uint8List? cached(String uid, int version) => _cache[key(uid, version)];
  static void remember(String uid, int version, Uint8List bytes) => _cache[key(uid, version)] = bytes;

  static Future<Uint8List?> load(String uid, int version) {
    final k = key(uid, version);
    if (_cache.containsKey(k)) return Future.value(_cache[k]);
    return _pending[k] ??= AccountDb.instance.userPhoto(uid).then((b) {
      _cache[k] = b;
      _pending.remove(k);
      return b;
    }).catchError((Object _) {
      _pending.remove(k);
      return null;
    });
  }
}

/// Round avatar: the user's photo when they uploaded one, otherwise their initials.
class UserAvatar extends StatefulWidget {
  const UserAvatar(this.user, {super.key, this.size = 60});
  final AppUser? user;
  final double size;

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(UserAvatar old) {
    super.didUpdateWidget(old);
    if (old.user?.uid != widget.user?.uid || old.user?.photoVersion != widget.user?.photoVersion) _load();
  }

  void _load() {
    final u = widget.user;
    if (u == null || u.photoVersion <= 0) {
      _bytes = null;
      return;
    }
    _bytes = UserPhotoCache.cached(u.uid, u.photoVersion);
    if (_bytes != null) return;
    UserPhotoCache.load(u.uid, u.photoVersion).then((b) {
      if (mounted && widget.user?.uid == u.uid) setState(() => _bytes = b);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    if (_bytes != null) {
      return ClipOval(child: Image.memory(_bytes!, width: s, height: s, fit: BoxFit.cover, gaplessPlayback: true));
    }
    return Container(
      width: s,
      height: s,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: K.crimson, shape: BoxShape.circle),
      child: Text(widget.user?.initials ?? 'K',
          style: TextStyle(color: K.white, fontSize: s * 0.36, fontWeight: FontWeight.w800)),
    );
  }
}
