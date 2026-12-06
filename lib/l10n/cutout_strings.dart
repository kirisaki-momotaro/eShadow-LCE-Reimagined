import 'package:flutter/widgets.dart';

class CutoutStrings {
  CutoutStrings(Locale locale) : _greek = locale.languageCode == 'el';

  final bool _greek;

  String _text(String english, String greek) => _greek ? greek : english;

  String get next => _text('Next', 'Επόμενο');
  String get importImage => _text('Import image', 'Εισαγωγή εικόνας');
  String get cutPieces => _text('Cut pieces', 'Κοπή κομματιών');
  String get addJoints => _text('Add joints', 'Προσθήκη αρθρώσεων');
  String get replaceQuestion => _text(
    'Replace the photo and its cut pieces?',
    'Αντικατάσταση της εικόνας και των κομματιών της;',
  );
  String get replace => _text('Replace', 'Αντικατάσταση');
  String get backgroundHint => _text(
    'Remove the background, or continue with the original photo.',
    'Αφαιρέστε το φόντο ή συνεχίστε με την αρχική φωτογραφία.',
  );
  String get useOriginal =>
      _text('Use original photo', 'Χρήση αρχικής φωτογραφίας');
  String get photos => _text('Photos', 'Φωτογραφίες');
  String get importFailed => _text(
    'Could not open this photo. Choose a valid JPEG or PNG file.',
    'Το άνοιγμα της φωτογραφίας απέτυχε. Επιλέξτε ένα έγκυρο αρχείο JPEG ή PNG.',
  );
  String get removalFailed => _text(
    'Could not remove the background. Try again or choose another photo.',
    'Η αφαίρεση φόντου απέτυχε. Δοκιμάστε ξανά ή επιλέξτε άλλη φωτογραφία.',
  );
  String get exportFailed => _text(
    'Could not save the PNG. Choose a new filename in a writable folder.',
    'Η αποθήκευση PNG απέτυχε. Επιλέξτε νέο όνομα αρχείου σε φάκελο όπου μπορείτε να αποθηκεύσετε.',
  );
  String get exported => _text('PNG saved.', 'Το PNG αποθηκεύτηκε.');
  String get importing => _text('Opening photo…', 'Άνοιγμα φωτογραφίας…');
  String get removing => _text('Removing background…', 'Αφαίρεση φόντου…');
  String get exporting => _text('Saving PNG…', 'Αποθήκευση PNG…');
  String get original => _text('Original', 'Πρωτότυπο');
  String get originalHint =>
      _text('Choose a JPEG or PNG photo', 'Επιλέξτε φωτογραφία JPEG ή PNG');
  String get cutout => _text('Cutout', 'Αποκοπή');
  String get cutoutHint =>
      _text('Your cutout will appear here', 'Η αποκοπή θα εμφανιστεί εδώ');
  String titleFor(bool figure) => figure
      ? _text('Create a figure', 'Δημιουργία φιγούρας')
      : _text('Create scenery', 'Δημιουργία σκηνικού');
  String get creatorHint => _text(
    'Drop a JPEG or PNG here, or choose Open photo. You can keep or remove the background.',
    'Σύρετε εδώ μια εικόνα JPEG ή PNG ή επιλέξτε Άνοιγμα φωτογραφίας. Μπορείτε να κρατήσετε ή να αφαιρέσετε το φόντο.',
  );
  String get dropOne => _text(
    'Drop one JPEG or PNG at a time.',
    'Σύρετε μία εικόνα JPEG ή PNG τη φορά.',
  );
  String get backdrop => _text('Backdrop', 'Φόντο');
  String get prop => _text('Movable prop', 'Κινητό αντικείμενο');
  String get libraryName => _text('Name', 'Όνομα');
  String get addToLibrary => _text('Save to library', 'Αποθήκευση στη συλλογή');
  String get saveFailed => _text(
    'Could not save this item. Try again.',
    'Η αποθήκευση απέτυχε. Δοκιμάστε ξανά.',
  );
  String get back => _text('Back', 'Πίσω');
  String get openPhoto => _text('Open photo', 'Άνοιγμα φωτογραφίας');
  String get savePng => _text('Save PNG', 'Αποθήκευση PNG');
  String get removeBackground => _text('Remove background', 'Αφαίρεση φόντου');
}
