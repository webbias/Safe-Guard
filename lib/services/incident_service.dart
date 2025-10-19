import 'package:guardian_shield/models/public_incident.dart';
import 'package:guardian_shield/services/supabase_service.dart';

class IncidentService {
  Future<PublicIncident?> createIncident({
    required String userId,
    required String title,
    required String description,
    required double latitude,
    required double longitude,
    String? locationAddress,
    List<String> mediaUrls = const [],
  }) async {
    try {
      print('🔍 Starting incident creation...');
      print('🔐 User ID: $userId');
      print('📍 Title: $title');
      print('📷 Media URLs: ${mediaUrls.length} files');

      // Don't generate UUID manually - let database handle it
      // Only send fields that user provides, not defaults
      final insertData = {
        'user_id': userId, // snake_case for database
        'title': title,
        'description': description,
        'latitude': latitude,
        'longitude': longitude,
        'location_address': locationAddress,
        'media_urls': mediaUrls,
        // Don't include: id, upvotes, downvotes, upvoted_by, downvoted_by, created_at, updated_at
        // Database will set these automatically
      };

      print('🛰️ Inserting incident into Supabase...');
      print('📦 Insert data: $insertData');

      final response = await SupabaseService.client
          .from('public_incidents')
          .insert(insertData)
          .select()
          .single();

      print('✅ Insert successful!');
      print('📋 Response: $response');

      return PublicIncident.fromJson(response);
    } catch (e, stack) {
      print('❌ Failed to insert incident: $e');
      print('📚 Error type: ${e.runtimeType}');
      print('📜 Stack trace:');
      print(stack);

      // Provide helpful error messages
      final errorMsg = e.toString().toLowerCase();
      if (errorMsg.contains('violates') || errorMsg.contains('constraint')) {
        print(
            '⚠️ Database constraint violation - likely user_id foreign key issue');
        print('💡 Make sure user exists in public.users table');
      } else if (errorMsg.contains('permission') ||
          errorMsg.contains('policy')) {
        print('⚠️ Permissions/RLS policy issue - check your Supabase policies');
      } else if (errorMsg.contains('column')) {
        print('⚠️ Column mismatch - check field names match database schema');
      }

      return null;
    }
  }

  Future<List<PublicIncident>> getAllIncidents() async {
    try {
      print('📋 Fetching incidents from Supabase...');

      final response = await SupabaseService.client
          .from('public_incidents')
          .select()
          .order('created_at', ascending: false);

      print('✅ Fetched ${response.length} incidents');

      if (response.isEmpty) {
        print('⚠️ No incidents found in database');
      } else {
        print('📄 First incident: ${response.first['title']}');
      }

      return (response as List)
          .map((json) => PublicIncident.fromJson(json))
          .toList();
    } catch (e, stack) {
      print('❌ Failed to fetch incidents: $e');
      print('📚 Error type: ${e.runtimeType}');
      print('📜 Stack trace:');
      print(stack);
      return [];
    }
  }

  Future<bool> upvoteIncident(String incidentId, String userId) async {
    try {
      print('👍 Upvoting incident $incidentId by user $userId');

      final incident = await _getIncident(incidentId);
      if (incident == null) {
        print('❌ Incident not found');
        return false;
      }

      final upvotedBy = List<String>.from(incident.upvotedBy);
      final downvotedBy = List<String>.from(incident.downvotedBy);

      // Remove from downvotes if present
      if (downvotedBy.contains(userId)) {
        downvotedBy.remove(userId);
      }

      // Toggle upvote
      if (upvotedBy.contains(userId)) {
        upvotedBy.remove(userId);
      } else {
        upvotedBy.add(userId);
      }

      await SupabaseService.client.from('public_incidents').update({
        'upvotes': upvotedBy.length,
        'downvotes': downvotedBy.length,
        'upvoted_by': upvotedBy,
        'downvoted_by': downvotedBy,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', incidentId);

      print('✅ Upvote successful');
      return true;
    } catch (e, stack) {
      print('❌ Failed to upvote: $e');
      print(stack);
      return false;
    }
  }

  Future<bool> downvoteIncident(String incidentId, String userId) async {
    try {
      print('👎 Downvoting incident $incidentId by user $userId');

      final incident = await _getIncident(incidentId);
      if (incident == null) {
        print('❌ Incident not found');
        return false;
      }

      final upvotedBy = List<String>.from(incident.upvotedBy);
      final downvotedBy = List<String>.from(incident.downvotedBy);

      // Remove from upvotes if present
      if (upvotedBy.contains(userId)) {
        upvotedBy.remove(userId);
      }

      // Toggle downvote
      if (downvotedBy.contains(userId)) {
        downvotedBy.remove(userId);
      } else {
        downvotedBy.add(userId);
      }

      await SupabaseService.client.from('public_incidents').update({
        'upvotes': upvotedBy.length,
        'downvotes': downvotedBy.length,
        'upvoted_by': upvotedBy,
        'downvoted_by': downvotedBy,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', incidentId);

      print('✅ Downvote successful');
      return true;
    } catch (e, stack) {
      print('❌ Failed to downvote: $e');
      print(stack);
      return false;
    }
  }

  Future<PublicIncident?> _getIncident(String incidentId) async {
    try {
      final response = await SupabaseService.client
          .from('public_incidents')
          .select()
          .eq('id', incidentId)
          .single();

      return PublicIncident.fromJson(response);
    } catch (e) {
      print('❌ Failed to get incident: $e');
      return null;
    }
  }
}
