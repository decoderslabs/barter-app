import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../providers/api_providers.dart';
import '../../providers/app_providers.dart';
import '../../theme/barter_colors.dart';
import '../../widgets/barter_appbar.dart';
import '../../widgets/barter_buttons.dart';
import '../../widgets/barter_card.dart';
import '../../widgets/barter_network_image.dart';

class PublicProfileScreen extends ConsumerStatefulWidget {
  const PublicProfileScreen({
    super.key,
    required this.username,
    this.claimToken,
  });

  final String username;
  final String? claimToken;

  @override
  ConsumerState<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends ConsumerState<PublicProfileScreen> {
  late Future<Map<String, dynamic>> _profileFuture;
  final _claimCodeCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isClaiming = false;
  String? _claimError;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  @override
  void didUpdateWidget(covariant PublicProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.username != widget.username) {
      _profileFuture = _loadProfile();
    }
  }

  Future<Map<String, dynamic>> _loadProfile() {
    return ref.read(authRepositoryProvider).getPublicProfile(widget.username);
  }

  @override
  void dispose() {
    _claimCodeCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitClaim(Map<String, dynamic> profile) async {
    final hasToken = widget.claimToken != null && widget.claimToken!.trim().isNotEmpty;
    final hasPlaceholderEmail = profile['has_placeholder_email'] as bool? ?? true;
    final code = _claimCodeCtrl.text.trim().toUpperCase();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final phone = _phoneCtrl.text.trim();

    if (!hasToken && code.isEmpty) {
      setState(() => _claimError = 'Enter the 6-character Claim Code sent in your Instagram DM.');
      return;
    }
    if (hasPlaceholderEmail && (email.isEmpty || !email.contains('@'))) {
      setState(() => _claimError = 'Please enter a valid email address for your account.');
      return;
    }
    if (password.length < 6) {
      setState(() => _claimError = 'Create a password with at least 6 characters.');
      return;
    }

    setState(() {
      _isClaiming = true;
      _claimError = null;
    });

    final ok = await ref.read(authProvider.notifier).claimProfile(
          username: widget.username,
          claimToken: hasToken ? widget.claimToken!.trim() : null,
          claimCode: code.isNotEmpty ? code : null,
          password: password,
          email: email.isNotEmpty ? email : null,
          phone: phone.isNotEmpty ? phone : null,
        );

    if (!mounted) return;

    if (!ok) {
      final err = ref.read(authProvider).error ?? 'Could not claim profile. Check your code and try again.';
      setState(() {
        _isClaiming = false;
        _claimError = err.replaceAll('ApiException: ', '').replaceAll('Exception: ', '');
      });
      return;
    }

    final authState = ref.read(authProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Profile @${widget.username} claimed! Welcome to BARTER.'),
        backgroundColor: Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
    context.go(authState.initialRoute);
  }

  @override
  Widget build(BuildContext context) {
    final bc = context.barter;
    final auth = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: bc.background,
      appBar: BarterAppBar(
        showBrandTitle: true,
        leading: const SizedBox.shrink(),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: () {
                if (auth.isAuthenticated) {
                  context.go(auth.initialRoute);
                } else {
                  context.go('/sign-in');
                }
              },
              child: Text(
                auth.isAuthenticated ? 'Dashboard' : 'Sign In',
                style: TextStyle(
                  color: bc.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: bc.primary));
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return _NotFoundView(
              username: widget.username,
              onRetry: () => setState(() => _profileFuture = _loadProfile()),
            );
          }
          final profile = snapshot.data!;
          final claimed = profile['claimed'] as bool? ?? true;
          final isWide = MediaQuery.of(context).size.width >= 900;

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 48 : 20,
              vertical: 28,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!claimed) _UnclaimedBanner(bc: bc),
                    if (!claimed) const SizedBox(height: 20),
                    if (isWide && !claimed)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: _ProfileShowcaseCard(profile: profile, bc: bc)),
                          const SizedBox(width: 28),
                          Expanded(flex: 5, child: _buildClaimCard(profile, bc)),
                        ],
                      )
                    else ...[
                      _ProfileShowcaseCard(profile: profile, bc: bc),
                      if (!claimed) ...[
                        const SizedBox(height: 24),
                        _buildClaimCard(profile, bc),
                      ] else ...[
                        const SizedBox(height: 24),
                        _ClaimedFooterCta(profile: profile, isAuthenticated: auth.isAuthenticated, bc: bc),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildClaimCard(Map<String, dynamic> profile, BarterColors bc) {
    final hasToken = widget.claimToken != null && widget.claimToken!.trim().isNotEmpty;
    final hasPlaceholderEmail = profile['has_placeholder_email'] as bool? ?? true;

    return BarterCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(28),
      borderColor: bc.primary.withValues(alpha: 0.25),
      borderWidth: 1.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: bc.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Symbols.verified_user, color: bc.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Claim Your Profile',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Set your password to activate @${profile['username'] ?? widget.username}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: bc.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (hasToken)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Symbols.check_circle, color: Colors.green.shade700, size: 18, fill: 1),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Instagram DM magic claim link verified.',
                      style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            TextField(
              controller: _claimCodeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'DM Claim Code',
                hintText: '6-character code from DM (e.g. X7K9M2)',
                prefixIcon: const Icon(Symbols.key),
                filled: true,
                fillColor: bc.surfaceContainerLow,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: hasPlaceholderEmail ? 'Email Address *' : 'Update Email (Optional)',
              hintText: 'you@domain.com',
              prefixIcon: const Icon(Symbols.mail),
              filled: true,
              fillColor: bc.surfaceContainerLow,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'Phone / WhatsApp (Optional)',
              hintText: '+91 9876543210',
              prefixIcon: const Icon(Symbols.phone),
              filled: true,
              fillColor: bc.surfaceContainerLow,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Create Password *',
              hintText: 'At least 6 characters',
              prefixIcon: const Icon(Symbols.lock),
              suffixIcon: IconButton(
                icon: Icon(_obscurePassword ? Symbols.visibility : Symbols.visibility_off),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
              filled: true,
              fillColor: bc.surfaceContainerLow,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          if (_claimError != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bc.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _claimError!,
                style: TextStyle(color: bc.error, fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
          ],
          const SizedBox(height: 20),
          BarterPrimaryButton(
            label: _isClaiming ? 'CLAIMING PROFILE...' : 'CLAIM PROFILE & ENTER APP',
            icon: _isClaiming ? null : Symbols.rocket_launch,
            onPressed: _isClaiming ? null : () => _submitClaim(profile),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => context.go('/sign-in'),
            child: Text(
              'Already claimed this profile? Sign In',
              style: TextStyle(color: bc.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnclaimedBanner extends StatelessWidget {
  const _UnclaimedBanner({required this.bc});

  final BarterColors bc;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: bc.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: bc.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(Symbols.auto_awesome, color: bc.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Your BARTER profile was pre-built from your Instagram DM onboarding chat. Review your info and claim access below.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: bc.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileShowcaseCard extends StatelessWidget {
  const _ProfileShowcaseCard({required this.profile, required this.bc});

  final Map<String, dynamic> profile;
  final BarterColors bc;

  @override
  Widget build(BuildContext context) {
    final name = (profile['name'] as String? ?? '').isNotEmpty
        ? profile['name'] as String
        : '@${profile['username'] ?? ''}';
    final username = profile['username'] as String? ?? '';
    final role = profile['role'] as String? ?? 'creator';
    final bio = profile['bio'] as String? ?? '';
    final city = profile['location_city'] as String? ?? '';
    final country = profile['location_country'] as String? ?? '';
    final photoUrl = profile['profile_photo_url'] as String? ?? '';
    final score = (profile['barter_score'] as num?)?.round() ?? 50;
    final proActive = profile['pro_active'] as bool? ?? false;
    final claimed = profile['claimed'] as bool? ?? true;

    final creatorProfile = profile['creator_profile'] as Map<String, dynamic>? ?? {};
    final niches = (creatorProfile['niches'] as List<dynamic>? ?? const []).cast<String>();
    final contentTypes = (creatorProfile['content_types'] as List<dynamic>? ?? const []).cast<String>();
    final tier = creatorProfile['tier'] as String? ?? 'nano';

    final brandProfile = profile['brand_profile'] as Map<String, dynamic>? ?? {};
    final companyName = brandProfile['company_name'] as String? ?? '';
    final industry = brandProfile['industry'] as String? ?? '';
    final website = brandProfile['website'] as String? ?? '';

    final socials = (profile['social_accounts'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final offers = (profile['active_offers'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final location = [city, country].where((s) => s.isNotEmpty).join(', ');

    return BarterCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 38,
                backgroundColor: bc.primary.withValues(alpha: 0.12),
                child: photoUrl.isNotEmpty
                    ? ClipOval(
                        child: BarterNetworkImage(
                          url: photoUrl,
                          width: 76,
                          height: 76,
                          fit: BoxFit.cover,
                        ),
                      )
                    : Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'B',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: bc.primary,
                        ),
                      ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: bc.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            role == 'brand'
                                ? 'BRAND PARTNER'
                                : role == 'both'
                                    ? 'BRAND & CREATOR'
                                    : '${tier.toUpperCase()} CREATOR',
                            style: TextStyle(
                              color: bc.onPrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        if (proActive)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'PRO MEMBER',
                              style: TextStyle(
                                color: Colors.amber.shade900,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        if (!claimed)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: bc.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'UNCLAIMED PREVIEW',
                              style: TextStyle(
                                color: bc.onSurfaceVariant,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      companyName.isNotEmpty && role == 'brand' ? companyName : name,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '@$username${location.isNotEmpty ? ' • $location' : ''}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: bc.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$score',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: bc.primary,
                        ),
                  ),
                  Text(
                    'BARTER SCORE',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: bc.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (bio.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              bio,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5),
            ),
          ],
          if (socials.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'CONNECTED CHANNELS',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: bc.onSurfaceVariant,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: socials.map((s) {
                final followers = (s['followers'] as num?)?.toInt() ?? 0;
                final eng = s['engagement_rate'] as num?;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: bc.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Symbols.alternate_email, size: 18, color: bc.primary),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${(s['platform'] as String? ?? 'social').toUpperCase()} • ${s['handle'] ?? ''}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          if (followers > 0 || eng != null)
                            Text(
                              '${_formatFollowers(followers)} followers${eng != null ? ' • ${eng.toStringAsFixed(1)}% ER' : ''}',
                              style: TextStyle(fontSize: 11, color: bc.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          if (niches.isNotEmpty || contentTypes.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'NICHES & FORMATS',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: bc.onSurfaceVariant,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...niches.map((n) => Chip(
                      label: Text(n),
                      backgroundColor: bc.primary.withValues(alpha: 0.08),
                      side: BorderSide.none,
                    )),
                ...contentTypes.map((c) => Chip(
                      label: Text(c),
                      backgroundColor: bc.surfaceContainerHigh,
                      side: BorderSide.none,
                    )),
              ],
            ),
          ],
          if (role == 'brand' && (industry.isNotEmpty || website.isNotEmpty)) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: bc.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Symbols.storefront, color: bc.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (industry.isNotEmpty)
                          Text(industry, style: const TextStyle(fontWeight: FontWeight.bold)),
                        if (website.isNotEmpty)
                          Text(website, style: TextStyle(color: bc.onSurfaceVariant, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (offers.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'LIVE BARTER OFFERS',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: bc.onSurfaceVariant,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
            ),
            const SizedBox(height: 10),
            ...offers.map((o) => ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  tileColor: bc.surfaceContainerLow,
                  title: Text(o['title'] as String? ?? 'Offer', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${o['currency'] ?? 'INR'} ${o['estimated_value'] ?? 0} value'),
                  trailing: Icon(Symbols.arrow_forward, color: bc.primary),
                  onTap: () => context.push('/creator/offers/${o['id']}'),
                )),
          ],
        ],
      ),
    );
  }

  static String _formatFollowers(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }
}

class _ClaimedFooterCta extends StatelessWidget {
  const _ClaimedFooterCta({
    required this.profile,
    required this.isAuthenticated,
    required this.bc,
  });

  final Map<String, dynamic> profile;
  final bool isAuthenticated;
  final BarterColors bc;

  @override
  Widget build(BuildContext context) {
    return BarterCard(
      borderRadius: 20,
      padding: const EdgeInsets.all(24),
      backgroundColor: bc.surfaceContainerLow,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Collaborate with @${profile['username'] ?? ''} on BARTER',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Zero cash. Structured deliverables & verified creator-brand escrow.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: bc.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          ElevatedButton(
            onPressed: () => context.go(isAuthenticated ? '/creator/feed' : '/sign-in'),
            style: ElevatedButton.styleFrom(
              backgroundColor: bc.primary,
              foregroundColor: bc.onPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
            child: Text(isAuthenticated ? 'Browse Exchange' : 'Sign In / Apply'),
          ),
        ],
      ),
    );
  }
}

class _NotFoundView extends StatelessWidget {
  const _NotFoundView({required this.username, required this.onRetry});

  final String username;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final bc = context.barter;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Symbols.person_search, size: 64, color: bc.primary),
              const SizedBox(height: 16),
              Text(
                '@$username not found',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'This profile may still be syncing from Instagram DM or the handle may have changed.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: bc.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: onRetry,
                    child: const Text('Retry'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: () => context.go('/welcome'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: bc.primary,
                      foregroundColor: bc.onPrimary,
                    ),
                    child: const Text('Go to Home'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
