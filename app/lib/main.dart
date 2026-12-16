import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/data/flashcard_store.dart';
import 'core/data/learner_store.dart';
import 'core/data/library_repository.dart';
import 'services/story_audio.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final learner = await LearnerStore.load();
  final flashcards = FlashcardStore(FileFlashcardPersistence());
  await flashcards.load();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: learner),
        ChangeNotifierProvider.value(value: flashcards),
        Provider(create: (_) => LibraryRepository()),
        // Story read-aloud: the mp3 ships with the app.
        Provider<StoryAudioLoader>(create: (_) => StoryAudioLoader()),
      ],
      child: const DongpoApp(),
    ),
  );
}
