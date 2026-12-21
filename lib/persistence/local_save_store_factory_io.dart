import 'file_save_store.dart';
import 'save_repository.dart';

/// Creates a filesystem-backed two-slot atomic [FileSaveStore] on mobile and
/// desktop platforms.
LocalSaveStore createLocalSaveStore() => FileSaveStore();
