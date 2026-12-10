import '../../core/network/barter_api_client.dart';
import '../dto/analytics_dto.dart';
import '../dto/deal_dto.dart';
import '../dto/offer_dto.dart';
import '../dto/paginated_response.dart';
import '../dto/proposal_dto.dart';
import '../dto/user_dto.dart';
import '../mappers/analytics_mapper.dart';
import '../mappers/brand_dashboard_mapper.dart';
import '../models/analytics_model.dart';
import '../models/brand_dashboard_model.dart';
import '../models/brand_profile_model.dart';
import '../models/pipeline_model.dart';
import '../mappers/pipeline_mapper.dart';
import 'auth_repository.dart';
import 'deal_repository.dart';
import 'offer_repository.dart';
import 'proposal_repository.dart';

class BrandRepository {
  BrandRepository({
    BarterApiClient? client,
    AuthRepository? authRepository,
    OfferRepository? offerRepository,
    ProposalRepository? proposalRepository,
    DealRepository? dealRepository,
  })  : _client = client ?? BarterApiClient(),
        _auth = authRepository ?? AuthRepository(client: client),
        _offers = offerRepository ?? OfferRepository(client: client),
        _proposals = proposalRepository ?? ProposalRepository(client: client),
        _deals = dealRepository ?? DealRepository(client: client);

  final BarterApiClient _client;
  final AuthRepository _auth;
  final OfferRepository _offers;
  final ProposalRepository _proposals;
  final DealRepository _deals;

  Future<BrandDashboardData> loadDashboard() async {
    try {
      final dash = await _client.getJson('/brands/dashboard');
      if (dash['user'] is Map<String, dynamic> &&
          dash['offers'] is List &&
          dash['proposals'] is List &&
          dash['deals'] is List) {
        return BrandDashboardMapper.compose(
          user: UserDto.fromJson(dash['user'] as Map<String, dynamic>),
          offers: (dash['offers'] as List)
              .map((e) => OfferListItemDto.fromJson(e as Map<String, dynamic>))
              .toList(),
          proposals: (dash['proposals'] as List)
              .map((e) => ProposalListItemDto.fromJson(e as Map<String, dynamic>))
              .toList(),
          deals: (dash['deals'] as List)
              .map((e) => DealListItemDto.fromJson(e as Map<String, dynamic>))
              .toList(),
          analytics: dash['kpis'] is Map<String, dynamic>
              ? DealsAnalyticsDto.fromJson(dash['kpis'] as Map<String, dynamic>)
              : null,
        );
      }
    } catch (_) {
      // Fallback to parallel aggregation if backend is pre-2.1
    }

    final results = await Future.wait([
      _auth.getMe(),
      _offers.myOffers(),
      _proposals.listProposals(),
      _deals.listDeals(),
      _client
          .getJson('/analytics/deals')
          .then<DealsAnalyticsDto?>((a) => DealsAnalyticsDto.fromJson(a))
          .catchError((_) => null),
    ]);

    return BrandDashboardMapper.compose(
      user: results[0] as UserDto,
      offers: results[1] as List<OfferListItemDto>,
      proposals: results[2] as List<ProposalListItemDto>,
      deals: results[3] as List<DealListItemDto>,
      analytics: results[4] as DealsAnalyticsDto?,
    );
  }

  Future<BrandDiscoveryData> loadDiscovery() async {
    final data = await _client.getJson('/users/creators');
    final creators = PaginatedResponse.fromJson(data, UserDto.fromJson).results;
    return BrandDashboardMapper.fromCreators(creators);
  }

  Future<BrandProfile> loadBrandProfile() async {
    final user = await _auth.getMe();
    final bp = user.brandProfile;
    final score = (user.barterScore is num)
        ? (user.barterScore as num).round()
        : int.tryParse(user.barterScore?.toString() ?? '0') ?? 0;
    return BrandProfile(
      id: user.id,
      name: bp?.companyName ?? user.name,
      tagline: user.bio ?? '',
      logoUrl: bp?.logoUrl ?? user.profilePhotoUrl ?? '',
      coverUrl: user.profilePhotoUrl ?? '',
      website: bp?.website ?? '',
      industry: bp?.industry ?? '',
      location: [user.locationCity, user.locationCountry]
          .where((e) => e != null && e.isNotEmpty)
          .join(', '),
      founded: '',
      verified: user.isVerified || (bp?.domainVerified ?? false),
      description: user.bio ?? '',
      niches: const [],
      stats: const BrandStats(
        activeCampaigns: 0,
        totalCollaborations: 0,
        avgBarterValue: 0,
        creatorsWorkedWith: 0,
        totalReach: 0,
        avgEngagementRate: 0,
      ),
      barterScore: BrandBarterScore(
        overall: score,
        paymentReliability: score,
        communication: score,
        briefClarity: score,
        repeatRate: score,
        label: 'Barter Score',
      ),
      badges: const [],
      activeCampaignPreviews: const [],
      recentCollaborations: const [],
      team: const [],
    );
  }

  Future<AnalyticsPayload> loadAnalytics() async {
    final data = await _client.getJson('/analytics/deals');
    return AnalyticsMapper.fromDealsAnalytics(DealsAnalyticsDto.fromJson(data));
  }

  Future<PipelinePayload> loadPipeline() async {
    final proposals = await _proposals.listProposals();
    final deals = await _deals.listDeals();
    return PipelineMapper.fromProposalsAndDeals(proposals, deals);
  }

  Future<List<Map<String, dynamic>>> loadInbox({String? status}) async {
    final list = await _client.getJsonList(
      '/brands/inbox',
      queryParameters: {if (status != null) 'status': status},
    );
    return list.cast<Map<String, dynamic>>();
  }

  Future<void> inviteCreator(String offerId, String creatorId) async {
    await _client.postJson(
      '/offers/$offerId/invite',
      body: {'creator_id': int.tryParse(creatorId) ?? creatorId},
    );
  }

  Future<void> reportUser({
    required String targetUserId,
    required String reason,
    String? details,
    String? dealId,
  }) async {
    await _client.postJson(
      '/users/$targetUserId/report',
      body: {
        'reason': reason,
        if (details != null) 'details': details,
        if (dealId != null) 'deal_id': int.tryParse(dealId) ?? dealId,
      },
    );
  }

  Future<void> blockUser(String targetUserId) async {
    await _client.postJson(
      '/users/$targetUserId/block',
      body: {},
    );
  }
}
