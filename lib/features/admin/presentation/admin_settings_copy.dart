abstract final class AdminSettingsCopy {
  static const title = 'Categories & areas';
  static const categories = 'Categories';
  static const areas = 'Arua areas';
  static const addCategory = 'Add category';
  static const addArea = 'Add area';
  static const rename = 'Rename';
  static const renameCategory = 'Rename category';
  static const renameArea = 'Rename area';
  static const deactivate = 'Deactivate';
  static const activate = 'Activate';
  static const seedDefaults = 'Seed defaults';
  static const seedDefaultsDescription =
      'Restore the starter list of listing categories and Arua areas.';
  static const settingsSubtitle =
      'Super admins manage the categories and areas available to listing owners.';
  static const categoryAreaManagement =
      'Manage the active categories and areas available for listings.';
  static const active = 'Active';
  static const inactive = 'Inactive';
  static const retry = 'Retry';
  static const label = 'Label';
  static const save = 'Save';
  static const cancel = 'Cancel';
  static const required = 'Enter a label.';
  static const invalidLabel = 'Use a label between 1 and 60 characters.';
  static const duplicateLabel = 'An item with this label already exists.';
  static const invalidIdentifier =
      'Use a label with at least one letter or number.';
  static const confirmStatusChange = 'Change active status?';
  static const statusChangeDetails =
      'This controls whether the option is available in listing forms.';
  static const confirmSeedDefaults = 'Restore default options?';
  static const seedDefaultsWarning =
      'This replaces the current category and area order and labels with the starter defaults. Existing extra options will be deactivated.';
  static const saved = 'Settings saved.';
  static const seeded = 'Default categories and areas saved.';
  static const error = 'Unable to load or save settings. Try again.';
  static const noOptions = 'No configuration items.';
  static String configuredCount({required int total, required int active}) =>
      '$total items · $active active';
  static const moveUp = 'Move up';
  static const moveDown = 'Move down';
}
