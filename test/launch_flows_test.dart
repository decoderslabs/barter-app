import 'package:flutter_test/flutter_test.dart';

import 'package:barter_app/features/brand/create_offer/create_offer_wizard_provider.dart';

void main() {
  group('CreateOfferWizardNotifier', () {
    test('updates details, requirements, rights and resets cleanly', () {
      final notifier = CreateOfferWizardNotifier();

      expect(notifier.state.title, 'TaskFlow Pro Annual');
      expect(notifier.state.quantity, 10);

      notifier.updateDetails(
        title: 'Glow Lab Serum Kit',
        description: '3-step skincare bundle',
        type: 'Products',
        quantity: 25,
        estimatedValue: 2500,
        currency: 'INR',
      );
      expect(notifier.state.title, 'Glow Lab Serum Kit');
      expect(notifier.state.type, 'Products');
      expect(notifier.state.quantity, 25);

      notifier.updateRequirements(
        contentAsk: ['IG Reel', 'Instagram Story Set'],
        kpiPreferences: ['Min Followers: 10K'],
      );
      expect(notifier.state.contentAsk, ['IG Reel', 'Instagram Story Set']);

      notifier.updateRights(
        rightsTier: 'Tier 3: Paid Usage License',
        rawFilesRequired: false,
        exclusivity: true,
        customTerms: 'No competitor promos for 30d',
      );
      final json = notifier.state.toJson();
      expect(json['rights_tier'], 'Tier 3: Paid Usage License');
      expect(json['raw_files_required'], 0);
      expect(json['exclusivity'], true);
      expect(json['custom_terms'], 'No competitor promos for 30d');

      notifier.reset();
      expect(notifier.state.title, 'TaskFlow Pro Annual');
      expect(notifier.state.quantity, 10);
    });
  });
}
