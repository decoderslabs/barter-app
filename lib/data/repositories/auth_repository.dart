import '../../core/auth/token_storage.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/barter_api_client.dart';
import '../dto/user_dto.dart';

class AuthRepository {
  AuthRepository({
    BarterApiClient? client,
    TokenStorage? tokenStorage,
  })  : _client = client ?? BarterApiClient(),
        _tokens = tokenStorage ?? TokenStorage();

  final BarterApiClient _client;
  final TokenStorage _tokens;

  Future<bool> get isLoggedIn => _tokens.hasTokens;

  Future<UserDto> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.postJson(
      '/auth/login',
      body: {'email': email, 'password': password},
      auth: false,
    );
    final access = data['access_token'] as String?;
    final refresh = data['refresh_token'] as String?;
    if (access == null) throw ApiException('Login failed: no token in response');
    await _tokens.saveTokens(access: access, refresh: refresh ?? access);
    if (data['user'] != null) {
      return UserDto.fromJson(data['user'] as Map<String, dynamic>);
    }
    return getMe();
  }

  Future<UserDto> register({
    required String email,
    required String password,
    required String name,
    required String username,
    String? phone,
    required String role,
  }) async {
    final data = await _client.postJson(
      '/register',
      body: {
        'email': email,
        'password': password,
        'password_confirm': password,
        'name': name,
        'username': username,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        'role': role,
      },
      auth: false,
    );
    final access = data['access_token'] as String?;
    final refresh = data['refresh_token'] as String?;
    if (access == null) throw ApiException('Registration failed: no token in response');
    await _tokens.saveTokens(access: access, refresh: refresh ?? access);
    if (data['user'] != null) {
      return UserDto.fromJson(data['user'] as Map<String, dynamic>);
    }
    return getMe();
  }

  Future<UserDto> getMe() async {
    final data = await _client.getJson('/users/me');
    return UserDto.fromJson(data);
  }

  Future<void> logout() async {
    try {
      await _client.postJson('/auth/logout', body: {});
    } catch (_) {
      // Ignore network/token errors when revoking session
    } finally {
      await _tokens.clear();
    }
  }

  Future<void> updateCreatorProfile({
    List<String>? niches,
    List<String>? contentTypes,
    List<String>? interests,
  }) async {
    final body = <String, dynamic>{};
    if (niches != null) body['niches'] = niches;
    if (contentTypes != null) body['content_types'] = contentTypes;
    if (interests != null) body['interests'] = interests;
    await _client.postJson(
      '/users/me/creator-profile',
      body: body,
    );
  }

  Future<void> updateBrandProfile({
    required String companyName,
    required String website,
    String? industry,
    String? category,
    String? city,
    String? country,
    String? bio,
    String? instagram,
    String? logoUrl,
    bool? requestVerification,
  }) async {
    // WordPress custom endpoint uses POST not PATCH.
    // TODO(django-cutover): change back to patchJson.
    await _client.postJson(
      '/users/me/brand-profile',
      body: {
        'company_name': companyName,
        'website': website,
        if (industry != null) 'industry': industry,
        if (category != null) 'category': category,
        if (city != null) 'city': city,
        if (country != null) 'country': country,
        if (bio != null) 'bio': bio,
        if (instagram != null) 'instagram': instagram,
        if (logoUrl != null) 'logo_url': logoUrl,
        if (requestVerification == true) 'verified_request': true,
      },
    );
  }

  Future<void> resendVerificationEmail() async {
    await _client.postJson('/auth/resend-verification');
  }

  Future<void> saveFcmToken(String token) async {
    await _client.postJson('/users/me/fcm-token', body: {'token': token});
  }

  /// Upload media (images/videos)
  /// POST /media/upload
  Future<String> uploadMedia({
    required List<int> bytes,
    required String filename,
  }) async {
    final res = await _client.uploadFile(
      '/media/upload',
      bytes: bytes,
      filename: filename,
    );
    final url = res['url'] as String?;
    if (url == null || url.isEmpty) {
      throw ApiException('Media upload failed: no URL in response');
    }
    return url;
  }

  /// Update basic user profile information
  /// PATCH /users/me
  Future<void> updateProfile({
    String? name,
    String? bio,
    String? locationCity,
    String? locationCountry,
    String? profilePhotoUrl,
    String? coverPhotoUrl,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (bio != null) body['bio'] = bio;
    if (locationCity != null) body['location_city'] = locationCity;
    if (locationCountry != null) body['location_country'] = locationCountry;
    if (profilePhotoUrl != null) body['profile_photo_url'] = profilePhotoUrl;
    if (coverPhotoUrl != null) body['cover_photo_url'] = coverPhotoUrl;
    
    if (body.isNotEmpty) {
      await _client.patchJson('/users/me', body: body);
    }
  }

  Future<void> addSocialAccount(Map<String, dynamic> accountData) async {
    await _client.postJson('/users/me/social-accounts', body: accountData);
  }

  /// Remove a connected social account
  /// DELETE /users/me/social-accounts/{platform}
  Future<void> removeSocialAccount(String platform) async {
    await _client.delete('/users/me/social-accounts/$platform');
  }

  /// Verify social account ownership via verification code
  /// POST /users/me/social-accounts/{platform}/verify
  Future<bool> verifySocialAccount(String platform, {String? verificationCode}) async {
    final data = await _client.postJson(
      '/users/me/social-accounts/$platform/verify',
      body: verificationCode != null ? {'code': verificationCode} : {},
    );
    return data['verified'] as bool? ?? false;
  }

  /// Get OAuth URL for social platform connection
  Future<String> getOAuthUrl(String platform) async {
    final data = await _client.getJson('/auth/oauth/$platform/url');
    return data['auth_url'] as String? ??
        data['url'] as String? ??
        data['authorization_url'] as String? ??
        '';
  }

  /// GET /users/me/profile-stats — barter score, deals history, completion
  Future<Map<String, dynamic>> getProfileStats() async {
    return _client.getJson('/users/me/profile-stats');
  }

  /// GET /users/me/deals-history — paginated
  Future<Map<String, dynamic>> getDealsHistory({int page = 1, int perPage = 10}) async {
    return _client.getJson(
      '/users/me/deals-history',
      queryParameters: {'page': page, 'per_page': perPage},
    );
  }

  /// GET /profiles/{username} — public claimable or showcase profile
  Future<Map<String, dynamic>> getPublicProfile(String username) async {
    final clean = username.trim().replaceFirst(RegExp(r'^@'), '');
    return _client.getJson('/profiles/$clean', auth: false);
  }

  /// POST /profiles/{username}/claim — claim DM-onboarded profile and log in
  Future<UserDto> claimProfile({
    required String username,
    String? claimToken,
    String? claimCode,
    required String password,
    String? email,
    String? name,
    String? phone,
  }) async {
    final clean = username.trim().replaceFirst(RegExp(r'^@'), '');
    final data = await _client.postJson(
      '/profiles/$clean/claim',
      body: {
        if (claimToken != null && claimToken.isNotEmpty) 'claim_token': claimToken,
        if (claimCode != null && claimCode.isNotEmpty) 'claim_code': claimCode,
        'password': password,
        if (email != null && email.isNotEmpty) 'email': email,
        if (name != null && name.isNotEmpty) 'name': name,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      },
      auth: false,
    );
    final access = data['access_token'] as String?;
    final refresh = data['refresh_token'] as String?;
    if (access == null || access.isEmpty) {
      throw ApiException('Claim succeeded but no session token returned');
    }
    await _tokens.saveTokens(access: access, refresh: refresh ?? access);
    if (data['user'] is Map<String, dynamic>) {
      return UserDto.fromJson(data['user'] as Map<String, dynamic>);
    }
    return getMe();
  }
}
