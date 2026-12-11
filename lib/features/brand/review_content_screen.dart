import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../data/dto/deal_dto.dart';
import '../../providers/api_providers.dart';
import '../../providers/app_providers.dart';
import '../../theme/barter_colors.dart';
import '../../theme/responsive_extension.dart';
import '../../widgets/barter_card.dart';

class BrandReviewContentScreen extends ConsumerStatefulWidget {
  const BrandReviewContentScreen({super.key});

  @override
  ConsumerState<BrandReviewContentScreen> createState() => _BrandReviewContentScreenState();
}

class _BrandReviewContentScreenState extends ConsumerState<BrandReviewContentScreen> {
  final Set<String> _busyDealIds = {};

  Future<void> _approve(DealListItemDto deal) async {
    setState(() => _busyDealIds.add(deal.id));
    try {
      await ref.read(dealRepositoryProvider).approveDelivery(deal.id);
      ref.invalidate(myDealsProvider);
      ref.invalidate(brandDashboardProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Approved content for ${deal.offerTitle}!')),
        );
        context.push('/deal/${deal.id}/rate-close');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to approve content: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyDealIds.remove(deal.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bc = context.barter;
    final wide = context.isWide;
    final dealsAsync = ref.watch(myDealsProvider);

    return Scaffold(
      backgroundColor: bc.background,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(wide ? 48 : 20, wide ? 40 : 24, wide ? 48 : 20, 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Review Content',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Review and approve content submitted by creators.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: bc.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 32),
            dealsAsync.when(
              loading: () => Center(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: CircularProgressIndicator(color: bc.primary),
                ),
              ),
              error: (e, _) => BarterCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Text('Error loading delivered content: $e'),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => ref.invalidate(myDealsProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (deals) {
                final pendingReview = deals
                    .where((d) => d.status == 'delivered' || d.status == 'revision_requested')
                    .toList();

                if (pendingReview.isEmpty) {
                  return BarterCard(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Symbols.video_library, size: 42, color: bc.onSurfaceVariant),
                          const SizedBox(height: 12),
                          Text(
                            'No submitted content awaiting review.',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Deliverables submitted by creators in active Deal Rooms will appear here.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: bc.onSurfaceVariant),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  children: pendingReview.map((deal) {
                    final busy = _busyDealIds.contains(deal.id);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _ContentCard(
                        deal: deal,
                        busy: busy,
                        bc: bc,
                        onOpenDealRoom: () => context.push('/deal/${deal.id}'),
                        onRequestRevision: () => context.push('/deal/${deal.id}/revision'),
                        onApprove: busy ? null : () => _approve(deal),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.deal,
    required this.busy,
    required this.bc,
    required this.onOpenDealRoom,
    required this.onRequestRevision,
    this.onApprove,
  });

  final DealListItemDto deal;
  final bool busy;
  final BarterColors bc;
  final VoidCallback onOpenDealRoom;
  final VoidCallback onRequestRevision;
  final VoidCallback? onApprove;

  @override
  Widget build(BuildContext context) {
    final creatorName = deal.creatorUsername.isNotEmpty ? '@${deal.creatorUsername}' : 'Creator';
    return BarterCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: bc.primary.withValues(alpha: 0.12),
                child: Text(
                  creatorName[0].toUpperCase(),
                  style: TextStyle(color: bc.primary, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      creatorName,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      deal.offerTitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: bc.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: bc.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  deal.status.toUpperCase().replaceAll('_', ' '),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: bc.onSurfaceVariant,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onOpenDealRoom,
              icon: const Icon(Symbols.open_in_new, size: 16),
              label: const Text('Inspect Submitted Links & Deal Room'),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onRequestRevision,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: bc.onSurfaceVariant,
                    side: BorderSide(color: bc.outlineVariant.withValues(alpha: 0.3)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Symbols.edit, size: 18),
                  label: const Text('REQUEST REVISION'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onApprove,
                  style: FilledButton.styleFrom(
                    backgroundColor: bc.primary,
                    foregroundColor: bc.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: busy
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: bc.onPrimary),
                        )
                      : const Icon(Symbols.check, size: 18),
                  label: const Text('APPROVE'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
