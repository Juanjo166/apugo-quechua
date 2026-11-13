import 'rewards_trial_storage_android.dart'
    if (dart.library.js_interop) 'rewards_trial_storage_web.dart' as platform;
import 'rewards_trial_storage_port.dart';

TrialJournalStorage createTrialJournalStorage() => platform.createStorage();
