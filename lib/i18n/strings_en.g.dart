///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'strings.g.dart';

// Path: <root>
class TranslationsEn extends Translations with BaseTranslations<AppLocale, Translations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	TranslationsEn({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  $meta = meta ?? TranslationMetadata(
		    locale: AppLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver) {
		super.$meta.setFlatMapFunction($meta.getTranslation); // copy base translations to super.$meta
		$meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <en>.
	@override final TranslationMetadata<AppLocale, Translations> $meta;

	/// Access flat map
	@override dynamic operator[](String key) => $meta.getTranslation(key) ?? super.$meta.getTranslation(key);

	late final TranslationsEn _root = this; // ignore: unused_field

	@override 
	TranslationsEn $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => TranslationsEn(meta: meta ?? this.$meta);

	// Translations
	@override late final _Translations$app$en app = _Translations$app$en._(_root);
	@override late final _Translations$portada$en portada = _Translations$portada$en._(_root);
	@override late final _Translations$auth$en auth = _Translations$auth$en._(_root);
	@override late final _Translations$security$en security = _Translations$security$en._(_root);
	@override late final _Translations$cloudSync$en cloudSync = _Translations$cloudSync$en._(_root);
	@override late final _Translations$account$en account = _Translations$account$en._(_root);
	@override late final _Translations$nav$en nav = _Translations$nav$en._(_root);
	@override late final _Translations$userMenu$en userMenu = _Translations$userMenu$en._(_root);
	@override late final _Translations$common$en common = _Translations$common$en._(_root);
	@override late final _Translations$sync$en sync = _Translations$sync$en._(_root);
	@override late final _Translations$dashboard$en dashboard = _Translations$dashboard$en._(_root);
	@override late final _Translations$projectCard$en projectCard = _Translations$projectCard$en._(_root);
	@override late final _Translations$projectModal$en projectModal = _Translations$projectModal$en._(_root);
	@override late final _Translations$participants$en participants = _Translations$participants$en._(_root);
	@override late final _Translations$participantModal$en participantModal = _Translations$participantModal$en._(_root);
	@override late final _Translations$participantCard$en participantCard = _Translations$participantCard$en._(_root);
	@override late final _Translations$gender$en gender = _Translations$gender$en._(_root);
	@override late final _Translations$roles$en roles = _Translations$roles$en._(_root);
	@override late final _Translations$status$en status = _Translations$status$en._(_root);
	@override late final _Translations$settings$en settings = _Translations$settings$en._(_root);
	@override late final _Translations$options$en options = _Translations$options$en._(_root);
	@override late final _Translations$days$en days = _Translations$days$en._(_root);
	@override late final _Translations$months$en months = _Translations$months$en._(_root);
	@override late final _Translations$congregation$en congregation = _Translations$congregation$en._(_root);
	@override late final _Translations$newCongregation$en newCongregation = _Translations$newCongregation$en._(_root);
	@override late final _Translations$invite$en invite = _Translations$invite$en._(_root);
	@override late final _Translations$picker$en picker = _Translations$picker$en._(_root);
	@override late final _Translations$preview$en preview = _Translations$preview$en._(_root);
	@override late final _Translations$export$en export = _Translations$export$en._(_root);
	@override late final _Translations$projectBar$en projectBar = _Translations$projectBar$en._(_root);
	@override late final _Translations$workspace$en workspace = _Translations$workspace$en._(_root);
	@override late final _Translations$relativeTime$en relativeTime = _Translations$relativeTime$en._(_root);
	@override late final _Translations$program$en program = _Translations$program$en._(_root);
	@override late final _Translations$rota$en rota = _Translations$rota$en._(_root);
	@override late final _Translations$programTypes$en programTypes = _Translations$programTypes$en._(_root);
	@override late final _Translations$positions$en positions = _Translations$positions$en._(_root);
	@override late final _Translations$groups$en groups = _Translations$groups$en._(_root);
}

// Path: app
class _Translations$app$en extends Translations$app$es {
	_Translations$app$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get brand => 'Agora';
	@override String get defaultProjectName => 'Program';
}

// Path: portada
class _Translations$portada$en extends Translations$portada$es {
	_Translations$portada$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get tagline => 'Your congregation\'s programs, assignments and brothers, organized with clarity.';
	@override String get createAccount => 'Create account';
	@override String get signIn => 'Sign in';
	@override String get noAccountTitle => 'Continue without an account';
	@override String get noAccountCaption => 'Only on this device';
	@override String get legal => 'Independent tool. Not affiliated with the Watch Tower Bible and Tract Society of Pennsylvania or its associated entities.';
	@override String get cloudUnavailable => 'The cloud is not configured on this install; you can use local mode.';
	@override String get cloudUnsupported => 'Cloud mode isn\'t available on this Mac (requires Apple developer signing); you can use local mode.';
}

// Path: auth
class _Translations$auth$en extends Translations$auth$es {
	_Translations$auth$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get chooseOther => 'Choose another mode';
	@override late final _Translations$auth$local$en local = _Translations$auth$local$en._(_root);
	@override late final _Translations$auth$cloudLock$en cloudLock = _Translations$auth$cloudLock$en._(_root);
	@override late final _Translations$auth$cloudVerify$en cloudVerify = _Translations$auth$cloudVerify$en._(_root);
	@override late final _Translations$auth$cloud$en cloud = _Translations$auth$cloud$en._(_root);
	@override late final _Translations$auth$reset$en reset = _Translations$auth$reset$en._(_root);
	@override late final _Translations$auth$keyError$en keyError = _Translations$auth$keyError$en._(_root);
}

// Path: security
class _Translations$security$en extends Translations$security$es {
	_Translations$security$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Security';
	@override String get desc => 'Local account protecting your encrypted data on this device.';
	@override String get changePassword => 'Change password';
	@override String get changePasswordDesc => 'Re-protect the encryption key with a new password.';
	@override String get change => 'Change';
	@override String get current => 'Current password';
	@override String get newPassword => 'New password';
	@override String get confirmNew => 'Confirm new password';
	@override String get wrongCurrent => 'The current password is not correct.';
	@override String get changed => 'Password updated.';
	@override String get lockNow => 'Lock now';
	@override String get lockNowDesc => 'Closes the local session; the password will be required again.';
	@override String get lockNowDescCloud => 'Locks the app; device unlock will be required to come back.';
	@override String get lock => 'Lock';
	@override String get descCloud => 'Protects access to the app on this device.';
	@override String get deviceUnlock => 'Device unlock';
	@override String get deviceUnlockDesc => 'Sign in with Touch ID, Face ID, fingerprint or the device passcode instead of your password.';
	@override String get deviceUnlockDescCloud => 'Asks for Touch ID, Face ID, fingerprint or the device passcode every time you open the app.';
	@override String get deviceUnlockPrompt => 'Confirm your identity to enable device unlock.';
	@override String get unlockPrompt => 'Unlock your Agora data.';
	@override String get deviceUnlockKeyMissing => 'Device unlock was turned off; sign in with your password and enable it again.';
}

// Path: cloudSync
class _Translations$cloudSync$en extends Translations$cloudSync$es {
	_Translations$cloudSync$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Cloud sync';
	@override String get desc => 'Your data is stored encrypted and restores itself when you sign in on any of your devices.';
	@override String get signedOut => 'Sign in to the cloud to enable syncing.';
	@override String get unknownError => 'Couldn\'t complete. Please try again.';
	@override String get ready => 'Sync is on';
	@override String get syncNow => 'Sync now';
	@override String get statusSyncing => 'Syncing…';
	@override String get statusOffline => 'Offline';
	@override String get statusError => 'Sync error';
	@override String lastSync({required Object when}) => 'Last sync: ${when}';
	@override String get neverSynced => 'Will sync automatically';
	@override String get errorPermission => 'You no longer have access to a congregation; your local data is kept.';
	@override String get errorOffline => 'Offline; will retry automatically.';
	@override String get errorUnknown => 'Something went wrong while syncing.';
	@override String get restoring => 'Restoring your data…';
	@override String restoringProgress({required Object done, required Object total}) => '${done} of ${total} congregations';
	@override String get restoreOffline => 'Offline. Your data will be restored when you reconnect.';
	@override String get restoreFailed => 'We couldn\'t read your congregations. Check your connection or sign in again.';
}

// Path: account
class _Translations$account$en extends Translations$account$es {
	_Translations$account$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Cloud account';
	@override String get desc => 'Optional identity for future sync. It does not replace the local password.';
	@override String get notConfigured => 'Cloud not configured';
	@override String get notConfiguredDesc => 'This install has no Firebase project: the app runs 100% locally.';
	@override String get signIn => 'Sign in';
	@override String get register => 'Create account';
	@override String get google => 'Continue with Google';
	@override String get or => 'or';
	@override String get email => 'Email';
	@override String get password => 'Password';
	@override String get signedInAs => 'Signed in';
	@override String get signOut => 'Sign out';
	@override String get localGateNote => 'Signing out of the cloud does not lock your local data; use Security → Lock now for that.';
	@override String get dangerZone => 'Danger zone';
	@override String get deleteAccount => 'Delete my account';
	@override String get deleteAccountDesc => 'Removes your cloud account and all data on this device.';
	@override String get deleteTitle => 'Delete my account';
	@override String get deleteWarning => 'Your cloud account and ALL data on this device will be deleted. This cannot be undone. Congregations where you are the only member are removed from the cloud; from the rest you simply leave.';
	@override String deleteBlocked({required Object congregations}) => 'You can\'t delete your account yet: you are the only admin of ${congregations}. Hand admin over to someone else or remove the other members first.';
	@override String get deleteReauthEmail => 'Confirm your password to continue.';
	@override String get deleteReauthGoogle => 'You\'ll be asked to sign in with Google again to confirm.';
	@override String get deleteConfirm => 'Delete my account';
	@override String get deleteError => 'Could not delete the account. Try again.';
	@override late final _Translations$account$errors$en errors = _Translations$account$errors$en._(_root);
}

// Path: nav
class _Translations$nav$en extends Translations$nav$es {
	_Translations$nav$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get home => 'Home';
	@override String get participants => 'Participants';
	@override String get groups => 'Groups';
	@override String get settings => 'Settings';
}

// Path: userMenu
class _Translations$userMenu$en extends Translations$userMenu$es {
	_Translations$userMenu$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get localProfile => 'Local profile';
	@override String get cloudAccount => 'Cloud account';
}

// Path: common
class _Translations$common$en extends Translations$common$es {
	_Translations$common$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get cancel => 'Cancel';
	@override String get delete => 'Delete';
	@override String get close => 'Close';
	@override String get back => 'Back';
	@override String get backToPanel => 'Back to dashboard';
	@override String get reminders => 'Reminders';
	@override String get understood => 'Got it';
	@override String get saveChanges => 'Save changes';
	@override String get searchParticipant => 'Search participant…';
	@override String get removeAssignment => 'Remove assignment';
	@override String get allFeminine => 'All';
	@override String get allMasculine => 'All';
	@override String get assigned => 'assigned';
	@override String get loading => 'Loading';
}

// Path: sync
class _Translations$sync$en extends Translations$sync$es {
	_Translations$sync$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get updating => 'Updating catalogs';
	@override String get updatingTip => 'Downloading the latest workbooks…';
	@override String get upToDate => 'Catalogs up to date';
	@override String get upToDateTip => 'Your workbooks are up to date.';
	@override String get missing => 'A workbook is missing';
	@override String get missingTip => 'The next workbook isn\'t available yet; it will be retried.';
	@override String get missingImportTip => 'A workbook is missing and the browser can\'t download it by itself. Tap to load it.';
}

// Path: dashboard
class _Translations$dashboard$en extends Translations$dashboard$es {
	_Translations$dashboard$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get greetingMorning => 'Good morning';
	@override String get greetingAfternoon => 'Good afternoon';
	@override String get greetingEvening => 'Good evening';
	@override String greetingNamed({required Object greeting, required Object name}) => '${greeting}, ${name}';
	@override String get subtitle => 'Your projects and to-dos';
	@override String get noCongregationTitle => 'No congregation yet';
	@override String get noCongregationMessage => 'Agora files programs, people and projects under a congregation. Create yours to get started.';
	@override String get noCongregationCta => 'Create congregation';
	@override String get youHave => 'You have';
	@override String get draftsOne => '1 project in progress';
	@override String draftsMany({required Object n}) => '${n} projects in progress';
	@override String get newProject => 'New project';
	@override String get allStatus => 'Any status';
	@override String get projects => 'Your projects';
	@override String get reminders => 'Reminders';
	@override String get seeAll => 'See all';
	@override String get continueWhere => 'Continue where you left off';
	@override String get continueCta => 'Continue';
	@override String assignmentsDone({required Object done, required Object total}) => '${done} of ${total} assignments complete';
	@override String get pending => 'Pending';
	@override String pendingItem({required Object n}) => '${n} pending assignments';
	@override String get openProject => 'Open project';
	@override String get resolvePending => 'Resolve pending';
	@override String get allDone => 'All caught up ✨';
}

// Path: projectCard
class _Translations$projectCard$en extends Translations$projectCard$es {
	_Translations$projectCard$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String edited({required Object label}) => 'Edited ${label}';
	@override String get editProject => 'Edit project';
}

// Path: projectModal
class _Translations$projectModal$en extends Translations$projectModal$es {
	_Translations$projectModal$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get newTitle => 'New project';
	@override String get editTitle => 'Edit project';
	@override String get desc => 'A project groups the weeks you want: a full month or a single week.';
	@override String get noNotebooks => 'No workbooks available yet.\nDownload them from the editor to create projects.';
	@override String get congregation => 'Congregation';
	@override String weeksToInclude({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Weeks to include · ${n} selected',
		other: 'Weeks to include · ${n} selected',
	);
	@override String get projectName => 'Project name';
	@override String get nameHint => 'e.g. May 2026';
	@override String get fromOtherNotebook => 'From another workbook · tap to remove';
	@override String get create => 'Create project';
	@override String get deleteTitle => 'Delete project?';
	@override String deleteConfirm({required Object name}) => '"${name}" will be deleted. This action cannot be undone.';
	@override String autoName({required num n, required Object base}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${base} · ${n} week',
		other: '${base} · ${n} weeks',
	);
}

// Path: participants
class _Translations$participants$en extends Translations$participants$es {
	_Translations$participants$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Participants';
	@override String get subtitle => 'People for the assignments';
	@override String get add => 'Add participant';
	@override String get emptyNoData => 'No participants yet.\nAdd the first one with "Add participant".';
	@override String get emptyNoResults => 'No results with those filters.';
	@override String get filterUngrouped => 'No group';
}

// Path: participantModal
class _Translations$participantModal$en extends Translations$participantModal$es {
	_Translations$participantModal$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get addTitle => 'Add participant';
	@override String get editTitle => 'Edit participant';
	@override String get desc => 'The privilege defines which parts can be assigned to them.';
	@override String get fullName => 'Name on the program';
	@override String get nameHint => 'e.g. Martin Salas';
	@override String get firstName => 'First name';
	@override String get lastName => 'Last name';
	@override String get congregation => 'Home congregation';
	@override String get originHint => 'Visitors only; empty = your congregation';
	@override String get isLabel => 'Is';
	@override String get male => 'Male';
	@override String get female => 'Female';
	@override String get privilege => 'Privilege';
	@override String get available => 'Available';
	@override String get availableDesc => 'Can receive assignments right now';
	@override String get deleteTitle => 'Delete permanently?';
	@override String deleteConfirm({required Object name}) => '${name} will be removed from the directory. This action cannot be undone. Assignments already written in programs are not affected.';
	@override String get roleDescPublisher => 'Takes part in "Apply Yourself to the Field Ministry" (everyone)';
	@override String get roleDescServant => 'Publisher + reading, prayer and some assignable parts';
	@override String get roleDescElder => 'Can receive any assignment in the program';
}

// Path: participantCard
class _Translations$participantCard$en extends Translations$participantCard$es {
	_Translations$participantCard$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get incomplete => 'Incomplete';
	@override String get genderUnspecified => 'Undefined';
}

// Path: gender
class _Translations$gender$en extends Translations$gender$es {
	_Translations$gender$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get male => 'Male';
	@override String get female => 'Female';
	@override String get unspecified => 'Unspecified';
}

// Path: roles
class _Translations$roles$en extends Translations$roles$es {
	_Translations$roles$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get elder => 'Elder';
	@override String get ministerialServant => 'Ministerial servant';
	@override String get publisher => 'Publisher';
	@override String get elderPlural => 'Elders';
	@override String get ministerialServantPlural => 'Ministerial servants';
	@override String get publisherPlural => 'Publishers';
}

// Path: status
class _Translations$status$en extends Translations$status$es {
	_Translations$status$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get draft => 'Draft';
	@override String get complete => 'Complete';
	@override String get exported => 'Exported';
	@override String get draftPlural => 'Drafts';
	@override String get completePlural => 'Complete';
	@override String get exportedPlural => 'Exported';
}

// Path: settings
class _Translations$settings$en extends Translations$settings$es {
	_Translations$settings$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Settings';
	@override String get subtitle => 'App and congregations';
	@override String get tabApp => 'App';
	@override String get tabCongregation => 'Congregation';
	@override String get appearance => 'Appearance';
	@override String get appearanceDesc => 'How the app looks on this device.';
	@override String get theme => 'Theme';
	@override String get themeDesc => 'Light, dark or follow the system';
	@override String get themeLight => 'Light';
	@override String get themeDark => 'Dark';
	@override String get themeSystem => 'System';
	@override String get general => 'General';
	@override String get generalDesc => 'Language and format.';
	@override String get appLanguage => 'App language';
	@override String get timeFormat => 'Time format';
	@override String get weekStart => 'Week starts on';
	@override String get pdfName => 'Name in PDFs';
	@override String get notificationsTitle => 'Notifications';
	@override String get notificationsDesc => 'Reminders generated by the app.';
	@override late final _Translations$settings$notif$en notif = _Translations$settings$notif$en._(_root);
	@override String get data => 'Data';
	@override String get dataDesc => 'Encrypted backup of your congregations, participants and programs. Also useful to move data between devices.';
	@override String get exportData => 'Export data';
	@override String get exportDataDesc => 'Generates a password-encrypted .agora file';
	@override String get export => 'Export';
	@override String get importData => 'Import data';
	@override String get importDataDesc => 'Restore and merge from an .agora file';
	@override String get import => 'Import';
	@override String get lastBackup => 'Last backup';
	@override String get noBackupsYet => 'No backups yet';
	@override String get catalogTitle => 'Meeting workbooks';
	@override String get catalogDesc => 'These download on their own. Refresh by hand if jw.org published a correction.';
	@override String get catalogRefresh => 'Refresh';
	@override String catalogRefreshed({required Object n}) => 'Catalog refreshed (${n} workbooks).';
	@override String get catalogRefreshFailed => 'Could not refresh. What you had is still there.';
	@override String get backupPasswordTitle => 'Backup password';
	@override String get backupPasswordDesc => 'Protects the file: it cannot be restored without it.';
	@override String get backupPasswordRepeat => 'Repeat the password';
	@override String get backupPasswordMismatch => 'The passwords do not match';
	@override String get backupImportPasswordDesc => 'The password the file was exported with.';
	@override String backupSaved({required Object path}) => 'Backup saved: ${path}';
	@override String get backupSharedMsg => 'Backup shared';
	@override String backupRestored({required Object n}) => 'Restore complete: ${n} records updated';
	@override String get backupWrongPassword => 'Wrong password';
	@override String get backupMalformed => 'The file is not a valid Agora backup';
	@override String get session => 'Session';
	@override String get sessionDesc => 'You are using the app in local mode on this device.';
	@override String get localMode => 'Local mode';
	@override String get localModeDesc => 'Data lives only on this device';
	@override String get catalogDescWeb => 'The browser cannot download them by itself. Load them from jw.org in two steps.';
}

// Path: options
class _Translations$options$en extends Translations$options$es {
	_Translations$options$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get timeFormat24 => '24-hour (18:00)';
	@override String get timeFormat12 => '12-hour (6:00 p.m.)';
	@override String get pdfNameFull => 'First and last name';
	@override String get pdfNameLastFirst => 'Last name, first name';
	@override String get pdfNameFirstOnly => 'First name only';
	@override String get meetingLangSpanish => 'Spanish';
	@override String get meetingLangSign => 'Sign language';
	@override String get meetingLangEnglish => 'English';
}

// Path: days
class _Translations$days$en extends Translations$days$es {
	_Translations$days$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get monday => 'Monday';
	@override String get tuesday => 'Tuesday';
	@override String get wednesday => 'Wednesday';
	@override String get thursday => 'Thursday';
	@override String get friday => 'Friday';
	@override String get saturday => 'Saturday';
	@override String get sunday => 'Sunday';
}

// Path: months
class _Translations$months$en extends Translations$months$es {
	_Translations$months$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get january => 'January';
	@override String get february => 'February';
	@override String get march => 'March';
	@override String get april => 'April';
	@override String get may => 'May';
	@override String get june => 'June';
	@override String get july => 'July';
	@override String get august => 'August';
	@override String get september => 'September';
	@override String get october => 'October';
	@override String get november => 'November';
	@override String get december => 'December';
}

// Path: congregation
class _Translations$congregation$en extends Translations$congregation$es {
	_Translations$congregation$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get dataTitle => 'Congregation details';
	@override String get dataDesc => 'Used in the header of the programs.';
	@override String get name => 'Name';
	@override String get number => 'Number';
	@override String get defaultName => 'My congregation';
	@override String get meetingLanguage => 'Meeting language';
	@override String workbookReady({required Object language}) => 'Workbook available in ${language}.';
	@override String workbookDownloading({required Object language}) => 'Downloading the ${language} workbook…';
	@override String workbookUnavailable({required Object language}) => 'No ${language} workbook yet. It will be retried once you are online.';
	@override String get scheduleTitle => 'Meeting schedule';
	@override String get scheduleDesc => 'Each part\'s time is calculated from here.';
	@override String get weekdayDay => 'Midweek · day';
	@override String get weekdayTime => 'Midweek · time';
	@override String get weekendDay => 'Weekend · day';
	@override String get weekendTime => 'Weekend · time';
	@override String get auxRoom => 'Auxiliary classroom';
	@override String get auxRoomDesc => 'Enable a second classroom for students by default';
	@override String get usersTitle => 'Users with access';
	@override String get usersDesc => 'Who can view or edit this congregation\'s projects.';
	@override String get noUsers => 'No invited users yet.';
	@override String get inviteUser => 'Invite user';
	@override String get empty => 'No congregations yet.\nCreate the first one with "New congregation".';
	@override String get newCongregation => 'New congregation';
	@override String get joinWithCode => 'Join with a code';
	@override String get you => 'you';
	@override String get roleAdmin => 'Admin';
	@override String get roleEditor => 'Editor';
	@override String get roleViewer => 'Read-only';
	@override String get editAccess => 'Change permissions';
	@override String get revoke => 'Remove access';
	@override String get revokeTitle => 'Remove access';
	@override String revokeConfirm({required Object name}) => '${name} will stop receiving changes. A new key is generated for everyone else and pending invitations are cancelled. Whatever they already downloaded stays on their device.';
	@override String get lastAdmin => 'At least one person must keep administration rights.';
	@override String get readOnly => 'You have read-only access to this congregation.';
	@override String get membersError => 'Could not load the member list.';
	@override String get pendingLabel => 'Pending invitations';
	@override String get deleteCloud => 'Delete cloud data';
	@override String get deleteCloudTitle => 'Delete cloud data';
	@override String get deleteCloudConfirm => 'This congregation\'s cloud space will be deleted and ALL other members will lose access. Your local data is kept. This cannot be undone.';
	@override String get deleteCloudButton => 'Delete from the cloud';
	@override String get deleteCloudError => 'Could not delete the cloud data.';
}

// Path: newCongregation
class _Translations$newCongregation$en extends Translations$newCongregation$es {
	_Translations$newCongregation$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'New congregation';
	@override String get desc => 'You will be its administrator. You can invite users afterwards.';
	@override String get create => 'Create congregation';
	@override String get name => 'Name';
	@override String get nameHint => 'e.g. Northern Gardens';
	@override String get number => 'Number';
	@override String get numberHint => 'e.g. 152423';
}

// Path: invite
class _Translations$invite$en extends Translations$invite$es {
	_Translations$invite$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Invite to the congregation';
	@override String get desc => 'Generate a code and share it over a private channel. It works once.';
	@override String get create => 'Create code';
	@override String get capabilities => 'Permissions';
	@override String get capabilitiesDesc => 'What the person using this code will be able to do.';
	@override String get capAdmin => 'Administer';
	@override String get capAdminDesc => 'Members, invitations and congregation details.';
	@override String get capPeople => 'Participants';
	@override String get capPeopleDesc => 'Edit the people directory.';
	@override String get capPrograms => 'Programs';
	@override String get capProgramsDesc => 'Create and edit projects and assignments.';
	@override String get codeTitle => 'Invitation code';
	@override String get codeDesc => 'Valid for 7 days and single-use. Whoever holds it can read this congregation\'s data, so share it over a private channel only.';
	@override String get copy => 'Copy';
	@override String get copied => 'Code copied';
	@override String get share => 'Share';
	@override String get done => 'Done';
	@override String get pending => 'Pending invitations';
	@override String expiresOn({required Object date}) => 'Expires on ${date}';
	@override String get expired => 'Expired';
	@override String get cancel => 'Cancel invitation';
	@override String get joinTitle => 'Join with a code';
	@override String get joinDesc => 'Paste the code you were given.';
	@override String get codeLabel => 'Code';
	@override String get codeHint => 'agora-inv:1:…';
	@override String get join => 'Join';
	@override String get joined => 'You joined the congregation.';
	@override String get errorInvalid => 'That code is not valid. Copy it whole, without cutting it.';
	@override String get errorMissing => 'This invitation no longer exists — someone may have used it.';
	@override String get errorExpired => 'This invitation has expired. Ask for a new one.';
	@override String get errorAlreadyMember => 'You already belong to this congregation.';
	@override String get errorKeys => 'The sync keys are not available on this device.';
	@override String get errorUnknown => 'Could not complete. Please try again.';
	@override String get paste => 'Paste';
}

// Path: picker
class _Translations$picker$en extends Translations$picker$es {
	_Translations$picker$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get assign => 'Assign';
	@override String get recent => 'Recent';
	@override String noResults({required Object query}) => 'No results for “${query}”.';
	@override String addNamed({required Object query}) => 'Add “${query}”';
	@override String get addParticipant => 'Add participant';
	@override String get closeSelector => 'Close selector';
}

// Path: preview
class _Translations$preview$en extends Translations$preview$es {
	_Translations$preview$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get previewTab => 'Preview';
	@override String get assignTab => 'Assign';
	@override String get emptyHint => 'The preview will appear here.';
	@override String error({required Object error}) => 'Error generating the preview:\n${error}';
	@override String get zoomIn => 'Zoom in';
	@override String get zoomOut => 'Zoom out';
	@override String get fitPage => 'Fit whole page';
	@override String get fitWidth => 'Fit to width';
}

// Path: export
class _Translations$export$en extends Translations$export$es {
	_Translations$export$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get export => 'Export';
	@override String get exportPdf => 'Export';
	@override String success({required Object path}) => 'Saved to: ${path}';
	@override String get shared => 'File shared';
	@override String error({required Object error}) => 'Export error: ${error}';
	@override String get formatPdf => 'PDF';
	@override String get formatImage => 'Image';
	@override String get saveAction => 'Save';
	@override String get shareAction => 'Share';
	@override String get currentWeek => 'Current week';
	@override String get currentWeekSub => 'One week';
	@override String get currentSheet => 'Current sheet';
	@override String get currentSheetSub => 'Two weeks on one sheet';
	@override String get noWeeks => 'Download a workbook and pick a week first.';
}

// Path: projectBar
class _Translations$projectBar$en extends Translations$projectBar$es {
	_Translations$projectBar$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String weeks({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} week',
		other: '${n} weeks',
	);
	@override String weekN({required Object n}) => 'Week ${n}';
	@override String get goToWeek => 'Go to week';
	@override String get prevWeek => 'Previous week';
	@override String get nextWeek => 'Next week';
	@override String weekShort({required Object n}) => 'Wk ${n}';
	@override String get auxRoom => 'Auxiliary classroom';
	@override String get auxRoomDesc => 'Second classroom for students';
	@override String get twoPerSheet => 'Two per sheet';
	@override String get twoPerSheetDesc => 'Two weeks on the same sheet';
	@override String get circuitOverseer => 'Circuit overseer visit';
	@override String get circuitOverseerDesc => 'Replaces the Bible study with a talk';
}

// Path: workspace
class _Translations$workspace$en extends Translations$workspace$es {
	_Translations$workspace$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get sectionOpening => 'Opening';
	@override String get sectionTreasures => 'Treasures From God\'s Word';
	@override String get sectionMinistry => 'Apply Yourself to the Field Ministry';
	@override String get sectionChristianLife => 'Living as Christians';
	@override String get chairmanTitle => 'Meeting chairman';
	@override String get chairman => 'Chairman';
	@override String get allMeeting => 'Whole meeting';
	@override String get auxRoom => 'Auxiliary classroom';
	@override String get emptyTitle => 'The workbook downloads automatically.';
	@override String get emptyMessage => 'It is usually ready automatically. If it still doesn\'t appear, look for it manually.';
	@override String get unknownTypeTitle => 'This program cannot be edited here.';
	@override String unknownTypeMessage({required Object id}) => 'It was made with a newer version of Agora (type "${id}"). Update the app to open it.';
	@override String searchNotebook({required Object issue}) => 'Look for workbook ${issue}';
	@override String get importNotebook => 'Import notebook (.epub)';
	@override String get importWebMessage => 'In the browser the notebook cannot download itself: jw.org serves the file from a server that does not allow it. Download it from jw.org and open it here.';
	@override String importDone({required Object issue, required Object n}) => 'Notebook ${issue} imported (${n} weeks).';
	@override String get importNotWorkbook => 'That file is not a Life and Ministry workbook. Look for the .epub from jw.org.';
	@override String get importTitle => 'Load notebook';
	@override String get importIntro => 'The browser cannot download it by itself. Two steps:';
	@override String get importStepDownload => 'Download the notebook from jw.org';
	@override String get importStepOpen => 'Open it here';
	@override String get importPick => 'Choose .epub file';
	@override String get importDownload => 'Download';
	@override String get importLoaded => 'Already loaded';
	@override String get importMissing => 'Not loaded yet';
	@override String get importUnavailable => 'jw.org hasn\'t published it yet';
	@override String get importStepOpenHint => 'Choose the .epub you just downloaded.';
	@override String get importDropHere => 'Drop the .epub you downloaded here';
	@override String get importDropOr => 'or choose it with the button below';
	@override String get importCta => 'Load notebook';
	@override String get assignee => 'Assign…';
	@override String duration({required Object n}) => '${n} min';
	@override String get songTag => 'Song';
	@override String get chairmanTag => 'Handled by the chairman';
	@override String get slotConductor => 'Conductor';
	@override String get slotReader => 'Reader';
	@override String get slotStudent => 'Student';
	@override String get slotAssistant => 'Assistant';
	@override String get slotInCharge => 'In charge';
	@override String get slotSpeaker => 'Speaker';
	@override String slotAux({required Object label}) => '${label} · Aux.';
	@override String get editTitle => 'Edit title';
	@override String get editTitleHint => 'Assignment title';
	@override String get restoreTitle => 'Reset';
}

// Path: relativeTime
class _Translations$relativeTime$en extends Translations$relativeTime$es {
	_Translations$relativeTime$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get now => 'just now';
	@override String minutes({required Object n}) => '${n} min ago';
	@override String hours({required Object n}) => '${n} h ago';
	@override String days({required Object n}) => '${n} d ago';
}

// Path: program
class _Translations$program$en extends Translations$program$es {
	_Translations$program$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String song({required Object n}) => 'Song ${n}';
	@override String get openingWords => 'Opening Comments';
	@override String get closingWords => 'Concluding Comments';
	@override String get circuitOverseerTalk => 'Circuit Overseer\'s Talk';
	@override String partWithDuration({required Object title, required Object n}) => '${title} (${n} mins.)';
	@override String commentsWithDuration({required Object title, required Object n}) => '${title} (${n} min.)';
	@override String get roleStudent => 'Student:';
	@override String get roleStudentAssistant => 'Student/Assistant:';
	@override String get roleConductorReader => 'Conductor/Reader:';
	@override String get rolePrayer => 'Prayer:';
	@override String get roleSpeaker => 'Speaker:';
	@override String get title => 'Midweek Meeting Program';
	@override String get weeklyReading => 'WEEKLY BIBLE READING';
	@override String get chairman => 'Chairman: ';
	@override String get mainHall => 'Main Hall';
	@override String get auxRoom => 'Auxiliary Classroom';
	@override String get sectionTreasures => 'TREASURES FROM GOD\'S WORD';
	@override String get sectionMinistry => 'APPLY YOURSELF TO THE FIELD MINISTRY';
	@override String get sectionChristianLife => 'LIVING AS CHRISTIANS';
}

// Path: rota
class _Translations$rota$en extends Translations$rota$es {
	_Translations$rota$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Congregation duties';
	@override String get notApplicable => '—';
	@override String get legend => '— The post is not filled at that meeting.';
	@override String get dayMonday => 'MON';
	@override String get dayTuesday => 'TUE';
	@override String get dayWednesday => 'WED';
	@override String get dayThursday => 'THU';
	@override String get dayFriday => 'FRI';
	@override String get daySaturday => 'SAT';
	@override String get daySunday => 'SUN';
	@override String get dayColumn => 'DAY';
	@override String revision({required Object n}) => 'REV. ${n}';
	@override String get weeksTab => 'Weeks';
	@override String get emptyTitle => 'This sheet cannot be built yet.';
	@override String get emptyMessage => 'Its month or the congregation\'s meeting days are missing.';
	@override String get noPosts => 'This congregation\'s catalogue has no active posts for this program.';
	@override String get configureTitle => 'A post missing, or one too many?';
	@override String get configureDesc => 'The congregation\'s catalogue decides which columns this sheet carries.';
	@override String get configure => 'Configure the catalogue';
	@override String get autofillTitle => 'Let Agora spread it out?';
	@override String get autofillDesc => 'It proposes one name per post, sharing the load. Nothing is saved until you accept it.';
	@override String get autofill => 'Fill the month';
	@override String get proposalTitle => 'The month\'s proposal';
	@override String get proposalDesc => 'Look it over before it becomes paper.';
	@override String proposalNames({required Object n, required Object people}) => '${n} names over ${people} people.';
	@override String proposalSpread({required Object min, required Object max}) => 'Between ${min} and ${max} turns each.';
	@override String get proposalFull => 'Everything is already assigned: there is no post left to fill.';
	@override String get proposalNobody => 'Nobody can take these posts yet.';
	@override String get proposalUnfilledTitle => 'Nobody available';
	@override String proposalUnfilled({required Object post, required Object meeting}) => '${post}, ${meeting}';
	@override String get proposalUnfilledHint => 'These stay empty. Fill them by hand, or enable somebody else for the post.';
	@override String get proposalAccept => 'Accept and write';
	@override String autofillDone({required Object n}) => '${n} names written.';
	@override String get autofillFailed => 'The proposal could not be written. The month is as it was.';
	@override String get clashTitle => 'Two posts';
	@override String clash({required Object name}) => '${name} already has another post at this meeting.';
	@override String get clashExportDesc => 'Some people are down for two posts at one meeting. Fix it before printing, or export the sheet as it is.';
	@override String get clashExportAnyway => 'Export anyway';
}

// Path: programTypes
class _Translations$programTypes$en extends Translations$programTypes$es {
	_Translations$programTypes$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get mwbS140 => 'Midweek meeting';
	@override String get attendantsAv => 'Attendants and audio/video';
	@override String get include => 'Programs in this project';
	@override String get includeDesc => 'Besides the weeks, this project can carry the month\'s programs.';
}

// Path: positions
class _Translations$positions$en extends Translations$positions$es {
	_Translations$positions$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get deptMidweek => 'Midweek meeting';
	@override String get chairman => 'Chairman';
	@override String get part => 'Program part';
	@override String get student => 'Student';
	@override String get studentAssistant => 'Student and assistant';
	@override String get conductorReader => 'Conductor and reader';
	@override String get prayer => 'Prayer';
	@override String get speaker => 'Speaker';
	@override String get deptAttendants => 'Attendants';
	@override String get deptAudioVideo => 'Audio and video';
	@override String get deptWeekend => 'Weekend program';
	@override String get entranceAttendant => 'Entrance';
	@override String get auditoriumAttendant => 'Auditorium';
	@override String get parkingAttendant => 'Parking';
	@override String get security => 'Additional security';
	@override String get sound => 'Audio';
	@override String get video => 'Video';
	@override String get microphone1 => 'Microphone 1';
	@override String get microphone2 => 'Microphone 2';
	@override String get platform => 'Platform';
	@override String get videoConference => 'Video conference';
	@override String get weekendChairman => 'Chairman';
	@override String get openingPrayer => 'Opening prayer';
	@override String get publicTalkSpeaker => 'Public talk speaker';
	@override String get watchtowerConductor => 'Watchtower conductor';
	@override String get watchtowerReader => 'Watchtower reader';
	@override String get closingPrayer => 'Closing prayer';
	@override String get catalogueTitle => 'Position catalogue';
	@override String get catalogueDesc => 'The posts this congregation fills. Remove the ones it does not use and rename the ones it calls something else.';
	@override String get catalogueEmpty => 'The catalogue is created with the first program.';
	@override String get pruned => 'Unused';
	@override String get prune => 'Remove from the catalogue';
	@override String get restore => 'Use again';
	@override String get edit => 'Configure post';
	@override String get moveUp => 'Move up';
	@override String get moveDown => 'Move down';
	@override String get nameLabel => 'Name';
	@override String get nameHint => 'What the congregation calls it';
	@override String get nameReset => 'Use the default name';
	@override String get perMeeting => 'People per meeting';
	@override String get minLabel => 'Minimum';
	@override String get maxLabel => 'Maximum';
	@override String capacity({required Object min, required Object max}) => '${min} to ${max} per meeting';
	@override String get capacityOne => 'One person per meeting';
	@override String get appliesToLabel => 'Which meetings';
	@override String get appliesMidweek => 'Midweek';
	@override String get appliesWeekend => 'Weekend';
	@override String get appliesBoth => 'Both';
	@override String get rotationLabel => 'Assignment';
	@override String get rotationRotate => 'Rotate among those who can';
	@override String get rotationRepeat => 'Repeat whoever held it';
	@override String get privilegeLabel => 'Requires';
	@override String get privilegeNone => 'Nobody in particular';
	@override String get targetGroup => 'Assigned to a group';
	@override String get canHold => 'Can hold';
	@override String get canHoldDesc => 'The posts this person can be assigned to. With none ticked they are left out of every rota.';
	@override String get canHoldEmpty => 'The catalogue is created with the first program.';
}

// Path: groups
class _Translations$groups$en extends Translations$groups$es {
	_Translations$groups$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get roleMember => 'Publisher';
	@override String get roleOverseer => 'Overseer';
	@override String get roleAssistant => 'Assistant';
	@override String get title => 'Field service groups';
	@override String get subtitle => 'How the congregation is organised for the ministry';
	@override String get add => 'Add group';
	@override String defaultName({required Object n}) => 'Group ${n}';
	@override String get rename => 'Rename';
	@override String get delete => 'Delete group';
	@override String deleteConfirm({required num n, required Object name}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		zero: '${name} will be deleted. It has no publishers; nobody is removed from the directory.',
		one: '${name} will be deleted. Its publisher is left with no group; nobody is removed from the directory.',
		other: '${name} will be deleted. Its ${n} publishers are left with no group; nobody is removed from the directory.',
	);
	@override String members({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 publisher',
		other: '${n} publishers',
	);
	@override String get groupField => 'Field service group';
	@override String get roleField => 'In the group they are';
	@override String get ungrouped => 'No group';
	@override String get ungroupedDesc => 'Publishers not in a group yet.';
	@override String get place => 'Place in a group';
	@override String get emptyNoData => 'No groups yet.\nAdd the first one with "Add group".';
	@override String get emptyGroup => 'This group has no publishers yet.';
	@override String get warnNoOverseer => 'No overseer assigned.';
	@override String get warnOverseerNotElder => 'The overseer is not an elder. That is possible where elders are few, but it is worth checking.';
	@override String get warnSeveralOverseers => 'There is more than one overseer in this group.';
}

// Path: auth.local
class _Translations$auth$local$en extends Translations$auth$local$es {
	_Translations$auth$local$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get pill => 'Local mode';
	@override String get createTitle => 'Create your local profile';
	@override String get createSub => 'Stored only on this device.';
	@override String get migrateTitle => 'Protect your data';
	@override String get migrateSub => 'This version adds a local profile: create a password to protect the data already on this device.';
	@override String get name => 'Your name';
	@override String get nameHint => 'E.g. Andrew Bell';
	@override String get password => 'Password';
	@override String get passwordHint => 'Minimum 8 characters';
	@override String get confirm => 'Confirm password';
	@override String get confirmHint => 'Repeat the password';
	@override String get note1 => 'Your name, password and all your data live only here. If you forget the password ';
	@override String get noteBold => 'we cannot recover it';
	@override String get note2 => ' — we recommend exporting backups from Settings.';
	@override String get createButton => 'Create profile and start';
	@override String get working => 'Protecting…';
	@override String get tooShort => 'The password must be at least 8 characters long.';
	@override String get mismatch => 'The passwords don\'t match.';
	@override String get profileCaption => 'Local profile · this device';
	@override String get unlockButton => 'Unlock';
	@override String get unlocking => 'Decrypting…';
	@override String get wrongPassword => 'Wrong password.';
	@override String get startOver => 'Starting over?';
	@override String get createAnother => 'Create another profile';
	@override String get deviceUnlockButton => 'Use device unlock';
}

// Path: auth.cloudLock
class _Translations$auth$cloudLock$en extends Translations$auth$cloudLock$es {
	_Translations$auth$cloudLock$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Session locked';
	@override String get caption => 'Confirm your identity to continue.';
	@override String get unlock => 'Unlock';
	@override String get signOutQuestion => 'Not you?';
	@override String get signOut => 'Sign out';
}

// Path: auth.cloudVerify
class _Translations$auth$cloudVerify$en extends Translations$auth$cloudVerify$es {
	_Translations$auth$cloudVerify$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Verify your email';
	@override String caption({required Object email}) => 'We sent a link to ${email}. Open it to activate your account — this screen continues on its own once you do.';
	@override String get checkNow => 'I verified it';
	@override String get notYetVerified => 'We still haven\'t confirmed your email. Check your inbox (and spam) and try again.';
	@override String get resend => 'Resend email';
	@override String resendIn({required Object seconds}) => 'Resend in ${seconds}s';
	@override String get signOutQuestion => 'Not your email?';
	@override String get signOut => 'Sign out';
}

// Path: auth.cloud
class _Translations$auth$cloud$en extends Translations$auth$cloud$es {
	_Translations$auth$cloud$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get pill => 'Cloud mode';
	@override String get loginTitle => 'Sign in';
	@override String get loginSub => 'Your congregations and projects are waiting.';
	@override String get registerTitle => 'Create your account';
	@override String get registerSub => 'Sync and share with your congregation.';
	@override String get google => 'Continue with Google';
	@override String get orEmail => 'or with your email';
	@override String get name => 'Your name';
	@override String get nameHint => 'E.g. Andrew Bell';
	@override String get email => 'Email';
	@override String get emailHint => 'you@email.com';
	@override String get password => 'Password';
	@override String get passwordHintLogin => 'Your password';
	@override String get passwordHintRegister => 'Minimum 8 characters';
	@override String get confirm => 'Confirm password';
	@override String get confirmHint => 'Repeat the password';
	@override String get forgot => 'Forgot your password?';
	@override String get backToLogin => 'Back to sign in';
	@override String get resetTitle => 'Reset your password';
	@override String get resetSub => 'Enter your email and we\'ll send you a link to create a new password.';
	@override String get resetButton => 'Send link';
	@override String get resetSentTitle => 'Check your email';
	@override String resetSentDesc({required Object email}) => 'If an account exists for ${email}, we sent a link to reset your password.';
	@override String get resetResend => 'Resend link';
	@override String resetResendIn({required Object seconds}) => 'Resend in ${seconds}s';
	@override String get loginButton => 'Sign in';
	@override String get registerButton => 'Create account';
	@override String get noAccount => 'No account yet?';
	@override String get register => 'Register';
	@override String get hasAccount => 'Already have an account?';
	@override String get login => 'Sign in';
	@override String get unavailableTitle => 'Cloud not configured';
	@override String get unavailableDesc => 'This install has no Firebase project; cloud mode is unavailable.';
}

// Path: auth.reset
class _Translations$auth$reset$en extends Translations$auth$reset$es {
	_Translations$auth$reset$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Delete all data';
	@override String get warning => 'Without the password the information cannot be recovered: the local database and its keys will be permanently deleted and you will start over.';
	@override String get confirmPhrase => 'DELETE';
	@override String confirmHint({required Object phrase}) => 'Type ${phrase} to confirm';
	@override String get button => 'Delete everything';
}

// Path: auth.keyError
class _Translations$auth$keyError$en extends Translations$auth$keyError$es {
	_Translations$auth$keyError$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Could not access the system keychain';
	@override String get retry => 'Retry';
}

// Path: account.errors
class _Translations$account$errors$en extends Translations$account$errors$es {
	_Translations$account$errors$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get invalidEmail => 'The email is not valid.';
	@override String get userNotFound => 'No account exists for that email.';
	@override String get wrongPassword => 'Wrong email or password.';
	@override String get emailInUse => 'An account already exists for that email.';
	@override String get weakPassword => 'The password is too weak (minimum 6 characters).';
	@override String get network => 'No connection. Try again.';
	@override String get requiresRecentLogin => 'For your security, sign in again and retry.';
	@override String get tooManyRequests => 'Too many attempts. Wait a few minutes and try again.';
	@override String get unknown => 'The operation could not be completed. Try again.';
}

// Path: settings.notif
class _Translations$settings$notif$en extends Translations$settings$notif$es {
	_Translations$settings$notif$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get unassignedTitle => 'Unassigned parts';
	@override String get unassignedDesc => 'Warn when assignments are missing 3 days before the meeting';
	@override String get loadTitle => 'Assignment load';
	@override String get loadDesc => 'Warn if a participant has too many assignments';
	@override String get newNotebooksTitle => 'New workbooks';
	@override String get newNotebooksDesc => 'Notify when a new workbook is available';
	@override String get exportsTitle => 'Pending exports';
	@override String get exportsDesc => 'Remind to export the program before the weekend';
}

/// The flat map containing all translations for locale <en>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on TranslationsEn {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'app.brand' => 'Agora',
			'app.defaultProjectName' => 'Program',
			'portada.tagline' => 'Your congregation\'s programs, assignments and brothers, organized with clarity.',
			'portada.createAccount' => 'Create account',
			'portada.signIn' => 'Sign in',
			'portada.noAccountTitle' => 'Continue without an account',
			'portada.noAccountCaption' => 'Only on this device',
			'portada.legal' => 'Independent tool. Not affiliated with the Watch Tower Bible and Tract Society of Pennsylvania or its associated entities.',
			'portada.cloudUnavailable' => 'The cloud is not configured on this install; you can use local mode.',
			'portada.cloudUnsupported' => 'Cloud mode isn\'t available on this Mac (requires Apple developer signing); you can use local mode.',
			'auth.chooseOther' => 'Choose another mode',
			'auth.local.pill' => 'Local mode',
			'auth.local.createTitle' => 'Create your local profile',
			'auth.local.createSub' => 'Stored only on this device.',
			'auth.local.migrateTitle' => 'Protect your data',
			'auth.local.migrateSub' => 'This version adds a local profile: create a password to protect the data already on this device.',
			'auth.local.name' => 'Your name',
			'auth.local.nameHint' => 'E.g. Andrew Bell',
			'auth.local.password' => 'Password',
			'auth.local.passwordHint' => 'Minimum 8 characters',
			'auth.local.confirm' => 'Confirm password',
			'auth.local.confirmHint' => 'Repeat the password',
			'auth.local.note1' => 'Your name, password and all your data live only here. If you forget the password ',
			'auth.local.noteBold' => 'we cannot recover it',
			'auth.local.note2' => ' — we recommend exporting backups from Settings.',
			'auth.local.createButton' => 'Create profile and start',
			'auth.local.working' => 'Protecting…',
			'auth.local.tooShort' => 'The password must be at least 8 characters long.',
			'auth.local.mismatch' => 'The passwords don\'t match.',
			'auth.local.profileCaption' => 'Local profile · this device',
			'auth.local.unlockButton' => 'Unlock',
			'auth.local.unlocking' => 'Decrypting…',
			'auth.local.wrongPassword' => 'Wrong password.',
			'auth.local.startOver' => 'Starting over?',
			'auth.local.createAnother' => 'Create another profile',
			'auth.local.deviceUnlockButton' => 'Use device unlock',
			'auth.cloudLock.title' => 'Session locked',
			'auth.cloudLock.caption' => 'Confirm your identity to continue.',
			'auth.cloudLock.unlock' => 'Unlock',
			'auth.cloudLock.signOutQuestion' => 'Not you?',
			'auth.cloudLock.signOut' => 'Sign out',
			'auth.cloudVerify.title' => 'Verify your email',
			'auth.cloudVerify.caption' => ({required Object email}) => 'We sent a link to ${email}. Open it to activate your account — this screen continues on its own once you do.',
			'auth.cloudVerify.checkNow' => 'I verified it',
			'auth.cloudVerify.notYetVerified' => 'We still haven\'t confirmed your email. Check your inbox (and spam) and try again.',
			'auth.cloudVerify.resend' => 'Resend email',
			'auth.cloudVerify.resendIn' => ({required Object seconds}) => 'Resend in ${seconds}s',
			'auth.cloudVerify.signOutQuestion' => 'Not your email?',
			'auth.cloudVerify.signOut' => 'Sign out',
			'auth.cloud.pill' => 'Cloud mode',
			'auth.cloud.loginTitle' => 'Sign in',
			'auth.cloud.loginSub' => 'Your congregations and projects are waiting.',
			'auth.cloud.registerTitle' => 'Create your account',
			'auth.cloud.registerSub' => 'Sync and share with your congregation.',
			'auth.cloud.google' => 'Continue with Google',
			'auth.cloud.orEmail' => 'or with your email',
			'auth.cloud.name' => 'Your name',
			'auth.cloud.nameHint' => 'E.g. Andrew Bell',
			'auth.cloud.email' => 'Email',
			'auth.cloud.emailHint' => 'you@email.com',
			'auth.cloud.password' => 'Password',
			'auth.cloud.passwordHintLogin' => 'Your password',
			'auth.cloud.passwordHintRegister' => 'Minimum 8 characters',
			'auth.cloud.confirm' => 'Confirm password',
			'auth.cloud.confirmHint' => 'Repeat the password',
			'auth.cloud.forgot' => 'Forgot your password?',
			'auth.cloud.backToLogin' => 'Back to sign in',
			'auth.cloud.resetTitle' => 'Reset your password',
			'auth.cloud.resetSub' => 'Enter your email and we\'ll send you a link to create a new password.',
			'auth.cloud.resetButton' => 'Send link',
			'auth.cloud.resetSentTitle' => 'Check your email',
			'auth.cloud.resetSentDesc' => ({required Object email}) => 'If an account exists for ${email}, we sent a link to reset your password.',
			'auth.cloud.resetResend' => 'Resend link',
			'auth.cloud.resetResendIn' => ({required Object seconds}) => 'Resend in ${seconds}s',
			'auth.cloud.loginButton' => 'Sign in',
			'auth.cloud.registerButton' => 'Create account',
			'auth.cloud.noAccount' => 'No account yet?',
			'auth.cloud.register' => 'Register',
			'auth.cloud.hasAccount' => 'Already have an account?',
			'auth.cloud.login' => 'Sign in',
			'auth.cloud.unavailableTitle' => 'Cloud not configured',
			'auth.cloud.unavailableDesc' => 'This install has no Firebase project; cloud mode is unavailable.',
			'auth.reset.title' => 'Delete all data',
			'auth.reset.warning' => 'Without the password the information cannot be recovered: the local database and its keys will be permanently deleted and you will start over.',
			'auth.reset.confirmPhrase' => 'DELETE',
			'auth.reset.confirmHint' => ({required Object phrase}) => 'Type ${phrase} to confirm',
			'auth.reset.button' => 'Delete everything',
			'auth.keyError.title' => 'Could not access the system keychain',
			'auth.keyError.retry' => 'Retry',
			'security.title' => 'Security',
			'security.desc' => 'Local account protecting your encrypted data on this device.',
			'security.changePassword' => 'Change password',
			'security.changePasswordDesc' => 'Re-protect the encryption key with a new password.',
			'security.change' => 'Change',
			'security.current' => 'Current password',
			'security.newPassword' => 'New password',
			'security.confirmNew' => 'Confirm new password',
			'security.wrongCurrent' => 'The current password is not correct.',
			'security.changed' => 'Password updated.',
			'security.lockNow' => 'Lock now',
			'security.lockNowDesc' => 'Closes the local session; the password will be required again.',
			'security.lockNowDescCloud' => 'Locks the app; device unlock will be required to come back.',
			'security.lock' => 'Lock',
			'security.descCloud' => 'Protects access to the app on this device.',
			'security.deviceUnlock' => 'Device unlock',
			'security.deviceUnlockDesc' => 'Sign in with Touch ID, Face ID, fingerprint or the device passcode instead of your password.',
			'security.deviceUnlockDescCloud' => 'Asks for Touch ID, Face ID, fingerprint or the device passcode every time you open the app.',
			'security.deviceUnlockPrompt' => 'Confirm your identity to enable device unlock.',
			'security.unlockPrompt' => 'Unlock your Agora data.',
			'security.deviceUnlockKeyMissing' => 'Device unlock was turned off; sign in with your password and enable it again.',
			'cloudSync.title' => 'Cloud sync',
			'cloudSync.desc' => 'Your data is stored encrypted and restores itself when you sign in on any of your devices.',
			'cloudSync.signedOut' => 'Sign in to the cloud to enable syncing.',
			'cloudSync.unknownError' => 'Couldn\'t complete. Please try again.',
			'cloudSync.ready' => 'Sync is on',
			'cloudSync.syncNow' => 'Sync now',
			'cloudSync.statusSyncing' => 'Syncing…',
			'cloudSync.statusOffline' => 'Offline',
			'cloudSync.statusError' => 'Sync error',
			'cloudSync.lastSync' => ({required Object when}) => 'Last sync: ${when}',
			'cloudSync.neverSynced' => 'Will sync automatically',
			'cloudSync.errorPermission' => 'You no longer have access to a congregation; your local data is kept.',
			'cloudSync.errorOffline' => 'Offline; will retry automatically.',
			'cloudSync.errorUnknown' => 'Something went wrong while syncing.',
			'cloudSync.restoring' => 'Restoring your data…',
			'cloudSync.restoringProgress' => ({required Object done, required Object total}) => '${done} of ${total} congregations',
			'cloudSync.restoreOffline' => 'Offline. Your data will be restored when you reconnect.',
			'cloudSync.restoreFailed' => 'We couldn\'t read your congregations. Check your connection or sign in again.',
			'account.title' => 'Cloud account',
			'account.desc' => 'Optional identity for future sync. It does not replace the local password.',
			'account.notConfigured' => 'Cloud not configured',
			'account.notConfiguredDesc' => 'This install has no Firebase project: the app runs 100% locally.',
			'account.signIn' => 'Sign in',
			'account.register' => 'Create account',
			'account.google' => 'Continue with Google',
			'account.or' => 'or',
			'account.email' => 'Email',
			'account.password' => 'Password',
			'account.signedInAs' => 'Signed in',
			'account.signOut' => 'Sign out',
			'account.localGateNote' => 'Signing out of the cloud does not lock your local data; use Security → Lock now for that.',
			'account.dangerZone' => 'Danger zone',
			'account.deleteAccount' => 'Delete my account',
			'account.deleteAccountDesc' => 'Removes your cloud account and all data on this device.',
			'account.deleteTitle' => 'Delete my account',
			'account.deleteWarning' => 'Your cloud account and ALL data on this device will be deleted. This cannot be undone. Congregations where you are the only member are removed from the cloud; from the rest you simply leave.',
			'account.deleteBlocked' => ({required Object congregations}) => 'You can\'t delete your account yet: you are the only admin of ${congregations}. Hand admin over to someone else or remove the other members first.',
			'account.deleteReauthEmail' => 'Confirm your password to continue.',
			'account.deleteReauthGoogle' => 'You\'ll be asked to sign in with Google again to confirm.',
			'account.deleteConfirm' => 'Delete my account',
			'account.deleteError' => 'Could not delete the account. Try again.',
			'account.errors.invalidEmail' => 'The email is not valid.',
			'account.errors.userNotFound' => 'No account exists for that email.',
			'account.errors.wrongPassword' => 'Wrong email or password.',
			'account.errors.emailInUse' => 'An account already exists for that email.',
			'account.errors.weakPassword' => 'The password is too weak (minimum 6 characters).',
			'account.errors.network' => 'No connection. Try again.',
			'account.errors.requiresRecentLogin' => 'For your security, sign in again and retry.',
			'account.errors.tooManyRequests' => 'Too many attempts. Wait a few minutes and try again.',
			'account.errors.unknown' => 'The operation could not be completed. Try again.',
			'nav.home' => 'Home',
			'nav.participants' => 'Participants',
			'nav.groups' => 'Groups',
			'nav.settings' => 'Settings',
			'userMenu.localProfile' => 'Local profile',
			'userMenu.cloudAccount' => 'Cloud account',
			'common.cancel' => 'Cancel',
			'common.delete' => 'Delete',
			'common.close' => 'Close',
			'common.back' => 'Back',
			'common.backToPanel' => 'Back to dashboard',
			'common.reminders' => 'Reminders',
			'common.understood' => 'Got it',
			'common.saveChanges' => 'Save changes',
			'common.searchParticipant' => 'Search participant…',
			'common.removeAssignment' => 'Remove assignment',
			'common.allFeminine' => 'All',
			'common.allMasculine' => 'All',
			'common.assigned' => 'assigned',
			'common.loading' => 'Loading',
			'sync.updating' => 'Updating catalogs',
			'sync.updatingTip' => 'Downloading the latest workbooks…',
			'sync.upToDate' => 'Catalogs up to date',
			'sync.upToDateTip' => 'Your workbooks are up to date.',
			'sync.missing' => 'A workbook is missing',
			'sync.missingTip' => 'The next workbook isn\'t available yet; it will be retried.',
			'sync.missingImportTip' => 'A workbook is missing and the browser can\'t download it by itself. Tap to load it.',
			'dashboard.greetingMorning' => 'Good morning',
			'dashboard.greetingAfternoon' => 'Good afternoon',
			'dashboard.greetingEvening' => 'Good evening',
			'dashboard.greetingNamed' => ({required Object greeting, required Object name}) => '${greeting}, ${name}',
			'dashboard.subtitle' => 'Your projects and to-dos',
			'dashboard.noCongregationTitle' => 'No congregation yet',
			'dashboard.noCongregationMessage' => 'Agora files programs, people and projects under a congregation. Create yours to get started.',
			'dashboard.noCongregationCta' => 'Create congregation',
			'dashboard.youHave' => 'You have',
			'dashboard.draftsOne' => '1 project in progress',
			'dashboard.draftsMany' => ({required Object n}) => '${n} projects in progress',
			'dashboard.newProject' => 'New project',
			'dashboard.allStatus' => 'Any status',
			'dashboard.projects' => 'Your projects',
			'dashboard.reminders' => 'Reminders',
			'dashboard.seeAll' => 'See all',
			'dashboard.continueWhere' => 'Continue where you left off',
			'dashboard.continueCta' => 'Continue',
			'dashboard.assignmentsDone' => ({required Object done, required Object total}) => '${done} of ${total} assignments complete',
			'dashboard.pending' => 'Pending',
			'dashboard.pendingItem' => ({required Object n}) => '${n} pending assignments',
			'dashboard.openProject' => 'Open project',
			'dashboard.resolvePending' => 'Resolve pending',
			'dashboard.allDone' => 'All caught up ✨',
			'projectCard.edited' => ({required Object label}) => 'Edited ${label}',
			'projectCard.editProject' => 'Edit project',
			'projectModal.newTitle' => 'New project',
			'projectModal.editTitle' => 'Edit project',
			'projectModal.desc' => 'A project groups the weeks you want: a full month or a single week.',
			'projectModal.noNotebooks' => 'No workbooks available yet.\nDownload them from the editor to create projects.',
			'projectModal.congregation' => 'Congregation',
			'projectModal.weeksToInclude' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Weeks to include · ${n} selected', other: 'Weeks to include · ${n} selected', ), 
			'projectModal.projectName' => 'Project name',
			'projectModal.nameHint' => 'e.g. May 2026',
			'projectModal.fromOtherNotebook' => 'From another workbook · tap to remove',
			'projectModal.create' => 'Create project',
			'projectModal.deleteTitle' => 'Delete project?',
			'projectModal.deleteConfirm' => ({required Object name}) => '"${name}" will be deleted. This action cannot be undone.',
			'projectModal.autoName' => ({required num n, required Object base}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${base} · ${n} week', other: '${base} · ${n} weeks', ), 
			'participants.title' => 'Participants',
			'participants.subtitle' => 'People for the assignments',
			'participants.add' => 'Add participant',
			'participants.emptyNoData' => 'No participants yet.\nAdd the first one with "Add participant".',
			'participants.emptyNoResults' => 'No results with those filters.',
			'participants.filterUngrouped' => 'No group',
			'participantModal.addTitle' => 'Add participant',
			'participantModal.editTitle' => 'Edit participant',
			'participantModal.desc' => 'The privilege defines which parts can be assigned to them.',
			'participantModal.fullName' => 'Name on the program',
			'participantModal.nameHint' => 'e.g. Martin Salas',
			'participantModal.firstName' => 'First name',
			'participantModal.lastName' => 'Last name',
			'participantModal.congregation' => 'Home congregation',
			'participantModal.originHint' => 'Visitors only; empty = your congregation',
			'participantModal.isLabel' => 'Is',
			'participantModal.male' => 'Male',
			'participantModal.female' => 'Female',
			'participantModal.privilege' => 'Privilege',
			'participantModal.available' => 'Available',
			'participantModal.availableDesc' => 'Can receive assignments right now',
			'participantModal.deleteTitle' => 'Delete permanently?',
			'participantModal.deleteConfirm' => ({required Object name}) => '${name} will be removed from the directory. This action cannot be undone. Assignments already written in programs are not affected.',
			'participantModal.roleDescPublisher' => 'Takes part in "Apply Yourself to the Field Ministry" (everyone)',
			'participantModal.roleDescServant' => 'Publisher + reading, prayer and some assignable parts',
			'participantModal.roleDescElder' => 'Can receive any assignment in the program',
			'participantCard.incomplete' => 'Incomplete',
			'participantCard.genderUnspecified' => 'Undefined',
			'gender.male' => 'Male',
			'gender.female' => 'Female',
			'gender.unspecified' => 'Unspecified',
			'roles.elder' => 'Elder',
			'roles.ministerialServant' => 'Ministerial servant',
			'roles.publisher' => 'Publisher',
			'roles.elderPlural' => 'Elders',
			'roles.ministerialServantPlural' => 'Ministerial servants',
			'roles.publisherPlural' => 'Publishers',
			'status.draft' => 'Draft',
			'status.complete' => 'Complete',
			'status.exported' => 'Exported',
			'status.draftPlural' => 'Drafts',
			'status.completePlural' => 'Complete',
			'status.exportedPlural' => 'Exported',
			'settings.title' => 'Settings',
			'settings.subtitle' => 'App and congregations',
			'settings.tabApp' => 'App',
			'settings.tabCongregation' => 'Congregation',
			'settings.appearance' => 'Appearance',
			'settings.appearanceDesc' => 'How the app looks on this device.',
			'settings.theme' => 'Theme',
			'settings.themeDesc' => 'Light, dark or follow the system',
			'settings.themeLight' => 'Light',
			'settings.themeDark' => 'Dark',
			'settings.themeSystem' => 'System',
			'settings.general' => 'General',
			'settings.generalDesc' => 'Language and format.',
			'settings.appLanguage' => 'App language',
			'settings.timeFormat' => 'Time format',
			'settings.weekStart' => 'Week starts on',
			'settings.pdfName' => 'Name in PDFs',
			'settings.notificationsTitle' => 'Notifications',
			'settings.notificationsDesc' => 'Reminders generated by the app.',
			'settings.notif.unassignedTitle' => 'Unassigned parts',
			'settings.notif.unassignedDesc' => 'Warn when assignments are missing 3 days before the meeting',
			'settings.notif.loadTitle' => 'Assignment load',
			'settings.notif.loadDesc' => 'Warn if a participant has too many assignments',
			'settings.notif.newNotebooksTitle' => 'New workbooks',
			'settings.notif.newNotebooksDesc' => 'Notify when a new workbook is available',
			'settings.notif.exportsTitle' => 'Pending exports',
			'settings.notif.exportsDesc' => 'Remind to export the program before the weekend',
			'settings.data' => 'Data',
			'settings.dataDesc' => 'Encrypted backup of your congregations, participants and programs. Also useful to move data between devices.',
			'settings.exportData' => 'Export data',
			'settings.exportDataDesc' => 'Generates a password-encrypted .agora file',
			'settings.export' => 'Export',
			'settings.importData' => 'Import data',
			'settings.importDataDesc' => 'Restore and merge from an .agora file',
			'settings.import' => 'Import',
			'settings.lastBackup' => 'Last backup',
			'settings.noBackupsYet' => 'No backups yet',
			'settings.catalogTitle' => 'Meeting workbooks',
			'settings.catalogDesc' => 'These download on their own. Refresh by hand if jw.org published a correction.',
			'settings.catalogRefresh' => 'Refresh',
			'settings.catalogRefreshed' => ({required Object n}) => 'Catalog refreshed (${n} workbooks).',
			'settings.catalogRefreshFailed' => 'Could not refresh. What you had is still there.',
			'settings.backupPasswordTitle' => 'Backup password',
			'settings.backupPasswordDesc' => 'Protects the file: it cannot be restored without it.',
			'settings.backupPasswordRepeat' => 'Repeat the password',
			'settings.backupPasswordMismatch' => 'The passwords do not match',
			'settings.backupImportPasswordDesc' => 'The password the file was exported with.',
			'settings.backupSaved' => ({required Object path}) => 'Backup saved: ${path}',
			'settings.backupSharedMsg' => 'Backup shared',
			'settings.backupRestored' => ({required Object n}) => 'Restore complete: ${n} records updated',
			'settings.backupWrongPassword' => 'Wrong password',
			'settings.backupMalformed' => 'The file is not a valid Agora backup',
			'settings.session' => 'Session',
			'settings.sessionDesc' => 'You are using the app in local mode on this device.',
			'settings.localMode' => 'Local mode',
			'settings.localModeDesc' => 'Data lives only on this device',
			'settings.catalogDescWeb' => 'The browser cannot download them by itself. Load them from jw.org in two steps.',
			'options.timeFormat24' => '24-hour (18:00)',
			'options.timeFormat12' => '12-hour (6:00 p.m.)',
			'options.pdfNameFull' => 'First and last name',
			'options.pdfNameLastFirst' => 'Last name, first name',
			'options.pdfNameFirstOnly' => 'First name only',
			'options.meetingLangSpanish' => 'Spanish',
			'options.meetingLangSign' => 'Sign language',
			'options.meetingLangEnglish' => 'English',
			'days.monday' => 'Monday',
			'days.tuesday' => 'Tuesday',
			'days.wednesday' => 'Wednesday',
			'days.thursday' => 'Thursday',
			'days.friday' => 'Friday',
			'days.saturday' => 'Saturday',
			'days.sunday' => 'Sunday',
			'months.january' => 'January',
			'months.february' => 'February',
			'months.march' => 'March',
			'months.april' => 'April',
			'months.may' => 'May',
			'months.june' => 'June',
			'months.july' => 'July',
			'months.august' => 'August',
			'months.september' => 'September',
			'months.october' => 'October',
			'months.november' => 'November',
			'months.december' => 'December',
			'congregation.dataTitle' => 'Congregation details',
			'congregation.dataDesc' => 'Used in the header of the programs.',
			'congregation.name' => 'Name',
			'congregation.number' => 'Number',
			'congregation.defaultName' => 'My congregation',
			'congregation.meetingLanguage' => 'Meeting language',
			'congregation.workbookReady' => ({required Object language}) => 'Workbook available in ${language}.',
			'congregation.workbookDownloading' => ({required Object language}) => 'Downloading the ${language} workbook…',
			'congregation.workbookUnavailable' => ({required Object language}) => 'No ${language} workbook yet. It will be retried once you are online.',
			'congregation.scheduleTitle' => 'Meeting schedule',
			'congregation.scheduleDesc' => 'Each part\'s time is calculated from here.',
			'congregation.weekdayDay' => 'Midweek · day',
			'congregation.weekdayTime' => 'Midweek · time',
			'congregation.weekendDay' => 'Weekend · day',
			'congregation.weekendTime' => 'Weekend · time',
			'congregation.auxRoom' => 'Auxiliary classroom',
			'congregation.auxRoomDesc' => 'Enable a second classroom for students by default',
			'congregation.usersTitle' => 'Users with access',
			'congregation.usersDesc' => 'Who can view or edit this congregation\'s projects.',
			'congregation.noUsers' => 'No invited users yet.',
			'congregation.inviteUser' => 'Invite user',
			'congregation.empty' => 'No congregations yet.\nCreate the first one with "New congregation".',
			'congregation.newCongregation' => 'New congregation',
			'congregation.joinWithCode' => 'Join with a code',
			'congregation.you' => 'you',
			'congregation.roleAdmin' => 'Admin',
			'congregation.roleEditor' => 'Editor',
			'congregation.roleViewer' => 'Read-only',
			'congregation.editAccess' => 'Change permissions',
			'congregation.revoke' => 'Remove access',
			'congregation.revokeTitle' => 'Remove access',
			'congregation.revokeConfirm' => ({required Object name}) => '${name} will stop receiving changes. A new key is generated for everyone else and pending invitations are cancelled. Whatever they already downloaded stays on their device.',
			'congregation.lastAdmin' => 'At least one person must keep administration rights.',
			'congregation.readOnly' => 'You have read-only access to this congregation.',
			'congregation.membersError' => 'Could not load the member list.',
			'congregation.pendingLabel' => 'Pending invitations',
			'congregation.deleteCloud' => 'Delete cloud data',
			'congregation.deleteCloudTitle' => 'Delete cloud data',
			'congregation.deleteCloudConfirm' => 'This congregation\'s cloud space will be deleted and ALL other members will lose access. Your local data is kept. This cannot be undone.',
			'congregation.deleteCloudButton' => 'Delete from the cloud',
			'congregation.deleteCloudError' => 'Could not delete the cloud data.',
			'newCongregation.title' => 'New congregation',
			'newCongregation.desc' => 'You will be its administrator. You can invite users afterwards.',
			'newCongregation.create' => 'Create congregation',
			'newCongregation.name' => 'Name',
			'newCongregation.nameHint' => 'e.g. Northern Gardens',
			'newCongregation.number' => 'Number',
			'newCongregation.numberHint' => 'e.g. 152423',
			'invite.title' => 'Invite to the congregation',
			'invite.desc' => 'Generate a code and share it over a private channel. It works once.',
			'invite.create' => 'Create code',
			'invite.capabilities' => 'Permissions',
			'invite.capabilitiesDesc' => 'What the person using this code will be able to do.',
			'invite.capAdmin' => 'Administer',
			'invite.capAdminDesc' => 'Members, invitations and congregation details.',
			'invite.capPeople' => 'Participants',
			'invite.capPeopleDesc' => 'Edit the people directory.',
			'invite.capPrograms' => 'Programs',
			'invite.capProgramsDesc' => 'Create and edit projects and assignments.',
			'invite.codeTitle' => 'Invitation code',
			'invite.codeDesc' => 'Valid for 7 days and single-use. Whoever holds it can read this congregation\'s data, so share it over a private channel only.',
			'invite.copy' => 'Copy',
			'invite.copied' => 'Code copied',
			'invite.share' => 'Share',
			'invite.done' => 'Done',
			'invite.pending' => 'Pending invitations',
			'invite.expiresOn' => ({required Object date}) => 'Expires on ${date}',
			'invite.expired' => 'Expired',
			'invite.cancel' => 'Cancel invitation',
			'invite.joinTitle' => 'Join with a code',
			'invite.joinDesc' => 'Paste the code you were given.',
			'invite.codeLabel' => 'Code',
			'invite.codeHint' => 'agora-inv:1:…',
			'invite.join' => 'Join',
			'invite.joined' => 'You joined the congregation.',
			'invite.errorInvalid' => 'That code is not valid. Copy it whole, without cutting it.',
			'invite.errorMissing' => 'This invitation no longer exists — someone may have used it.',
			'invite.errorExpired' => 'This invitation has expired. Ask for a new one.',
			'invite.errorAlreadyMember' => 'You already belong to this congregation.',
			'invite.errorKeys' => 'The sync keys are not available on this device.',
			'invite.errorUnknown' => 'Could not complete. Please try again.',
			'invite.paste' => 'Paste',
			'picker.assign' => 'Assign',
			'picker.recent' => 'Recent',
			'picker.noResults' => ({required Object query}) => 'No results for “${query}”.',
			'picker.addNamed' => ({required Object query}) => 'Add “${query}”',
			'picker.addParticipant' => 'Add participant',
			'picker.closeSelector' => 'Close selector',
			'preview.previewTab' => 'Preview',
			'preview.assignTab' => 'Assign',
			'preview.emptyHint' => 'The preview will appear here.',
			'preview.error' => ({required Object error}) => 'Error generating the preview:\n${error}',
			'preview.zoomIn' => 'Zoom in',
			'preview.zoomOut' => 'Zoom out',
			'preview.fitPage' => 'Fit whole page',
			'preview.fitWidth' => 'Fit to width',
			'export.export' => 'Export',
			'export.exportPdf' => 'Export',
			'export.success' => ({required Object path}) => 'Saved to: ${path}',
			'export.shared' => 'File shared',
			'export.error' => ({required Object error}) => 'Export error: ${error}',
			'export.formatPdf' => 'PDF',
			'export.formatImage' => 'Image',
			'export.saveAction' => 'Save',
			'export.shareAction' => 'Share',
			'export.currentWeek' => 'Current week',
			'export.currentWeekSub' => 'One week',
			'export.currentSheet' => 'Current sheet',
			'export.currentSheetSub' => 'Two weeks on one sheet',
			'export.noWeeks' => 'Download a workbook and pick a week first.',
			'projectBar.weeks' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} week', other: '${n} weeks', ), 
			'projectBar.weekN' => ({required Object n}) => 'Week ${n}',
			'projectBar.goToWeek' => 'Go to week',
			'projectBar.prevWeek' => 'Previous week',
			'projectBar.nextWeek' => 'Next week',
			'projectBar.weekShort' => ({required Object n}) => 'Wk ${n}',
			'projectBar.auxRoom' => 'Auxiliary classroom',
			'projectBar.auxRoomDesc' => 'Second classroom for students',
			'projectBar.twoPerSheet' => 'Two per sheet',
			'projectBar.twoPerSheetDesc' => 'Two weeks on the same sheet',
			'projectBar.circuitOverseer' => 'Circuit overseer visit',
			'projectBar.circuitOverseerDesc' => 'Replaces the Bible study with a talk',
			'workspace.sectionOpening' => 'Opening',
			'workspace.sectionTreasures' => 'Treasures From God\'s Word',
			'workspace.sectionMinistry' => 'Apply Yourself to the Field Ministry',
			'workspace.sectionChristianLife' => 'Living as Christians',
			'workspace.chairmanTitle' => 'Meeting chairman',
			'workspace.chairman' => 'Chairman',
			'workspace.allMeeting' => 'Whole meeting',
			'workspace.auxRoom' => 'Auxiliary classroom',
			'workspace.emptyTitle' => 'The workbook downloads automatically.',
			'workspace.emptyMessage' => 'It is usually ready automatically. If it still doesn\'t appear, look for it manually.',
			'workspace.unknownTypeTitle' => 'This program cannot be edited here.',
			'workspace.unknownTypeMessage' => ({required Object id}) => 'It was made with a newer version of Agora (type "${id}"). Update the app to open it.',
			'workspace.searchNotebook' => ({required Object issue}) => 'Look for workbook ${issue}',
			'workspace.importNotebook' => 'Import notebook (.epub)',
			'workspace.importWebMessage' => 'In the browser the notebook cannot download itself: jw.org serves the file from a server that does not allow it. Download it from jw.org and open it here.',
			'workspace.importDone' => ({required Object issue, required Object n}) => 'Notebook ${issue} imported (${n} weeks).',
			'workspace.importNotWorkbook' => 'That file is not a Life and Ministry workbook. Look for the .epub from jw.org.',
			'workspace.importTitle' => 'Load notebook',
			'workspace.importIntro' => 'The browser cannot download it by itself. Two steps:',
			'workspace.importStepDownload' => 'Download the notebook from jw.org',
			'workspace.importStepOpen' => 'Open it here',
			'workspace.importPick' => 'Choose .epub file',
			'workspace.importDownload' => 'Download',
			'workspace.importLoaded' => 'Already loaded',
			'workspace.importMissing' => 'Not loaded yet',
			'workspace.importUnavailable' => 'jw.org hasn\'t published it yet',
			'workspace.importStepOpenHint' => 'Choose the .epub you just downloaded.',
			'workspace.importDropHere' => 'Drop the .epub you downloaded here',
			'workspace.importDropOr' => 'or choose it with the button below',
			'workspace.importCta' => 'Load notebook',
			'workspace.assignee' => 'Assign…',
			'workspace.duration' => ({required Object n}) => '${n} min',
			'workspace.songTag' => 'Song',
			'workspace.chairmanTag' => 'Handled by the chairman',
			'workspace.slotConductor' => 'Conductor',
			'workspace.slotReader' => 'Reader',
			'workspace.slotStudent' => 'Student',
			_ => null,
		} ?? switch (path) {
			'workspace.slotAssistant' => 'Assistant',
			'workspace.slotInCharge' => 'In charge',
			'workspace.slotSpeaker' => 'Speaker',
			'workspace.slotAux' => ({required Object label}) => '${label} · Aux.',
			'workspace.editTitle' => 'Edit title',
			'workspace.editTitleHint' => 'Assignment title',
			'workspace.restoreTitle' => 'Reset',
			'relativeTime.now' => 'just now',
			'relativeTime.minutes' => ({required Object n}) => '${n} min ago',
			'relativeTime.hours' => ({required Object n}) => '${n} h ago',
			'relativeTime.days' => ({required Object n}) => '${n} d ago',
			'program.song' => ({required Object n}) => 'Song ${n}',
			'program.openingWords' => 'Opening Comments',
			'program.closingWords' => 'Concluding Comments',
			'program.circuitOverseerTalk' => 'Circuit Overseer\'s Talk',
			'program.partWithDuration' => ({required Object title, required Object n}) => '${title} (${n} mins.)',
			'program.commentsWithDuration' => ({required Object title, required Object n}) => '${title} (${n} min.)',
			'program.roleStudent' => 'Student:',
			'program.roleStudentAssistant' => 'Student/Assistant:',
			'program.roleConductorReader' => 'Conductor/Reader:',
			'program.rolePrayer' => 'Prayer:',
			'program.roleSpeaker' => 'Speaker:',
			'program.title' => 'Midweek Meeting Program',
			'program.weeklyReading' => 'WEEKLY BIBLE READING',
			'program.chairman' => 'Chairman: ',
			'program.mainHall' => 'Main Hall',
			'program.auxRoom' => 'Auxiliary Classroom',
			'program.sectionTreasures' => 'TREASURES FROM GOD\'S WORD',
			'program.sectionMinistry' => 'APPLY YOURSELF TO THE FIELD MINISTRY',
			'program.sectionChristianLife' => 'LIVING AS CHRISTIANS',
			'rota.title' => 'Congregation duties',
			'rota.notApplicable' => '—',
			'rota.legend' => '— The post is not filled at that meeting.',
			'rota.dayMonday' => 'MON',
			'rota.dayTuesday' => 'TUE',
			'rota.dayWednesday' => 'WED',
			'rota.dayThursday' => 'THU',
			'rota.dayFriday' => 'FRI',
			'rota.daySaturday' => 'SAT',
			'rota.daySunday' => 'SUN',
			'rota.dayColumn' => 'DAY',
			'rota.revision' => ({required Object n}) => 'REV. ${n}',
			'rota.weeksTab' => 'Weeks',
			'rota.emptyTitle' => 'This sheet cannot be built yet.',
			'rota.emptyMessage' => 'Its month or the congregation\'s meeting days are missing.',
			'rota.noPosts' => 'This congregation\'s catalogue has no active posts for this program.',
			'rota.configureTitle' => 'A post missing, or one too many?',
			'rota.configureDesc' => 'The congregation\'s catalogue decides which columns this sheet carries.',
			'rota.configure' => 'Configure the catalogue',
			'rota.autofillTitle' => 'Let Agora spread it out?',
			'rota.autofillDesc' => 'It proposes one name per post, sharing the load. Nothing is saved until you accept it.',
			'rota.autofill' => 'Fill the month',
			'rota.proposalTitle' => 'The month\'s proposal',
			'rota.proposalDesc' => 'Look it over before it becomes paper.',
			'rota.proposalNames' => ({required Object n, required Object people}) => '${n} names over ${people} people.',
			'rota.proposalSpread' => ({required Object min, required Object max}) => 'Between ${min} and ${max} turns each.',
			'rota.proposalFull' => 'Everything is already assigned: there is no post left to fill.',
			'rota.proposalNobody' => 'Nobody can take these posts yet.',
			'rota.proposalUnfilledTitle' => 'Nobody available',
			'rota.proposalUnfilled' => ({required Object post, required Object meeting}) => '${post}, ${meeting}',
			'rota.proposalUnfilledHint' => 'These stay empty. Fill them by hand, or enable somebody else for the post.',
			'rota.proposalAccept' => 'Accept and write',
			'rota.autofillDone' => ({required Object n}) => '${n} names written.',
			'rota.autofillFailed' => 'The proposal could not be written. The month is as it was.',
			'rota.clashTitle' => 'Two posts',
			'rota.clash' => ({required Object name}) => '${name} already has another post at this meeting.',
			'rota.clashExportDesc' => 'Some people are down for two posts at one meeting. Fix it before printing, or export the sheet as it is.',
			'rota.clashExportAnyway' => 'Export anyway',
			'programTypes.mwbS140' => 'Midweek meeting',
			'programTypes.attendantsAv' => 'Attendants and audio/video',
			'programTypes.include' => 'Programs in this project',
			'programTypes.includeDesc' => 'Besides the weeks, this project can carry the month\'s programs.',
			'positions.deptMidweek' => 'Midweek meeting',
			'positions.chairman' => 'Chairman',
			'positions.part' => 'Program part',
			'positions.student' => 'Student',
			'positions.studentAssistant' => 'Student and assistant',
			'positions.conductorReader' => 'Conductor and reader',
			'positions.prayer' => 'Prayer',
			'positions.speaker' => 'Speaker',
			'positions.deptAttendants' => 'Attendants',
			'positions.deptAudioVideo' => 'Audio and video',
			'positions.deptWeekend' => 'Weekend program',
			'positions.entranceAttendant' => 'Entrance',
			'positions.auditoriumAttendant' => 'Auditorium',
			'positions.parkingAttendant' => 'Parking',
			'positions.security' => 'Additional security',
			'positions.sound' => 'Audio',
			'positions.video' => 'Video',
			'positions.microphone1' => 'Microphone 1',
			'positions.microphone2' => 'Microphone 2',
			'positions.platform' => 'Platform',
			'positions.videoConference' => 'Video conference',
			'positions.weekendChairman' => 'Chairman',
			'positions.openingPrayer' => 'Opening prayer',
			'positions.publicTalkSpeaker' => 'Public talk speaker',
			'positions.watchtowerConductor' => 'Watchtower conductor',
			'positions.watchtowerReader' => 'Watchtower reader',
			'positions.closingPrayer' => 'Closing prayer',
			'positions.catalogueTitle' => 'Position catalogue',
			'positions.catalogueDesc' => 'The posts this congregation fills. Remove the ones it does not use and rename the ones it calls something else.',
			'positions.catalogueEmpty' => 'The catalogue is created with the first program.',
			'positions.pruned' => 'Unused',
			'positions.prune' => 'Remove from the catalogue',
			'positions.restore' => 'Use again',
			'positions.edit' => 'Configure post',
			'positions.moveUp' => 'Move up',
			'positions.moveDown' => 'Move down',
			'positions.nameLabel' => 'Name',
			'positions.nameHint' => 'What the congregation calls it',
			'positions.nameReset' => 'Use the default name',
			'positions.perMeeting' => 'People per meeting',
			'positions.minLabel' => 'Minimum',
			'positions.maxLabel' => 'Maximum',
			'positions.capacity' => ({required Object min, required Object max}) => '${min} to ${max} per meeting',
			'positions.capacityOne' => 'One person per meeting',
			'positions.appliesToLabel' => 'Which meetings',
			'positions.appliesMidweek' => 'Midweek',
			'positions.appliesWeekend' => 'Weekend',
			'positions.appliesBoth' => 'Both',
			'positions.rotationLabel' => 'Assignment',
			'positions.rotationRotate' => 'Rotate among those who can',
			'positions.rotationRepeat' => 'Repeat whoever held it',
			'positions.privilegeLabel' => 'Requires',
			'positions.privilegeNone' => 'Nobody in particular',
			'positions.targetGroup' => 'Assigned to a group',
			'positions.canHold' => 'Can hold',
			'positions.canHoldDesc' => 'The posts this person can be assigned to. With none ticked they are left out of every rota.',
			'positions.canHoldEmpty' => 'The catalogue is created with the first program.',
			'groups.roleMember' => 'Publisher',
			'groups.roleOverseer' => 'Overseer',
			'groups.roleAssistant' => 'Assistant',
			'groups.title' => 'Field service groups',
			'groups.subtitle' => 'How the congregation is organised for the ministry',
			'groups.add' => 'Add group',
			'groups.defaultName' => ({required Object n}) => 'Group ${n}',
			'groups.rename' => 'Rename',
			'groups.delete' => 'Delete group',
			'groups.deleteConfirm' => ({required num n, required Object name}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, zero: '${name} will be deleted. It has no publishers; nobody is removed from the directory.', one: '${name} will be deleted. Its publisher is left with no group; nobody is removed from the directory.', other: '${name} will be deleted. Its ${n} publishers are left with no group; nobody is removed from the directory.', ), 
			'groups.members' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 publisher', other: '${n} publishers', ), 
			'groups.groupField' => 'Field service group',
			'groups.roleField' => 'In the group they are',
			'groups.ungrouped' => 'No group',
			'groups.ungroupedDesc' => 'Publishers not in a group yet.',
			'groups.place' => 'Place in a group',
			'groups.emptyNoData' => 'No groups yet.\nAdd the first one with "Add group".',
			'groups.emptyGroup' => 'This group has no publishers yet.',
			'groups.warnNoOverseer' => 'No overseer assigned.',
			'groups.warnOverseerNotElder' => 'The overseer is not an elder. That is possible where elders are few, but it is worth checking.',
			'groups.warnSeveralOverseers' => 'There is more than one overseer in this group.',
			_ => null,
		};
	}
}
