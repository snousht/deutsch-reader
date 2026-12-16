import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/lexicon.dart';
import '../models/story.dart';

/// The story library. Stories ship with the app as assets (`assets/library/index.json` and one
/// `<id>.json` per story); new stories arrive as app updates. Everything works offline.
class LibraryRepository {
  LibraryRepository({
    Future<String> Function(String path)? assetLoader,
    Future<Lexicon> Function()? lexicon,
  })  : _asset = assetLoader ?? rootBundle.loadString,
        _lexicon = lexicon ?? Lexicon.load;

  final Future<String> Function(String path) _asset;
  final Future<Lexicon> Function() _lexicon;

  final _mem = <String, Story>{};

  static bool _safeId(String id) => RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id);

  /// The stories listed in the bundled index. Malformed rows are skipped.
  Future<List<StorySummary>> index() async {
    try {
      final j = jsonDecode(await _asset('assets/library/index.json')) as Map<String, dynamic>;
      final out = <StorySummary>[];
      for (final s in j['stories'] as List) {
        try {
          out.add(StorySummary.fromJson(Map<String, dynamic>.from(s as Map)));
        } catch (_) {}
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<Story> story(String id) async {
    final hit = _mem[id];
    if (hit != null) return hit;
    if (!_safeId(id)) throw StateError('Story "$id" is not on the phone.');
    final lexicon = await _lexicon();
    final String raw;
    try {
      raw = await _asset('assets/library/$id.json');
    } catch (_) {
      throw StateError('Story "$id" is not on the phone.');
    }
    return _mem[id] = Story.fromJson(jsonDecode(raw) as Map<String, dynamic>, lexicon);
  }

  /// Same as [story]: every story is on the phone.
  Future<Story> storyOnPhone(String id) => story(id);
}
