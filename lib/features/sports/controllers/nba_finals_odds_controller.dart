import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:murcin/const/service/endpoint.dart';
import 'package:murcin/const/service/shared_preference_helper.dart';
import 'package:murcin/features/sports/model/nba_finals_odds_model.dart';

class NbaFinalsOddsController extends GetxController {
  final isLoading = false.obs;
  final isRefreshing = false.obs;
  final isAiLoading = false.obs;

  // Store odds by platform
  final Map<String, List<NbaFinalsOdd>> _platformOdds = {};
  final Map<String, String?> _nextPageUrls = {};

  // Store AI predictions by platform
  final Map<String, Map<String, String>> _aiPredictions = {}; // platform -> {teamName: aiValue}

  // Track saved NBA Finals events by platform
  final Set<String> _savedFanduelEventIds = <String>{};
  final Set<String> _savedDraftkingsEventIds = <String>{};
  final Set<String> _savedBetMgmEventIds = <String>{};

  // NBA Finals odds caching - 24 hours cache for event page
  static const String _nbaFinalsCacheKey = 'cached_nba_finals_odds_v1';
  static const String _nbaFinalsCacheTimestampKey = 'cached_nba_finals_timestamp_v1';
  static const String _nbaFinalsAiCacheKey = 'cached_nba_finals_ai_v1';
  static const Duration _nbaFinalsCacheDuration = Duration(hours: 24);

  // Singleton HTTP client for connection reuse (keep-alive)
  final http.Client httpClient = http.Client();

  // Request deduplication for AI predictions
  final Map<String, Future<http.Response>> _pendingAiRequests = {};

  // Public getters for details page access
  Map<String, Future<http.Response>> get pendingAiRequests => _pendingAiRequests;
  Map<String, Map<String, String>> get aiPredictions => _aiPredictions;

  List<NbaFinalsOdd> getOddsForPlatform(String platform) {
    // Try exact match first
    if (_platformOdds.containsKey(platform)) {
      return _platformOdds[platform] ?? [];
    }
    // Try case-insensitive match
    for (var key in _platformOdds.keys) {
      if (key.toLowerCase() == platform.toLowerCase()) {
        return _platformOdds[key] ?? [];
      }
    }
    return [];
  }

  /// Check if there are more pages to load for a platform
  bool hasMorePages(String platform) {
    return _nextPageUrls[platform] != null;
  }

  /// Get the team with lowest odds (favorite) for a platform
  NbaFinalsOdd? getLowestOddsTeam(String platform) {
    final odds = getOddsForPlatform(platform);
    print('=== getLowestOddsTeam for $platform: ${odds.length} odds ===');
    if (odds.isEmpty) {
      print('No odds for $platform');
      return null;
    }

    NbaFinalsOdd? lowest;
    double lowestValue = double.infinity;

    for (var odd in odds) {
      final value = odd.priceValue;
      print('Team: ${odd.teamName}, Price: ${odd.price}, Value: $value, AI: ${odd.aiPrediction ?? "null"}');
      if (value < lowestValue) {
        lowestValue = value;
        lowest = odd;
      }
    }

    print('Lowest team for $platform: ${lowest?.teamName} at $lowestValue, AI: ${lowest?.aiPrediction ?? "null"}');
    return lowest;
  }

  /// Get AI prediction for a specific team and platform
  String? getAiPrediction(String platform, String teamName) {
    final platformPredictions = _aiPredictions[platform];
    if (platformPredictions == null) return null;

    // Case-insensitive search
    for (var entry in platformPredictions.entries) {
      if (entry.key.toLowerCase() == teamName.toLowerCase()) {
        return entry.value;
      }
    }
    return null;
  }

  /// Check if AI predictions are loaded for a platform
  bool hasAiPredictions(String platform) {
    return _aiPredictions.containsKey(platform) && _aiPredictions[platform]!.isNotEmpty;
  }

  /// Fetch AI predictions for NBA Finals (delegates to fetchAiPredictionsForAllTeams)
  Future<void> fetchAiPredictions(String platform) async {
    await fetchAiPredictionsForAllTeams(platform);
  }

  /// Fetch AI predictions for all teams of a platform in batches of 10,
  /// prioritizing favorites (lowest odds) in the first batch for instant card display.
  Future<void> fetchAiPredictionsForAllTeams(String platform) async {
    final odds = getOddsForPlatform(platform);
    if (odds.isEmpty) return;

    final cacheKey = 'nba_finals_all_$platform';

    // Check if request is already in progress
    if (_pendingAiRequests.containsKey(cacheKey)) {
      print("⏳ AI request already in progress for $platform: $cacheKey");
      return;
    }

    isAiLoading.value = true;
    update();

    final completer = Completer<http.Response>();
    _pendingAiRequests[cacheKey] = completer.future;

    try {
      print('=== Fetching AI Predictions for ALL ${odds.length} teams ($platform) in batches ===');

      // Sort a copy of odds so lowest odds (favorites) are in batch 1
      final sortedOdds = List<NbaFinalsOdd>.from(odds)
        ..sort((a, b) => a.priceValue.compareTo(b.priceValue));

      final batchSize = 10;
      final existingPredictions = _aiPredictions[platform] ?? <String, String>{};
      final allPredictions = Map<String, String>.from(existingPredictions);

      for (int i = 0; i < sortedOdds.length; i += batchSize) {
        final batchEnd = (i + batchSize < sortedOdds.length) ? i + batchSize : sortedOdds.length;
        final batch = sortedOdds.sublist(i, batchEnd);

        // Check if all teams in this batch already have AI predictions
        final missingAny = batch.any((odd) => !allPredictions.containsKey(odd.teamName));
        if (!missingAny && allPredictions.isNotEmpty) {
          continue; // Already has predictions for this batch
        }

        print('Fetching AI batch ${i ~/ batchSize + 1}: teams ${i + 1}-$batchEnd for $platform');

        final teamNames = batch.map((odd) => odd.teamName).toList();
        final teamValues = batch.map((odd) {
          try {
            return (double.parse(odd.price)).toInt();
          } catch (e) {
            return 0;
          }
        }).toList();

        try {
          final response = await httpClient.post(
            Uri.parse('${Urls.aiBaseUrl}/nba-finals'),
            headers: {
              'Content-Type': 'application/json',
              'Connection': 'keep-alive',
            },
            body: jsonEncode({
              'team_names': teamNames,
              'team_values': teamValues,
            }),
          ).timeout(const Duration(seconds: 25));

          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            final aiPredictionsList = data['AI_prediction'] as List<dynamic>? ?? [];

            print('Batch ${i ~/ batchSize + 1} received: ${aiPredictionsList.length} predictions for $platform');

            for (int j = 0; j < teamNames.length && j < aiPredictionsList.length; j++) {
              allPredictions[teamNames[j]] = aiPredictionsList[j].toString();
            }

            // Real-time update after batch 1 (and each subsequent batch) so favorite cards stop shimmering immediately!
            _aiPredictions[platform] = Map.from(allPredictions);
            _updateOddsWithAiPredictions(platform);
            update();
          } else {
            print('Batch ${i ~/ batchSize + 1} failed for $platform: ${response.statusCode}');
          }
        } catch (e) {
          print('Batch ${i ~/ batchSize + 1} error for $platform: $e');
        }

        // Small delay between batches to avoid rate limiting
        if (i + batchSize < sortedOdds.length) {
          await Future.delayed(const Duration(milliseconds: 250));
        }
      }

      if (allPredictions.isNotEmpty) {
        _aiPredictions[platform] = allPredictions;
        _updateOddsWithAiPredictions(platform);
        cacheNbaFinalsOdds();
      } else {
        _setAiLoadingComplete(platform);
      }
    } catch (e) {
      print('Error in fetchAiPredictionsForAllTeams for $platform: $e');
      _setAiLoadingComplete(platform);
    } finally {
      isAiLoading.value = false;
      _pendingAiRequests.remove(cacheKey);
      if (!completer.isCompleted) completer.complete(http.Response('', 200));
      update();
    }
  }

  /// Set AI loading complete for a platform (stops shimmer)
  void _setAiLoadingComplete(String platform) {
    isAiLoading.value = false;

    // Update odds to mark them as not loading
    // IMPORTANT: Don't overwrite existing aiPrediction values
    final odds = _platformOdds[platform] ?? [];
    final updatedOdds = odds.map((odd) {
      return odd.copyWith(
        isLoadingAi: false,
        // Preserve existing aiPrediction if it exists
        aiPrediction: odd.aiPrediction,
      );
    }).toList();
    _platformOdds[platform] = updatedOdds;

    update();
    refresh();
  }

  /// Expose setAiLoadingComplete for details page
  void setAiLoadingComplete(String platform) => _setAiLoadingComplete(platform);

  /// Update odds list with AI predictions
  void _updateOddsWithAiPredictions(String platform) {
    final odds = _platformOdds[platform] ?? [];
    final predictions = _aiPredictions[platform] ?? {};

    final updatedOdds = odds.map((odd) {
      final aiValue = predictions[odd.teamName];
      return odd.copyWith(
        aiPrediction: aiValue,
        isLoadingAi: false,
      );
    }).toList();

    _platformOdds[platform] = updatedOdds;
    print('Updated ${updatedOdds.length} odds with AI predictions for $platform');

    // Notify all listeners
    update();
    refresh();
  }

  /// Expose updateOddsWithAiPredictions for details page
  void updateOddsWithAiPredictions(String platform) => _updateOddsWithAiPredictions(platform);

  /// Fetch all pages for a platform
  Future<void> fetchAllPagesForPlatform(String platform) async {
    String? nextPageUrl = Urls.nbaFinalsOddsUrl(platform);
    bool isFirstPage = true;
    int pageCount = 0;
    final maxPages = 10; // Prevent infinite loop

    while (nextPageUrl != null && pageCount < maxPages) {
      await fetchNbaFinalsOdds(platform, url: nextPageUrl, isLoadMore: !isFirstPage);
      isFirstPage = false;
      nextPageUrl = _nextPageUrls[platform];
      pageCount++;

      // Break if next URL is the same as current (API bug)
      if (nextPageUrl != null && nextPageUrl.contains('page=$pageCount')) {
        // Check if we've seen this URL before
        final previousUrl = Urls.nbaFinalsOddsUrl(platform);
        if (nextPageUrl == previousUrl && pageCount > 1) {
          break;
        }
      }
    }

    print('=== All pages loaded for $platform ($pageCount pages) ===');

    // Re-apply AI predictions to the final odds list if they exist
    if (_aiPredictions.containsKey(platform) && _aiPredictions[platform]!.isNotEmpty) {
      _updateOddsWithAiPredictions(platform);
    }
  }

  /// Fetch NBA Finals odds from API for a specific platform
  Future<void> fetchNbaFinalsOdds(
    String platform, {
    String? url,
    bool isLoadMore = false,
  }) async {
    if (!isLoadMore) {
      isLoading.value = true;
    } else {
      isRefreshing.value = true;
    }

    try {
      print('=== Fetching NBA Finals Odds for $platform ===');
      final fetchUrl = url ?? Urls.nbaFinalsOddsUrl(platform);
      print('URL: $fetchUrl');

      final response = await httpClient.get(Uri.parse(fetchUrl));

      print('Response Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final nbaFinalsResponse = NbaFinalsOddsResponse.fromJson(data);

        print('Total odds: ${nbaFinalsResponse.results.odds.length}');
        print('Next page: ${nbaFinalsResponse.next}');

        final List<NbaFinalsOdd> mappedOdds = nbaFinalsResponse.results.odds.map((odd) {
          final existingAi = _aiPredictions[platform]?[odd.teamName];
          return odd.copyWith(
            aiPrediction: existingAi ?? odd.aiPrediction,
            isLoadingAi: false,
          );
        }).toList();

        if (isLoadMore) {
          final existing = _platformOdds[platform] ?? [];
          _platformOdds[platform] = [...existing, ...mappedOdds];
          print('Stored ${_platformOdds[platform]?.length} odds for $platform (added more)');
        } else {
          _platformOdds[platform] = mappedOdds;
          print('Stored ${_platformOdds[platform]?.length} odds for $platform (initial)');
        }

        _nextPageUrls[platform] = nbaFinalsResponse.next;

        print('Odds loaded successfully for $platform!');

        // Notify UI to rebuild after loading odds
        update();

        // Re-apply existing AI predictions to newly loaded odds
        if (_aiPredictions.containsKey(platform) && _aiPredictions[platform]!.isNotEmpty) {
          _updateOddsWithAiPredictions(platform);
        }
      } else {
        print('Failed to fetch NBA Finals odds for $platform: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching NBA Finals odds for $platform: $e');
    } finally {
      isLoading.value = false;
      isRefreshing.value = false;
    }
  }

  /// Load more odds (pagination)
  Future<void> loadMoreOdds(String platform) async {
    final nextPageUrl = _nextPageUrls[platform];
    if (nextPageUrl != null) {
      await fetchNbaFinalsOdds(platform, url: nextPageUrl, isLoadMore: true);
    }
  }

  /// Refresh odds for a platform
  Future<void> refreshOdds(String platform) async {
    await fetchNbaFinalsOdds(platform);
  }

  /// Format date for display
  String formatPrettyDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr).toLocal();
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return dateStr;
    }
  }

  /// Get background color by platform
  Color getPlatformBgColor(String platform) {
    switch (platform.toLowerCase()) {
      case 'fanduel':
        return const Color(0xFF559CEE);
      case 'draftkings':
        return const Color(0xFF218B28);
      case 'betmgm':
        return const Color(0xFFA79D2C);
      default:
        return const Color(0xFF8D9AB1);
    }
  }

  /// Check if an NBA Finals event is saved
  bool isNbaFinalsEventSaved(String eventId, String platform) {
    switch (platform) {
      case 'FanDuel':
      case 'Fanduel':
      case 'fanduel':
        return _savedFanduelEventIds.contains(eventId);
      case 'DraftKings':
      case 'Draftkings':
      case 'draftkings':
        return _savedDraftkingsEventIds.contains(eventId);
      case 'BetMGM':
      case 'betmgm':
        return _savedBetMgmEventIds.contains(eventId);
      default:
        return false;
    }
  }

  /// Save/Unsave NBA Finals event
  Future<bool> saveNbaFinalsEvent({
    required String eventId,
    required String platform,
  }) async {
    try {
      final url = '${Urls.baseUrl}/api/trade/saved-event/';
      print('=== Save NBA Finals Event API ===');
      print('URL: $url');

      // Get token from SharedPreferencesHelper
      final token = await SharedPreferencesHelper.getAccessToken();
      print('Token: ${token?.substring(0, 20)}...');

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'event_id': eventId,
          'market_place': 'NBA Finals',
        }),
      );

      print('Request Body: {event_id: $eventId, market_place: NBA Finals}');
      print('Response Status: ${response.statusCode}');
      print('Response Body: ${response.body}');
      print('=====================');

      if (response.statusCode == 200 || response.statusCode == 201) {
        print('NBA Finals event saved successfully!');
        // Toggle local state
        switch (platform) {
          case 'FanDuel':
          case 'Fanduel':
          case 'fanduel':
            if (_savedFanduelEventIds.contains(eventId)) {
              _savedFanduelEventIds.remove(eventId);
            } else {
              _savedFanduelEventIds.add(eventId);
            }
            break;
          case 'DraftKings':
          case 'Draftkings':
          case 'draftkings':
            if (_savedDraftkingsEventIds.contains(eventId)) {
              _savedDraftkingsEventIds.remove(eventId);
            } else {
              _savedDraftkingsEventIds.add(eventId);
            }
            break;
          case 'BetMGM':
          case 'betmgm':
            if (_savedBetMgmEventIds.contains(eventId)) {
              _savedBetMgmEventIds.remove(eventId);
            } else {
              _savedBetMgmEventIds.add(eventId);
            }
            break;
        }
        update();
        return true;
      } else {
        print('Failed to save NBA Finals event: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('Save NBA Finals event error: $e');
      return false;
    }
  }

  // ================= NBA FINALS ODDS CACHING (24 HOURS) =================

  /// Load cached NBA Finals odds and AI predictions (stale-while-revalidate)
  Future<bool> loadCachedNbaFinalsOdds() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Restore AI predictions first
      final cachedAi = prefs.getString(_nbaFinalsAiCacheKey);
      if (cachedAi != null) {
        try {
          final Map<String, dynamic> decodedAi = jsonDecode(cachedAi);
          decodedAi.forEach((platform, map) {
            if (map is Map) {
              _aiPredictions[platform] = map.map((k, v) => MapEntry(k.toString(), v.toString()));
            }
          });
          print('Restored AI predictions from cache for ${_aiPredictions.keys.toList()}');
        } catch (e) {
          print('Error restoring cached AI predictions: $e');
        }
      }

      // 2. Restore odds
      final cachedData = prefs.getString(_nbaFinalsCacheKey);
      if (cachedData == null) return false;

      final List decoded = jsonDecode(cachedData);

      // Restore odds from cache
      if (decoded.isNotEmpty) {
        for (var item in decoded) {
          if (item is Map<String, dynamic>) {
            final platform = item['platform'] as String?;
            final oddsData = item['odds'] as List<dynamic>?;

            if (platform == null || oddsData == null) continue;

            final oddsList = oddsData
                .map((o) => NbaFinalsOdd.fromJson(o as Map<String, dynamic>))
                .toList();

            if (oddsList.isNotEmpty) {
              _aiPredictions.putIfAbsent(platform, () => {});
              // Also recover AI prediction from individual odds if any
              for (var odd in oddsList) {
                if (odd.aiPrediction != null && odd.aiPrediction!.isNotEmpty) {
                  _aiPredictions[platform]![odd.teamName] = odd.aiPrediction!;
                }
              }

              // Re-attach AI predictions to odds
              _platformOdds[platform] = oddsList.map((odd) {
                final ai = odd.aiPrediction ?? _aiPredictions[platform]?[odd.teamName];
                return odd.copyWith(
                  aiPrediction: ai,
                  isLoadingAi: false,
                );
              }).toList();

              print('Loaded ${oddsList.length} cached NBA Finals odds for $platform (AI predictions: ${_aiPredictions[platform]?.length ?? 0})');
            }
          }
        }

        if (_platformOdds.isNotEmpty) {
          update();

          // Check if cache timestamp is still fresh
          final cachedTimestampStr = prefs.getString(_nbaFinalsCacheTimestampKey);
          if (cachedTimestampStr != null) {
            final timestamp = DateTime.parse(cachedTimestampStr);
            final isFresh = DateTime.now().difference(timestamp) < _nbaFinalsCacheDuration;
            return isFresh;
          }
          return true;
        }
      }

      return false;
    } catch (e) {
      print('Error loading cached NBA Finals odds: $e');
      return false;
    }
  }

  /// Cache NBA Finals odds & AI predictions to local storage
  Future<void> cacheNbaFinalsOdds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<Map<String, dynamic>> dataToCache = [];

      // Cache odds for each platform
      for (var entry in _platformOdds.entries) {
        final platform = entry.key;
        final odds = entry.value;

        dataToCache.add({
          'platform': platform,
          'odds': odds.map((odd) => odd.toJson()).toList(),
        });
      }

      if (dataToCache.isNotEmpty) {
        await prefs.setString(_nbaFinalsCacheKey, jsonEncode(dataToCache));
        await prefs.setString(
          _nbaFinalsCacheTimestampKey,
          DateTime.now().toIso8601String(),
        );
      }

      // Also cache AI predictions map explicitly
      if (_aiPredictions.isNotEmpty) {
        await prefs.setString(_nbaFinalsAiCacheKey, jsonEncode(_aiPredictions));
      }

      print('Cached NBA Finals odds & AI predictions for ${_platformOdds.length} platforms');
    } catch (e) {
      print('Error caching NBA Finals odds: $e');
    }
  }

  /// Fetch NBA Finals odds with caching (stale-while-revalidate)
  Future<void> fetchNbaFinalsOddsWithCache() async {
    // Try to load cached data first so UI renders immediately
    final isFreshCache = await loadCachedNbaFinalsOdds();

    if (isFreshCache && _aiPredictions.isNotEmpty) {
      print('NBA Finals: Loaded fresh cache with AI predictions, checking for background update');
      _fetchNbaFinalsOddsInBackground();
    } else {
      print('NBA Finals: Cache missing or needs refresh, fetching fresh data and AI in background');
      _fetchNbaFinalsOddsInBackground();
    }
  }

  /// Fetch fresh NBA Finals odds and AI predictions in background
  Future<void> _fetchNbaFinalsOddsInBackground() async {
    try {
      print('=== Fetching NBA Finals Odds in Background ===');

      // 1. Fetch all pages for each platform so we have all 30 teams and true favorites
      await Future.wait([
        fetchAllPagesForPlatform('FanDuel'),
        fetchAllPagesForPlatform('DraftKings'),
        fetchAllPagesForPlatform('BetMGM'),
      ]);

      // Cache odds immediately
      await cacheNbaFinalsOdds();

      // 2. Fetch AI predictions for all platforms (favorites first in batch 1!)
      await Future.wait([
        fetchAiPredictionsForAllTeams('FanDuel'),
        fetchAiPredictionsForAllTeams('DraftKings'),
        fetchAiPredictionsForAllTeams('BetMGM'),
      ]);

      // Cache odds with complete AI predictions
      await cacheNbaFinalsOdds();
    } catch (e) {
      print('Error fetching NBA Finals odds in background: $e');
    }
  }

  @override
  void onInit() {
    super.onInit();
    // Make this controller permanent to prevent disposal
    Get.config(enableLog: false);
    // Load cached NBA Finals odds first, then fetch fresh data in background
    fetchNbaFinalsOddsWithCache();
  }

  @override
  void onClose() {
    httpClient.close();
    // Don't dispose - keep controller persistent
    // This prevents data loss when navigating between screens
    super.onClose();
  }
}
