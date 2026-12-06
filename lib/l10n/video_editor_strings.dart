import 'package:flutter/widgets.dart';

class VideoEditorStrings {
  VideoEditorStrings(Locale locale) : _greek = locale.languageCode == 'el';

  final bool _greek;
  String _text(String english, String greek) => _greek ? greek : english;

  String get title => _text('Video editor', 'Επεξεργασία βίντεο');
  String get back => _text('Back to stage', 'Πίσω στη σκηνή');
  String get export => _text('Export video', 'Εξαγωγή βίντεο');
  String get fileFormat => _text('File format', 'Μορφή αρχείου');
  String get chooseFile => _text('Choose file', 'Επιλογή αρχείου');
  String get ffmpegMissing => _text(
    'FFmpeg is unavailable for MP4 export. You can export as AVI.',
    'Το FFmpeg δεν είναι διαθέσιμο για εξαγωγή MP4. Μπορείς να κάνεις εξαγωγή σε AVI.',
  );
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
  String get zoomOut => _text('Zoom out timeline', 'Σμίκρυνση χρονογραμμής');
  String get zoomIn => _text('Zoom in timeline', 'Μεγέθυνση χρονογραμμής');
  String take(int count) => _text('Take $count', 'Λήψη $count');
  String get selectTake => _text(
    'Drag a take to move it. Select it to trim.',
    'Σύρε μια λήψη για να τη μετακινήσεις. Επίλεξέ τη για περικοπή.',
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
  String get clearTimeline =>
      _text('Clear timeline', 'Καθαρισμός χρονογραμμής');
  String get clearTimelineQuestion =>
      _text('Clear the timeline?', 'Να καθαριστεί η χρονογραμμή;');
  String get clearTimelineDetail => _text(
    'This permanently deletes every take in the editor.',
    'Θα διαγραφούν οριστικά όλες οι λήψεις από τον επεξεργαστή βίντεο.',
  );
  String get cancel => _text('Cancel', 'Ακύρωση');
}
