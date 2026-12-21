import 'key_value_save_store.dart';
import 'save_repository.dart';

/// Creates an in-memory [LocalSaveStore] fallback when neither `dart:io` nor
/// browser `localStorage` is available.
LocalSaveStore createLocalSaveStore() =>
    KeyValueSaveStore(InMemoryKeyValueStorage());
