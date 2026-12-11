import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../data/dto/proposal_dto.dart';
import '../../providers/api_providers.dart';
import '../../providers/app_providers.dart';
import '../../theme/barter_colors.dart';
import '../../theme/responsive_extension.dart';
import '../../widgets/barter_card.dart';
import '../../widgets/barter_chips.dart';
import '../../widgets/barter_network_image.dart';

class BrandReviewScreen extends ConsumerStatefulWidget {
  const BrandReviewScreen({super.key});

  @override
  ConsumerState<BrandReviewScreen> createState() => _BrandReviewScreenState();
}

class _BrandReviewScreenState extends ConsumerState<BrandReviewScreen> {
  String _sortBy = 'date';
  final Set<String> _busyIds = {};

  Future<void> _accept(ProposalListItemDto proposal) async {
    setState(() => _busyIds.add(proposal.id));
    try {
      await ref.read(proposalRepositoryProvider).acceptProposal(proposal.id);
      ref.invalidate(proposalsListProvider);
      ref.invalidate(myDealsProvider);
      ref.invalidate(brandDashboardProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Accepted @${proposal.creatorUsername}. Deal Room created!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to accept proposal: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(proposal.id));
    }
  }

  Future<void> _decline(ProposalListItemDto proposal) async {
    setState(() => _busyIds.add(proposal.id));
    try {
      await ref.read(proposalRepositoryProvider).declineProposal(proposal.id);
      ref.invalidate(proposalsListProvider);
      ref.invalidate(brandDashboardProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Declined proposal from @${proposal.creatorUsername}.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to decline proposal: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(proposal.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bc = context.barter;
    final wide = context.isWide;
    final proposalsAsync = ref.watch(proposalsListProvider);

    return Scaffold(
      backgroundColor: bc.background,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(wide ? 48 : 20, wide ? 40 : 24, wide ? 48 : 20, 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Review',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => context.push('/brand/proposal-inbox'),
                  icon: Icon(Symbols.inbox, color: bc.onSurfaceVariant),
                  tooltip: 'Proposal Inbox',
                ),
                IconButton(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      builder: (_) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              title: const Text('Sort by Date'),
                              onTap: () {
                                setState(() => _sortBy = 'date');
                                Navigator.pop(context);
                              },
                            ),
                            ListTile(
                              title: const Text('Sort by Status'),
                              onTap: () {
                                setState(() => _sortBy = 'status');
                                Navigator.pop(context);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  icon: Icon(Symbols.sort, color: bc.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Review and manage incoming creator proposals.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: bc.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 28),
            proposalsAsync.when(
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
                    Text('Unable to load proposals: $e'),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => ref.invalidate(proposalsListProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (proposals) {
                final list = List<ProposalListItemDto>.from(proposals);
                if (_sortBy == 'status') {
                  list.sort((a, b) => a.status.compareTo(b.status));
                }
                if (list.isEmpty) {
                  return BarterCard(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Symbols.inbox, size: 42, color: bc.onSurfaceVariant),
                          const SizedBox(height: 12),
                          Text(
                            'No creator proposals to review yet.',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Publish a campaign or invite creators from Discovery to receive proposals.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: bc.onSurfaceVariant),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  children: list.map((p) {
                    final busy = _busyIds.contains(p.id);
                    final isPending = p.status == 'pending' || p.status == 'countered';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ApplicantCard(
                        proposal: p,
                        busy: busy,
                        isPending: isPending,
                        onAccept: isPending && !busy ? () => _accept(p) : null,
                        onDecline: isPending && !busy ? () => _decline(p) : null,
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

class _ApplicantCard extends StatelessWidget {
  const _ApplicantCard({
    required this.proposal,
    required this.busy,
    required this.isPending,
    this.onAccept,
    this.onDecline,
  });

  final ProposalListItemDto proposal;
  final bool busy;
  final bool isPending;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) {
    final bc = context.barter;
    return BarterCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 56,
                  height: 56,
                  color: bc.primary.withValues(alpha: 0.12),
                  child: Center(
                    child: Text(
                      proposal.creatorUsername.isNotEmpty
                          ? proposal.creatorUsername[0].toUpperCase()
                          : 'C',
                      style: TextStyle(
                        color: bc.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '@${proposal.creatorUsername}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      proposal.offerTitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: bc.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              BarterChip(
                label: proposal.status.toUpperCase(),
                variant: BarterChipVariant.mini,
                bgColor: bc.primaryContainer.withValues(alpha: 0.1),
                fgColor: bc.primary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Metric(label: 'Round', value: '${proposal.roundNumber}/3'),
              const SizedBox(width: 24),
              _Metric(label: 'Submitted', value: proposal.createdAt ?? 'Recent'),
            ],
          ),
          if (isPending) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDecline,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: bc.onSurfaceVariant,
                      side: BorderSide(color: bc.outlineVariant.withValues(alpha: 0.3)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('DECLINE'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: onAccept,
                    style: FilledButton.styleFrom(
                      backgroundColor: bc.primary,
                      foregroundColor: bc.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: bc.onPrimary),
                          )
                        : const Text('ACCEPT'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final bc = context.barter;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 10,
                color: bc.onSurfaceVariant.withValues(alpha: 0.55),
              ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}
