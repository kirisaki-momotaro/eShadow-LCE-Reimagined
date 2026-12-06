import 'package:flutter/widgets.dart';

class RigStrings {
  RigStrings(Locale locale) : _greek = locale.languageCode == 'el';

  final bool _greek;

  String _text(String english, String greek) => _greek ? greek : english;

  String get cutHint => _text(
    'Tap around a piece to trace its outline, then select Finish piece.',
    'Πάτησε γύρω από ένα κομμάτι για να σχεδιάσεις το περίγραμμά του και μετά επίλεξε Ολοκλήρωση κομματιού.',
  );
  String get wholeImage => _text('Use whole image', 'Χρήση ολόκληρης εικόνας');
  String get connectAll => _text(
    'Connect all pieces before saving the figure.',
    'Ένωσε όλα τα κομμάτια πριν αποθηκεύσεις τη φιγούρα.',
  );
  String get finishPiece => _text('Finish piece', 'Ολοκλήρωση κομματιού');
  String get undoPoint => _text('Undo point', 'Αναίρεση σημείου');
  String get pieceName => _text('Piece name', 'Όνομα κομματιού');
  String piece(int index) => _text('Piece $index', 'Κομμάτι $index');
  String get pieces => _text('Pieces', 'Κομμάτια');
  String get remove => _text('Remove', 'Αφαίρεση');
  String get outlineError => _text(
    'Check the outline and give the piece a unique name.',
    'Έλεγξε το περίγραμμα και δώσε στο κομμάτι ένα μοναδικό όνομα.',
  );
  String get jointHint => _text(
    'Choose two pieces, then tap a pivot on each piece.',
    'Διάλεξε δύο κομμάτια και πάτησε σε κάθε κομμάτι για να ορίσεις ένα σημείο περιστροφής.',
  );
  String get parent => _text('First piece', 'Πρώτο κομμάτι');
  String get child => _text('Second piece', 'Δεύτερο κομμάτι');
  String pivotOn(String name) =>
      _text('Tap a pivot on $name.', 'Όρισε σημείο περιστροφής στο «$name».');
  String get jointReady => _text(
    'Select Add joint to connect the two pieces.',
    'Επίλεξε Προσθήκη άρθρωσης για να ενώσεις τα κομμάτια.',
  );
  String get undoPivot => _text('Undo pivot', 'Αναίρεση σημείου περιστροφής');
  String get addJoint => _text('Add joint', 'Προσθήκη άρθρωσης');
  String get jointError => _text(
    'These pieces cannot be joined at these points.',
    'Τα κομμάτια δεν μπορούν να ενωθούν σε αυτά τα σημεία.',
  );
  String get joints => _text('Joints', 'Αρθρώσεις');
  String get preview =>
      _text('Preview assembly', 'Προεπισκόπηση συναρμολόγησης');
  String get edit => _text('Back to joints', 'Επιστροφή στις αρθρώσεις');
  String get source => _text('Figure image', 'Εικόνα φιγούρας');
  String get assembled => _text('Assembled figure', 'Συναρμολογημένη φιγούρα');
  String get imageError => _text(
    'Could not display the photo.',
    'Η εμφάνιση της φωτογραφίας απέτυχε.',
  );
}
