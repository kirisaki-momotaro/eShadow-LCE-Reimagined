import 'package:flutter/widgets.dart';

class StudioStrings {
  StudioStrings(Locale locale) : _greek = locale.languageCode == 'el';

  final bool _greek;

  String _text(String english, String greek) => _greek ? greek : english;

  String get figures => _text('Figures', 'Φιγούρες');
  String get scenery => _text('Scenery', 'Σκηνικά');
  String get videoEditor => _text('Video editor', 'Επεξεργασία βίντεο');
  String get videoProjectFailed => _text(
    'Could not open the video project.',
    'Το άνοιγμα του έργου βίντεο απέτυχε.',
  );
  String get pin => _text('Pin', 'Καρφίτσωμα');
  String get unpin => _text('Unpin', 'Ξεκαρφίτσωμα');
  String get stage => _text('Stage', 'Σκηνή');
  String get play => _text('Play', 'Έναρξη');
  String get figuresHint => _text(
    'Choose the figures you want to bring to the stage.',
    'Διάλεξε τις φιγούρες που θέλεις να φέρεις στη σκηνή.',
  );
  String get sceneryHint => _text(
    'Choose a backdrop and props to set the scene.',
    'Διάλεξε ένα φόντο και αντικείμενα για τη σκηνή.',
  );
  String get createFigure => _text('Create a figure', 'Δημιουργία φιγούρας');
  String get createScenery => _text('Create scenery', 'Δημιουργία σκηνικού');
  String get language => _text('Language', 'Γλώσσα');
  String get activeLanguage => _text('English', 'Ελληνικά');
  String get catalogFailed => _text(
    'Could not open the library.',
    'Το άνοιγμα της βιβλιοθήκης απέτυχε.',
  );
  String get customItemsFailed => _text(
    'Could not open your saved creations.',
    'Το άνοιγμα των αποθηκευμένων δημιουργιών απέτυχε.',
  );
  String get loading => _text('Opening library…', 'Άνοιγμα βιβλιοθήκης…');
  String get tryAgain => _text('Try again', 'Δοκιμή ξανά');
  String get startRecording => _text('Record', 'Εγγραφή');
  String get stopRecording => _text('Stop recording', 'Διακοπή εγγραφής');
  String get saveRecording =>
      _text('Add take to video editor', 'Προσθήκη λήψης στον επεξεργαστή');
  String get discardRecording =>
      _text('Discard recording', 'Διαγραφή εγγραφής');
  String get discardRecordingQuestion =>
      _text('Discard this recording?', 'Να διαγραφεί η εγγραφή;');
  String get recordingSaved => _text(
    'Take added to Video editor.',
    'Η λήψη προστέθηκε στην επεξεργασία βίντεο.',
  );
  String get recordingFailed =>
      _text('Could not record the stage.', 'Η εγγραφή της σκηνής απέτυχε.');
  String get recordingSaveFailed => _text(
    'Could not add the take to the video. Try again.',
    'Η προσθήκη της λήψης απέτυχε. Δοκίμασε ξανά.',
  );
  String get layers => _text('Stage layers', 'Επίπεδα σκηνής');
  String get layersHint => _text(
    'Drag an item up to bring it forward.',
    'Σύρε ένα στοιχείο προς τα πάνω για να έρθει μπροστά.',
  );
  String removeLayer(String name) =>
      _text('Remove $name from stage', 'Αφαίρεση από τη σκηνή: $name');
  String get more => _text('More', 'Περισσότερα');
  String get stageHelp => _text('Stage help', 'Βοήθεια για τη σκηνή');
  String get done => _text('Done', 'Τέλος');
  String get expandStage => _text('Expand stage', 'Μεγέθυνση σκηνής');
  String get exitFullScreen =>
      _text('Exit full screen', 'Έξοδος από πλήρη οθόνη');
  String get clearStage => _text('Clear stage', 'Καθαρισμός σκηνής');
  String get clearStageQuestion =>
      _text('Clear the stage?', 'Να καθαριστεί η σκηνή;');
  String get clearStageHint => _text(
    'This removes all figures, props, and the backdrop from the stage.',
    'Θα αφαιρεθούν όλες οι φιγούρες, τα αντικείμενα και το φόντο από τη σκηνή.',
  );
  String get cancel => _text('Cancel', 'Ακύρωση');
  String get emptyStageHint => _text(
    'Choose items from Figures or Scenery to set the stage.',
    'Διάλεξε στοιχεία από τις Φιγούρες ή τα Σκηνικά για να στήσεις τη σκηνή.',
  );
  String get stageHint => _text(
    'Drag figures and props to move them. Right-click a figure or tap with two fingers to flip.',
    'Σύρε τις φιγούρες και τα αντικείμενα για να τα μετακινήσεις. Κάνε δεξί κλικ σε μια φιγούρα ή πάτησε με δύο δάχτυλα για κατοπτρισμό.',
  );
  String get sceneryGestureHint => _text(
    'Scroll or pinch to resize scenery. Drag with the right mouse button or twist with two fingers to turn it. Click or tap an item to see its editing controls.',
    'Άλλαξε το μέγεθος των σκηνικών με τη ροδέλα ή με δύο δάχτυλα. Για περιστροφή, σύρε με το δεξί κουμπί ή στρίψε με δύο δάχτυλα. Επίλεξε ένα στοιχείο για να εμφανιστούν οι επιλογές επεξεργασίας του.',
  );
  String get selectStageItem => _text('Select an item', 'Επιλογή στοιχείου');
  String get deselectStageItem =>
      _text('Deselect item', 'Αποεπιλογή στοιχείου');
  String get smaller => _text('Smaller', 'Μικρότερο');
  String get larger => _text('Larger', 'Μεγαλύτερο');
  String get turnLeft => _text('Turn left', 'Στροφή αριστερά');
  String get turnRight => _text('Turn right', 'Στροφή δεξιά');
  String get flipHorizontally =>
      _text('Flip horizontally', 'Οριζόντιος κατοπτρισμός');
  String get backdrop => _text('Backdrop', 'Φόντο');
  String get prop => _text('Prop', 'Αντικείμενο');

  String selected(int count) =>
      _text('$count selected', count == 1 ? '1 επιλογή' : '$count επιλογές');
}
