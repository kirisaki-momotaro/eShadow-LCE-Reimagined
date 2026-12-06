import 'package:flutter/widgets.dart';

class VideoEditorStrings {
  VideoEditorStrings(Locale locale) : _greek = locale.languageCode == 'el';

  final bool _greek;
  String _text(String english, String greek) => _greek ? greek : english;

  String get title => _text('Video editor', 'Επεξεργασία βίντεο');
  String get back => _text('Back to stage', 'Πίσω στη σκηνή');
  String get export => _text('Export video', 'Εξαγωγή βίντεο');
  String get exporting => _text('Exporting…', 'Εξαγωγή…');
  String get exported => _text('Video saved.', 'Το βίντεο αποθηκεύτηκε.');
  String get exportError => _text(
    'Could not save the video. Try another location.',
    'Η αποθήκευση του βίντεο απέτυχε. Δοκίμασε άλλη τοποθεσία.',
  );
  String get exportExists => _text(
    'A file already has that name. Choose a new name.',
    'Υπάρχει ήδη αρχείο με αυτό το όνομα. Διάλεξε νέο όνομα.',
  );
  String get previewError => _text(
    'Could not open this part of the recording.',
    'Δεν ήταν δυνατό το άνοιγμα αυτού του τμήματος της εγγραφής.',
  );
  String get editError =>
      _text('Could not save the change.', 'Η αλλαγή δεν αποθηκεύτηκε.');
  String get empty => _text('No takes yet', 'Δεν υπάρχουν λήψεις');
  String get emptyHint => _text(
    'Record a take on the stage to start your video.',
    'Κάνε μια εγγραφή στη σκηνή για να ξεκινήσεις το βίντεό σου.',
  );
  String get play => _text('Play', 'Αναπαραγωγή');
  String get pause => _text('Pause', 'Παύση');
  String get start => _text('Back to start', 'Από την αρχή');
  String get takes => _text('Takes', 'Λήψεις');
  String take(int count) => _text('Take $count', 'Λήψη $count');
  String get recordAnother =>
      _text('Record another take', 'Εγγραφή νέας λήψης');
  String get selectTake => _text(
    'Select a take to show its trim handles.',
    'Επίλεξε μια λήψη για να εμφανιστούν οι λαβές περικοπής.',
  );
  String get trimStart => _text('Trim start', 'Περικοπή αρχής');
  String get trimEnd => _text('Trim end', 'Περικοπή τέλους');
  String get trimming => _text(
    'Drag either edge, or focus it and use the arrow keys.',
    'Σύρε ένα άκρο ή επίλεξέ το και χρησιμοποίησε τα βέλη.',
  );
  String get split => _text('Split here', 'Διαχωρισμός εδώ');
  String get remove => _text('Remove', 'Αφαίρεση');
  String get removeQuestion => _text(
    'Remove this take from the video?',
    'Να αφαιρεθεί αυτή η λήψη από το βίντεο;',
  );
  String get cancel => _text('Cancel', 'Ακύρωση');
}
