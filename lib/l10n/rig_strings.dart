import 'package:flutter/widgets.dart';

class RigStrings {
  RigStrings(Locale locale) : _greek = locale.languageCode == 'el';

  final bool _greek;
  String _text(String english, String greek) => _greek ? greek : english;

  String get cutHint => _text(
    'Draw around a piece and lift to cut it. The lasso follows nearby edges.',
    'Σύρε γύρω από ένα κομμάτι και άφησε για να το κόψεις. Το λάσο ακολουθεί τα κοντινά περιγράμματα.',
  );
  String get wholeImage => _text('Use whole image', 'Χρήση ολόκληρης εικόνας');
  String get undoCut => _text('Undo last cut', 'Αναίρεση τελευταίας κοπής');
  String get outlineError => _text(
    'Draw around the piece again to make a cut.',
    'Σύρε ξανά γύρω από το κομμάτι για να το κόψεις.',
  );
  String piece(int index) => _text('Piece $index', 'Κομμάτι $index');
  String removePiece(String name) => _text('Remove $name', 'Αφαίρεση «$name»');
  String get sendToBack => _text('Send to back', 'Μεταφορά στο πίσω επίπεδο');
  String get assemblyHint => _text(
    'Drag pieces into place. Tap where two pieces overlap to add a joint.',
    'Σύρε τα κομμάτια στη θέση τους. Πάτησε εκεί όπου επικαλύπτονται δύο κομμάτια για να τα ενώσεις.',
  );
  String get singlePieceReady => _text(
    'Your figure is ready to save.',
    'Η φιγούρα σου είναι έτοιμη για αποθήκευση.',
  );
  String get connectAll => _text(
    'Connect all pieces before saving the figure.',
    'Ένωσε όλα τα κομμάτια πριν αποθηκεύσεις τη φιγούρα.',
  );
  String get undoJoint =>
      _text('Undo last joint', 'Αναίρεση τελευταίας άρθρωσης');
  String get source => _text('Figure image', 'Εικόνα φιγούρας');
  String get assembled => _text('Figure assembly', 'Συναρμολόγηση φιγούρας');
  String get imageError => _text(
    'Could not display the photo.',
    'Η εμφάνιση της φωτογραφίας απέτυχε.',
  );
}
