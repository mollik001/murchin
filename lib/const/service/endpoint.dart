class Urls {

  static const String baseUrl = 'https://api.pickfair.ai';

  // AI Sportsbook API base URL
  static const String aiBaseUrl = 'https://ai.pickfair.ai/api/v1/sportbook';

  // AI Sportsbook API endpoint
  static const String aiSportsbookGameLinesUrl = 'https://ai.pickfair.ai/api/v1/sportbook/game-lines';

  // MLB AI Game Lines endpoint
  static const String mlbAiGameLinesUrl = 'https://ai.pickfair.ai/api/v1/mlb/game-lines';

  // NFL AI Base URL and Game Lines endpoint
  static const String nflAiBaseUrl = 'https://ai.pickfair.ai/api/v1/nfl';
  static const String nflAiGameLinesUrl = 'https://ai.pickfair.ai/api/v1/nfl/game-lines';

  // Kalshi API endpoint
  static const String kalshiEventListUrl = 'https://api.pickfair.ai/api/trade/kalshi-event-list/';

  // Sportsbook API endpoint
  static const String sportsbookModelUrl = 'https://api.pickfair.ai/api/trade/sportsbook-models/';

  // MLB Sportsbook API endpoint
  static const String mlbSportsbookModelUrl = 'https://api.pickfair.ai/api/trade/mlb-sportsbook-models-lists/';

  // NFL Sportsbook API endpoint
  static const String nflSportsbookModelUrl = 'https://api.pickfair.ai/api/trade/nfl-sportsbook-models-lists/';

  // Sportsbook Search API endpoint
  static const String sportsbookSearchUrl = 'https://api.pickfair.ai/api/trade/sportsbook-event-search/';

  // NBA Finals Championship Odds API endpoint
  static String nbaFinalsOddsUrl(String platform) =>
      'https://api.pickfair.ai/api/trade/nba-final-championship-odds/?bookmark=$platform';

  // Title Search API endpoint with query, category, and subcategory
  static String titleSearchUrl({
    String? query,
    String? category,
    String? subcategory,
  }) {
    final queryParams = <String, String>{};

    if (query != null && query.trim().isNotEmpty) {
      queryParams['query'] = query.trim();
    }
    if (category != null && category.trim().isNotEmpty) {
      queryParams['category'] = category.trim();
    }
    if (subcategory != null && subcategory.trim().isNotEmpty) {
      queryParams['subcategory'] = subcategory.trim();
    }

    final uri = Uri.parse('$baseUrl/api/trade/title-search/').replace(
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );
    return uri.toString();
  }
}