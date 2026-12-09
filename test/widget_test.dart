import 'package:flutter_test/flutter_test.dart';

import 'package:deporte_salud/core/utils/search_utils.dart';
import 'package:deporte_salud/features/diseases/selected_disease_provider.dart';
import 'package:deporte_salud/features/profile/equipment_provider.dart';
import 'package:deporte_salud/features/workouts/domain/daily_workout_generator.dart';

void main() {
  group('DiseaseStage & filtrado por estadio', () {
    test('parse reconoce los 4 estadios actuales y valores legados', () {
      expect(DiseaseStage.parse('Estadio 0 · Inicial'), DiseaseStage.estadio0);
      expect(DiseaseStage.parse('Estadio I · Leve'), DiseaseStage.leve);
      expect(DiseaseStage.parse('Estadio II · Moderado'), DiseaseStage.moderado);
      expect(DiseaseStage.parse('Estadio III · Avanzado'), DiseaseStage.avanzado);

      expect(DiseaseStage.parse('Principiante'), DiseaseStage.leve);
      expect(DiseaseStage.parse('Intermedio'), DiseaseStage.moderado);
      expect(DiseaseStage.parse('Avanzado'), DiseaseStage.avanzado);
      expect(DiseaseStage.parse('Estadio IV · Severo'), DiseaseStage.avanzado);
      expect(DiseaseStage.parse(null), isNull);
      expect(DiseaseStage.parse(''), isNull);
    });

    test('matchesStage exige coincidencia exacta o contenido para todos (null)', () {
      final userStage = DiseaseStage.moderado.label;
      expect(matchesStage(null, userStage), isTrue);
      expect(matchesStage(DiseaseStage.moderado.label, userStage), isTrue);
      expect(matchesStage(DiseaseStage.leve.label, userStage), isFalse);
      expect(matchesStage(DiseaseStage.avanzado.label, userStage), isFalse);
      expect(matchesStage(DiseaseStage.estadio0.label, null), isTrue);
    });

    test('matchesCondition respeta entrenamiento general, condición y estadio', () {
      const condA = 'cond_a';
      const condB = 'cond_b';
      final stage2 = DiseaseStage.moderado.label;

      expect(matchesCondition([condB], kGeneralTrainingId, stage2, DiseaseStage.estadio0.label), isTrue);
      expect(matchesCondition([condA], condA, stage2, stage2), isTrue);
      expect(matchesCondition([condA], condA, stage2, null), isTrue);
      expect(matchesCondition([condA], condA, stage2, DiseaseStage.leve.label), isFalse);
      expect(matchesCondition([condB], condA, stage2, stage2), isFalse);
    });
  });

  group('DailyWorkoutGenerator', () {
    test('es determinista para el mismo usuario, enfermedad y fecha', () {
      final ids = ['w1', 'w2', 'w3', 'w4', 'w5'];
      final a = DailyWorkoutGenerator.generate(
        uid: 'u1',
        diseaseId: 'd1',
        dateKey: '2026-11-26',
        availableIds: ids,
        count: 1,
      );
      final b = DailyWorkoutGenerator.generate(
        uid: 'u1',
        diseaseId: 'd1',
        dateKey: '2026-11-26',
        availableIds: List.of(ids.reversed),
        count: 1,
      );
      expect(a, equals(b));
      expect(a, hasLength(1));
    });

    test('evita sesiones recientes cuando hay suficientes alternativas', () {
      final picked = DailyWorkoutGenerator.generate(
        uid: 'u1',
        diseaseId: 'd1',
        dateKey: '2026-11-26',
        availableIds: ['w1', 'w2'],
        recentIds: {'w1'},
        count: 1,
      );
      expect(picked, equals(['w2']));
    });
  });

  group('Búsqueda sin tildes y filtrado de material', () {
    test('containsNormalized ignora tildes y mayúsculas', () {
      expect(containsNormalized('Riñón crónico', 'riñon'), isTrue);
      expect(containsNormalized('Banda Elástica', 'elastica'), isTrue);
      expect(containsNormalized('Artrosis', 'ártrósís'), isTrue);
      expect(containsNormalized('Rodilla', 'cadera'), isFalse);
    });

    test('matchesEquipment respeta material disponible del usuario', () {
      expect(matchesEquipment(['Banda Elástica'], null), isTrue);
      expect(matchesEquipment(['Sin material'], <String>{}), isTrue);
      expect(matchesEquipment(const [], <String>{}), isTrue);
      expect(matchesEquipment(['Esterilla'], {'Esterilla', 'Silla'}), isTrue);
      expect(
        matchesEquipment(['Esterilla', 'Banda Elástica'], {'Esterilla'}),
        isFalse,
      );
    });
  });
}
