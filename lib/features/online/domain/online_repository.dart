import 'package:echoes_of_logic/core/crypto/save_envelope.dart';

import 'auth_session.dart';
import 'cloud_save_record.dart';
import 'community_post.dart';

abstract interface class OnlineRepository {
  Future<AuthSession> register({
    required String username,
    required String password,
    bool isChildAccount = false,
    String? parentEmail,
    bool parentalConsentGranted = false,
  });

  Future<AuthSession> login({
    required String username,
    required String password,
  });

  Future<void> updateParentalConsent({
    required String token,
    required bool granted,
  });

  Future<void> uploadCloudSave({
    required String token,
    required SaveEnvelope envelope,
  });

  Future<CloudSaveRecord> fetchCloudSave({
    required String token,
    required String slotId,
    bool fallbackPrevious = false,
  });

  Future<List<CommunityPost>> fetchCommunityPosts({String? regionId});

  Future<CommunityPost> submitCommunityPost({
    required String token,
    required String regionId,
    required String title,
    required String body,
  });
}
