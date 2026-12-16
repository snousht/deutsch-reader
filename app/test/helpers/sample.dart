// The bundled sample story and lexicon, read straight from app/assets with synchronous file reads
// (asynchronous I/O never completes under fake async; see docs/TESTING.md).
import 'dart:convert';
import 'dart:io';

import 'package:deutsch_reader/core/data/library_repository.dart';
import 'package:deutsch_reader/core/models/lexicon.dart';
import 'package:deutsch_reader/core/models/story.dart';

const sampleId = 'brot-unter-wasser';

String readAsset(String path) => File(path).readAsStringSync();

Lexicon sampleLexicon() => Lexicon.parse(readAsset(Lexicon.asset));

Story sampleStory() =>
    Story.fromJson(jsonDecode(readAsset('assets/library/$sampleId.json')) as Map<String, dynamic>, sampleLexicon());

/// A repository over the real asset files.
LibraryRepository sampleRepo() {
  final lexicon = sampleLexicon();
  return LibraryRepository(
    assetLoader: (path) async => readAsset(path),
    lexicon: () async => lexicon,
  );
}
