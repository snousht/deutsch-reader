import 'package:material_ui/material_ui.dart';

/// False when the system text size is very large (above 1.5×). Segmented buttons then drop their
/// selected tick, so labels like "Medium" keep room and don't break across lines. The selected
/// segment is still shown by its fill, and screen readers still hear "selected".
bool hasRoomForTicks(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) <= 15;
