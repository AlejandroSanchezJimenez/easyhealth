import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers.dart';
import '../auth/auth_providers.dart';

/// Opciones de equipamiento disponibles en ejercicios y perfil.
const List<String> kEquipmentOptions = [
  'Sin material',
  'Esterilla',
  'Silla',
  'Banda Elástica',
];

/// Opciones físicas seleccionables por el usuario (excluye "Sin material").
const List<String> kPhysicalEquipmentOptions = [
  'Esterilla',
  'Silla',
  'Banda Elástica',
];

/// ¿Puede el usuario hacer un ejercicio con [exerciseEquipment] teniendo
/// [userEquipment]?
///
/// - Si [userEquipment] es `null`, el usuario no ha configurado filtro de
///   material: todo es compatible.
/// - Si el ejercicio no requiere material (`isEmpty` o solo `'Sin material'`),
///   siempre es compatible.
/// - Si requiere material físico, el usuario debe disponer de todos los
///   elementos necesarios.
bool matchesEquipment(
  List<String> exerciseEquipment,
  Set<String>? userEquipment,
) {
  if (userEquipment == null) return true;
  final required = exerciseEquipment
      .where((e) => e.trim().isNotEmpty && e != 'Sin material')
      .toList();
  if (required.isEmpty) return true;
  return required.every(userEquipment.contains);
}

/// Material disponible del usuario, guardado POR CUENTA (`uid`).
///
/// - `null`: sin configurar (se muestra todo el contenido).
/// - `Set` vacío (`{}`): el usuario indicó "Solo sin material".
/// - `Set` con elementos: material físico del que dispone.
class SelectedEquipmentNotifier extends StateNotifier<Set<String>?> {
  SelectedEquipmentNotifier(this._p, this._uid) : super(_load(_p, _uid));

  final SharedPreferences _p;
  final String? _uid;

  static String _keyFor(String uid) => 'selected_equipment_$uid';

  static Set<String>? _load(SharedPreferences p, String? uid) {
    if (uid == null) return null;
    final list = p.getStringList(_keyFor(uid));
    if (list == null) return null;
    return list.toSet();
  }

  void setEquipment(Set<String>? equipment) {
    final uid = _uid;
    if (uid == null) return;
    state = equipment == null ? null : Set.unmodifiable(equipment);
    if (equipment == null) {
      _p.remove(_keyFor(uid));
    } else {
      _p.setStringList(_keyFor(uid), equipment.toList()..sort());
    }
  }
}

final selectedEquipmentProvider =
    StateNotifierProvider<SelectedEquipmentNotifier, Set<String>?>((ref) {
  final uid = ref.watch(currentUserProvider.select((u) => u?.uid));
  return SelectedEquipmentNotifier(ref.watch(sharedPrefsProvider), uid);
});
