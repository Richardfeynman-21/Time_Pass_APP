/// Typed route path constants and path builders for Trashly.
abstract final class AppRoutes {
  static const String signIn = '/sign-in';
  static const String onboardingIdentity = '/onboarding/identity';
  static const String feed = '/feed';
  static const String feedSearch = '/feed/search';
  static const String createPost = '/create-post';
  static const String threadDetail = '/thread/:id';
  static String threadDetailPath(String id) => '/thread/$id';
  static const String confessions = '/confessions';
  static const String confessionNew = '/confessions/new';
  static const String confessionGuesses = '/confessions/:id/guesses';
  static String confessionGuessesPath(String id, {bool reply = false}) =>
      reply ? '/confessions/$id/guesses?reply=1' : '/confessions/$id/guesses';
  static const String campus = '/campus';
  static const String campusEventDetail = '/campus/events/:id';
  static String campusEventDetailPath(String id) => '/campus/events/$id';
  static const String campusOpportunityDetail = '/campus/opportunities/:id';
  static String campusOpportunityDetailPath(String id) =>
      '/campus/opportunities/$id';
  static const String campusMap = '/campus/map';
  static String campusMapPath({String? venueId, String? eventTitle}) {
    final params = <String, String>{
      if (venueId != null && venueId.trim().isNotEmpty)
        'venueId': venueId.trim(),
      if (eventTitle != null && eventTitle.trim().isNotEmpty)
        'eventTitle': eventTitle.trim(),
    };
    if (params.isEmpty) return campusMap;
    return Uri(path: campusMap, queryParameters: params).toString();
  }
  static const String connect = '/connect';
  static const String connectRequests = '/connect/requests';
  static const String messages = '/messages';
  static const String chatReveal = '/chat/:id/reveal';
  static String chatRevealPath(String id) => '/chat/$id/reveal';
  static const String profile = '/profile';
  static const String profileChangeDeck = '/profile/change-deck';
  static const String profileAccount = '/profile/account';
  static const String profilePrivacy = '/profile/privacy';
  static const String profileAbout = '/profile/about';
  static const String profileHelp = '/profile/help';
  static const String profileActivity = '/profile/activity';
  static String profileActivityPath({String filter = 'all'}) =>
      '/profile/activity?filter=$filter';
}
