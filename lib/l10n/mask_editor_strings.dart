import 'package:flutter/widgets.dart';

class MaskEditorStrings {
  MaskEditorStrings(Locale locale) : _greek = locale.languageCode == 'el';

  final bool _greek;

  String _text(String english, String greek) => _greek ? greek : english;

  String get title => _text('Adjust cutout', 'Διόρθωση αποκοπής');
  String get erase => _text('Erase', 'Διαγραφή');
  String get restore => _text('Restore', 'Επαναφορά');
  String get brushSize => _text('Brush size', 'Μέγεθος πινέλου');
  String get undo => _text('Undo', 'Αναίρεση');
  String get apply => _text('Apply', 'Εφαρμογή');
  String get applying => _text('Applying…', 'Εφαρμογή…');
  String get cancel => _text('Cancel', 'Ακύρωση');
  String get canvas => _text('Cutout canvas', 'Καμβάς αποκοπής');
  String get canvasHint => _text(
    'Move with the arrow keys and press Space to paint.',
    'Μετακίνησε το πινέλο με τα βέλη και πάτησε το διάστημα για να ζωγραφίσεις.',
  );
  String get openFailed => _text(
    'Could not open the cutout for editing.',
    'Το άνοιγμα της αποκοπής για επεξεργασία απέτυχε.',
  );
  String get applyFailed => _text(
    'Could not apply the brush edits. Try again.',
    'Η εφαρμογή των διορθώσεων απέτυχε. Δοκίμασε ξανά.',
  );
}
