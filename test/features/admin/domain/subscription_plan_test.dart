import 'package:flutter_test/flutter_test.dart';
import 'package:kosh_vio/features/admin/domain/entities/subscription_plan.dart';

void main() {
  group('subscription plan duration', () {
    test('month expiry clamps the day and preserves time', () {
      final start = DateTime.utc(2026, 1, 31, 14, 25, 30, 400, 500);

      final expiry = addPlanDuration(start, 1, PlanDurationUnit.month);

      expect(expiry, DateTime.utc(2026, 2, 28, 14, 25, 30, 400, 500));
    });

    test('renewal extends from a future expiry with exact short duration', () {
      final currentExpiry = DateTime.utc(2026, 7, 26, 10);

      final expiry = addPlanDuration(currentExpiry, 2, PlanDurationUnit.hour);

      expect(expiry, DateTime.utc(2026, 7, 26, 12));
    });

    test(
      'legacy month duration remains available for Firestore validation',
      () {
        const monthly = SubscriptionPlan(
          id: 'monthly',
          label: 'One month',
          durationValue: 1,
          durationUnit: PlanDurationUnit.month,
          price: 200,
        );
        const trial = SubscriptionPlan(
          id: 'trial',
          label: 'Trial',
          durationValue: 10,
          durationUnit: PlanDurationUnit.minute,
          price: 0,
        );

        expect(monthly.durationMonths, 1);
        expect(trial.durationMonths, 0);
      },
    );
  });
}
