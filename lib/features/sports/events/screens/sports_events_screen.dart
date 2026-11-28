import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:murcin/const/theme/app_color.dart';
import 'package:murcin/const/theme/app_theme.dart';
import 'package:murcin/const/widgets/custom_appbar.dart';
import 'package:murcin/features/sports/controllers/nba_finals_odds_controller.dart';
import 'package:murcin/features/sports/events/screens/nba_finals_details_screen.dart';
import 'package:murcin/features/sports/home/controllers/sports_home_controller.dart';
import 'package:murcin/features/sports/home/model/sportsbook_model.dart';
import 'package:murcin/features/sports/home/widgets/draftkings_card.dart';
import 'package:murcin/features/sports/home/widgets/fanduel_card.dart';
import 'package:murcin/features/sports/home/widgets/sports_card_details_screen.dart';
import 'package:murcin/features/sports/home/widgets/sports_comparison_tab.dart';

class SportsEventsScreen extends StatefulWidget {
  const SportsEventsScreen({super.key});

  @override
  State<SportsEventsScreen> createState() => _SportsEventsScreenState();
}

class _SportsEventsScreenState extends State<SportsEventsScreen> {
  final SportsEventsController controller = Get.put(SportsEventsController());
  late final SportsHomeController sportsController;
  late final NbaFinalsOddsController nbaFinalsController;
  final ScrollController _scrollController = ScrollController();
  bool _hasShownEndSnackbar = false;

  @override
  void initState() {
    super.initState();
    // Get or create controllers
    if (Get.isRegistered<SportsHomeController>()) {
      sportsController = Get.find<SportsHomeController>();
    } else {
      sportsController = Get.put(SportsHomeController());
    }

    if (Get.isRegistered<NbaFinalsOddsController>()) {
      nbaFinalsController = Get.find<NbaFinalsOddsController>();
    } else {
      nbaFinalsController = Get.put(NbaFinalsOddsController(), permanent: true);
    }

    // Fetch data if not already loaded
    if (sportsController.nflEvents.isEmpty && !sportsController.isLoading.value) {
      sportsController.fetchNflEvents();
    }

    if (sportsController.sportsbookEvents.isEmpty && !sportsController.isLoading.value) {
      sportsController.fetchSportsbookEvents();
    }
    
    // if (sportsController.mlbEvents.isEmpty && !sportsController.isLoading.value) {
    //   sportsController.fetchMlbEvents();
    // }

    final hasFanDuelOdds = nbaFinalsController.getOddsForPlatform('FanDuel').isNotEmpty;
    if (!hasFanDuelOdds && !nbaFinalsController.isLoading.value) {
      nbaFinalsController.fetchNbaFinalsOddsWithCache();
    }

    // Add scroll listener for pagination
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    // Load more events when scrolling near bottom
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200 &&
        !sportsController.isRefreshing.value) { 
      
       final currentCategory = categoryTabs[selectedCategoryIndex];
       if (currentCategory == 'NFL') {
         if (sportsController.nflNextPageUrl != null) {
           sportsController.loadMoreNflEvents();
           _hasShownEndSnackbar = false;
         } else if (!_hasShownEndSnackbar && mounted) {
           _hasShownEndSnackbar = true;
           Get.snackbar(
             'End of list',
             'You have reached the end',
             snackPosition: SnackPosition.BOTTOM,
             duration: const Duration(seconds: 2),
             margin: const EdgeInsets.all(16),
             borderRadius: 8,
           );
         }
       } else if (currentCategory == 'NBA Odds' || currentCategory == 'NBA') {
         if (sportsController.nextPageUrl != null) {
           sportsController.loadMoreSportsbookEvents();
           _hasShownEndSnackbar = false;
         } else if (!_hasShownEndSnackbar && mounted) {
           _hasShownEndSnackbar = true;
           Get.snackbar(
             'End of list',
             'You have reached the end',
             snackPosition: SnackPosition.BOTTOM,
             duration: const Duration(seconds: 2),
             margin: const EdgeInsets.all(16),
             borderRadius: 8,
           );
         }
       } else if (currentCategory == 'MLB') {
         if (sportsController.mlbNextPageUrl != null) {
           sportsController.loadMoreMlbEvents();
           _hasShownEndSnackbar = false;
         } else if (!_hasShownEndSnackbar && mounted) {
           _hasShownEndSnackbar = true;
           Get.snackbar(
             'End of list',
             'You have reached the end',
             snackPosition: SnackPosition.BOTTOM,
             duration: const Duration(seconds: 2),
             margin: const EdgeInsets.all(16),
             borderRadius: 8,
           );
         }
       }
    }
  }

  final Color unselectedBgColor = const Color(0xFF8D9AB1);
  final Color fanduelBgColor = const Color(0xFF559CEE);
  final Color draftkingsBgColor = const Color(0xFF218B28);
  final Color betmgmBgColor = const Color(0xFFA79D2C);

  final List<String> platformTabs = ['All Platforms', 'DraftKings', 'FanDuel', 'BetMGM'];
  // Active sports categories
  final List<String> categoryTabs = [
    'NFL',
    'NBA Odds',
    'NBA Finals',
    // 'MLB', // Hidden from sportsbook section
  ];
  int selectedCategoryIndex = 0;

  Widget _buildSearchBar() {
    return Obx(() {
      final currentCategory = categoryTabs[selectedCategoryIndex];
      // Hide search bar for NBA Finals category
      if (currentCategory == 'NBA Finals') {
        return const SizedBox.shrink();
      }
      
      final hasText = sportsController.searchController.text.isNotEmpty;
      final isSearching = sportsController.isSearching.value;
      return Container(
        height: 42.h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(25.r),
          border: Border.all(color: const Color(0xffE6E6E6)),
        ),
        child: Row(
          children: [
            Padding(
              padding: EdgeInsets.only(left: 16.w, right: 12.w),
              child: Image.asset('assets/icons/search.png', width: 20.w),
            ),
            Expanded(
              child: TextField(
                controller: sportsController.searchController,
                decoration: InputDecoration(
                  hintText: isSearching ? 'Searching...' : 'Search',
                  border: InputBorder.none,
                ),
                onChanged: sportsController.onSearchQueryChanged,
              ),
            ),
            if (hasText)
              GestureDetector(
                onTap: sportsController.clearSearch,
                child: Padding(
                  padding: EdgeInsets.only(right: 12.w),
                  child: Icon(
                    Icons.clear,
                    size: 18.sp,
                    color: Colors.grey,
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: CustomAppBar(imageAsset: 'assets/images/name_2.png'),
      body: Column(
        children: [
          SizedBox(height: 20.h),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w),
            child: _buildSearchBar(),
          ),
          SizedBox(height: 20.h),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w),
            child: _buildPlatformTabs(),
          ),
          SizedBox(height: 10.h),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w),
            child: _buildCategoryTabs(),
          ),
          SizedBox(height: 16.h),
          Expanded(
            child: GetBuilder<SportsEventsController>(
              builder: (sportsEventsCtrl) {
                return GetBuilder<SportsHomeController>(
                  builder: (sportsHomeController) {
                    return Obx(() {
                      // Check if there's an active search (must have text AND active search flag)
                      final hasSearchText = sportsController.searchController.text.isNotEmpty;
                      final hasActiveSearch = sportsController.hasActiveSearch.value;
                      final hasSearchResults = sportsController.searchResults.isNotEmpty;

                      if (hasSearchText && (hasActiveSearch || hasSearchResults)) {
                        // Show search results
                        if (sportsController.isSearching.value) {
                          return _buildLoadingState();
                        }

                        // Filter search results by date: only include current or upcoming events
                        final filteredSearchResults = sportsController.searchResults
                            .where((event) => _isCurrentOrUpcomingDate(event.date))
                            .toList();

                        if (filteredSearchResults.isEmpty) {
                          return _buildEmptyState(
                            message: 'No search results found',
                            subtitle: 'Try a different search term',
                            actionLabel: 'Clear Search',
                            onAction: sportsController.clearSearch,
                          );
                        }

                        return ListView.builder(
                          controller: _scrollController,
                          padding: EdgeInsets.only(
                              left: 20.w, right: 20.w, top: 8.h),
                          itemCount: filteredSearchResults.length,
                          itemBuilder: (context, index) {
                            final event = filteredSearchResults[index];
                            return Padding(
                              padding: EdgeInsets.only(bottom: 16.h),
                              child: _buildSearchResultCard(event),
                            );
                          },
                        );
                      }

                      // Watch sportsController's selectedPlatform for NBA Odds category
                      final _ = sportsController.selectedPlatform.value;

return GetBuilder<NbaFinalsOddsController>(
                        builder: (nbaController) {
                          final currentCategory = categoryTabs[selectedCategoryIndex];
                          final isNbaFinalsCategory = currentCategory == 'NBA Finals';

                          // NBA Finals category handling
                          if (isNbaFinalsCategory) {
                            final hasFanDuelOdds = (nbaFinalsController.getOddsForPlatform('FanDuel').isNotEmpty);
                            final hasDraftKingsOdds = (nbaFinalsController.getOddsForPlatform('DraftKings').isNotEmpty);
                            final hasBetMgmOdds = (nbaFinalsController.getOddsForPlatform('BetMGM').isNotEmpty);

                            if (nbaFinalsController.isLoading.value &&
                                !hasFanDuelOdds &&
                                !hasDraftKingsOdds &&
                                !hasBetMgmOdds) {
                              return _buildLoadingState();
                            }

                            final cards = _buildNbaFinalsCards();

                            if (cards.isEmpty) {
                              if (!hasFanDuelOdds && !hasDraftKingsOdds && !hasBetMgmOdds && !nbaFinalsController.isLoading.value) {
                                return _buildEmptyState(
                                  message: 'No data available',
                                  subtitle: 'Please check back later',
                                  actionLabel: 'Retry',
                                  onAction: () {
                                    nbaFinalsController.fetchNbaFinalsOdds('FanDuel');
                                    nbaFinalsController.fetchNbaFinalsOdds('DraftKings');
                                    nbaFinalsController.fetchNbaFinalsOdds('BetMGM');
                                  },
                                );
                              }
                              return _buildEmptyState(
                                message: 'No upcoming events',
                                subtitle: 'Check back later for new events',
                              );
                            }

                            return ListView.builder(
                              controller: _scrollController,
                              padding: EdgeInsets.only(left: 20.w, right: 20.w, top: 8.h),
                              itemCount: cards.length,
                              itemBuilder: (context, index) {
                                if (index < cards.length) {
                                  return cards[index];
                                } else {
                                  if (nbaFinalsController.isRefreshing.value) {
                                    return Padding(
                                      padding: EdgeInsets.all(16.h),
                                      child: Center(child: CircularProgressIndicator()),
                                    );
                                  }
                                  return SizedBox.shrink();
                                }
                              },
                            );
                          }

                          // For Game Lines categories (NFL, NBA Odds, MLB)
                          final isNfl = currentCategory == 'NFL';
                          final isMlb = currentCategory == 'MLB';

                          final events = isNfl 
                              ? sportsController.nflEvents 
                              : (isMlb ? sportsController.mlbEvents : sportsController.sportsbookEvents);
                          final tabTitle = isNfl 
                              ? 'NFL Odds 2026' 
                              : (isMlb ? 'MLB Odds 2026' : 'NBA Championship Odds 2026');

                          // Build cards once and reuse
                          final cards = _buildSportsbookCards(
                            events: events,
                            title: tabTitle,
                          );

                          // Show loading indicator while events are loading
                          if (sportsController.isLoading.value && events.isEmpty) {
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 60.w,
                                    height: 60.h,
                                    child: CircularProgressIndicator(
                                      color: AppColors.primary,
                                      strokeWidth: 3.w,
                                    ),
                                  ),
                                  SizedBox(height: 24.h),
                                  Text(
                                    'Loading events...',
                                    style: AppTextStyles.bodyLarge.copyWith(
                                      color: AppColors.gray600,
                                      fontSize: 16.sp,
                                    ),
                                  ),
                                  SizedBox(height: 8.h),
                                  Text(
                                    'Please wait',
                                    style: AppTextStyles.bodyMedium.copyWith(
                                      color: AppColors.gray500,
                                      fontSize: 14.sp,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }

                          // Check if there are no events to display
                          if (cards.isEmpty) {
                            return _buildEmptyState(
                              message: 'No upcoming events',
                              subtitle: 'Check back later for new events',
                            );
                          }

                          return ListView.builder(
                            controller: _scrollController,
                            padding: EdgeInsets.only(left: 20.w, right: 20.w, top: 8.h),
                            itemCount: cards.length + 1, // +1 for featured card
                            itemBuilder: (context, index) {
                             // Featured card always at index 0
                             if (index == 0) {
                               return Padding(
                                 padding: EdgeInsets.only(bottom: 16.h),
                                 child: _buildFeaturedCard(),
                               );
                             }

                             // Adjust index for cards (skip featured card)
                             final cardIndex = index - 1;

                             if (cardIndex < cards.length) {
                               return cards[cardIndex];
                             } else {
                               // Loading indicator for pagination
                               if (sportsController.isRefreshing.value) {
                                 return Padding(
                                   padding: EdgeInsets.all(16.h),
                                   child: Center(child: CircularProgressIndicator()),
                                 );
                               }
                               return SizedBox.shrink();
                             }
                           },
                         );
                        },
                      );
                    });
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlatformTabs() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(platformTabs.length, (index) {
        return Obx(() {
          final isSelected = controller.selectedPlatform.value == index;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                controller.selectPlatform(index);
                sportsController.selectPlatform(index);
              },
              child: Container(
                height: 29.h,
                margin: EdgeInsets.only(right: index < platformTabs.length - 1 ? 8.w : 0),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : unselectedBgColor,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Center(
                  child: Text(
                    platformTabs[index],
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.sp,
                    ),
                  ),
                ),
              ),
            ),
          );
        });
      }),
    );
  }

  Widget _buildCategoryTabs() {
    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        height: 40.h,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: List.generate(categoryTabs.length, (index) {
              final isSelected = selectedCategoryIndex == index;
              return Padding(
                padding: EdgeInsets.only(right: 16.w),
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      selectedCategoryIndex = index;
                      controller.selectCategory(categoryTabs[index]);
                    });
                    final cat = categoryTabs[index];
                    if (cat == 'NBA Finals') {
                      final hasOdds = nbaFinalsController.getOddsForPlatform('FanDuel').isNotEmpty;
                      if (!hasOdds && !nbaFinalsController.isLoading.value) {
                        nbaFinalsController.fetchNbaFinalsOddsWithCache();
                      } else {
                        // Check if AI predictions are missing for any platform
                        for (final p in ['FanDuel', 'DraftKings', 'BetMGM']) {
                          if (!nbaFinalsController.hasAiPredictions(p) && !nbaFinalsController.isAiLoading.value) {
                            nbaFinalsController.fetchAiPredictionsForAllTeams(p);
                          }
                        }
                      }
                    } else if (cat == 'NBA Odds' || cat == 'NBA') {
                      if (sportsController.sportsbookEvents.isEmpty && !sportsController.isLoading.value) {
                        sportsController.fetchSportsbookEvents();
                      }
                    } else if (cat == 'NFL') {
                      if (sportsController.nflEvents.isEmpty && !sportsController.isLoading.value) {
                        sportsController.fetchNflEvents();
                      }
                    } else if (cat == 'MLB') {
                      if (sportsController.mlbEvents.isEmpty && !sportsController.isLoading.value) {
                        sportsController.fetchMlbEvents();
                      }
                    }
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 4.w),
                        child: Text(
                          categoryTabs[index],
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: isSelected ? Colors.black : AppColors.gray600,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                      if (isSelected)
                        Container(
                          width: 30.w,
                          height: 2.h,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(1.r),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedCard() {
    return Obx(() {
      final events = _getCurrentEvents();
      if (events.isEmpty) {
        return const SizedBox.shrink();
      }

      final featuredEvent = events.first;
      final isFanduel = featuredEvent['marketPlace'] == 'FanDuel';

      return Container(
        width: double.infinity,
        height: 123.h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12.r),
          image: const DecorationImage(
            image: AssetImage('assets/images/gradient_bg2.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    featuredEvent['title'] ?? 'Featured Event',
                    style: AppTextStyles.bodyLarge.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.sp,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    featuredEvent['subtitle'] ?? '',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: Colors.white.withAlpha(200),
                      fontWeight: FontWeight.w400,
                      fontSize: 12.sp,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Text(
                    formatPrettyDate(featuredEvent['endDate'] ?? ''),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: Colors.white.withAlpha(200),
                      fontWeight: FontWeight.w500,
                      fontSize: 12.sp,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(50),
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                    child: Text(
                      isFanduel ? 'FanDuel' : 'DraftKings',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 10.sp,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }

  /// Build search result card
  Widget _buildSearchResultCard(SportsbookEvent event) {
    // Get first bookmark for display
    final bookmark = event.bookmark.first;
    final marketPlace = bookmark.marketTitle;

    // Determine sport type for title and icon
    final isNfl = sportsController.nflEvents.any((e) => e.eventId == event.eventId);
    final isMlb = sportsController.mlbEvents.any((e) => e.eventId == event.eventId);
    final eventSportTitle = isNfl
        ? 'NFL Odds 2026'
        : (isMlb ? 'MLB Odds 2026' : 'NBA Championship Odds 2026');
    final iconAsset = isNfl
        ? 'assets/images/nfl.png'
        : (isMlb ? 'assets/images/mlb.png' : 'assets/images/NBA.png');

    // Get moneyline and favorite team using robust helpers
    final favoriteTeam = _getFavoriteTeamForBookmark(event, bookmark);
    final moneylineOdds = _getMoneylineForBookmark(bookmark);

    final isFanduel = marketPlace.toLowerCase() == 'fanduel';
    final isBetMgm = marketPlace.toLowerCase() == 'betmgm';

    Color bgColor;
    Color borderColor;

    if (isFanduel) {
      bgColor = fanduelBgColor;
      borderColor = fanduelBgColor;
    } else if (isBetMgm) {
      bgColor = betmgmBgColor;
      borderColor = betmgmBgColor;
    } else {
      bgColor = draftkingsBgColor;
      borderColor = draftkingsBgColor;
    }

    final isSaved = sportsController.isEventSaved(event.eventId, marketPlace);

    return GestureDetector(
      onTap: () {
        // Find h2h, spreads, and totals markets
        final h2hMarket = bookmark.market.firstWhere((m) => m.key == 'h2h', orElse: () => bookmark.market.first);
        final spreadsMarket = bookmark.market.firstWhere((m) => m.key == 'spreads', orElse: () => bookmark.market.first);
        final totalsMarket = bookmark.market.firstWhere((m) => m.key == 'totals', orElse: () => bookmark.market.first);

        // Get moneyline odds
        final awayMoneyline = h2hMarket.outcome.awayTeam?.american ?? '-';
        final homeMoneyline = h2hMarket.outcome.homeTeam?.american ?? '-';

        final awaySpread = spreadsMarket.outcome.awayTeam?.american ?? '-';
        final homeSpread = spreadsMarket.outcome.homeTeam?.american ?? '-';
        final overTotal = totalsMarket.outcome.over?.american ?? '-';
        final underTotal = totalsMarket.outcome.under?.american ?? '-';

        Get.to(() => SportsCardDetailsScreen(
          title: eventSportTitle,
          subtitle: '${event.awayTeam} vs ${event.homeTeam}',
          date: formatPrettyDate(event.date),
          marketPercentage: _formatMoneyline(moneylineOdds),
          aiPercentage: 'N/A',
          team: favoriteTeam,
          isFanduel: isFanduel,
          bgColor: bgColor,
          eventId: event.eventId,
          platform: marketPlace,
          awayTeam: event.awayTeam,
          homeTeam: event.homeTeam,
          spreadAway: awaySpread,
          spreadHome: homeSpread,
          moneylineAway: awayMoneyline,
          moneylineHome: homeMoneyline,
          totalOver: overTotal,
          totalUnder: underTotal,
        ));
      },
      child: _buildSportsbookOnlyCard(
        title: eventSportTitle,
        subtitle: '${event.awayTeam} vs ${event.homeTeam}',
        date: formatPrettyDate(event.date),
        marketPercentage: _formatMoneyline(moneylineOdds),
        team: favoriteTeam,
        bgColor: bgColor,
        borderColor: borderColor,
        platformTagBgColor: isFanduel
            ? AppColors.fanduelColor
            : (isBetMgm ? AppColors.betmgmColor : AppColors.draftkingsColor),
        platformTagBorderColor: Colors.black,
        platform: marketPlace,
        iconAsset: iconAsset,
        isSaved: isSaved,
        eventId: event.eventId,
        bookmark: null,
      ),
    );
  }

  /// Build loading state widget
  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 48.w,
            height: 48.h,
            child: CircularProgressIndicator(
              color: AppColors.primary,
              strokeWidth: 3.w,
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            'Loading events...',
            style: AppTextStyles.bodyLarge.copyWith(
              color: AppColors.gray600,
              fontSize: 16.sp,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            'Please wait',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.gray500,
              fontSize: 14.sp,
            ),
          ),
        ],
      ),
    );
  }

  /// Build empty state widget
  Widget _buildEmptyState({
    required String message,
    String? subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 40.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'No Events Found',
              style: AppTextStyles.bodyLarge.copyWith(
                color: AppColors.gray400,
                fontWeight: FontWeight.w700,
                fontSize: 20.sp,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 32.h),
            Text(
              message,
              style: AppTextStyles.bodyLarge.copyWith(
                color: Colors.black,
                fontWeight: FontWeight.w600,
                fontSize: 18.sp,
              ),
              textAlign: TextAlign.center,
            ),
            if (subtitle != null) ...[
              SizedBox(height: 8.h),
              Text(
                subtitle,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.gray600,
                  fontSize: 14.sp,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: 24.h),
              GestureDetector(
                onTap: onAction,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 12.h),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(24.r),
                  ),
                  child: Text(
                    actionLabel,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14.sp,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Get events based on platform and category selection
  List<Map<String, dynamic>> _getCurrentEvents() {
    final platform = controller.selectedPlatform.value;
    print('=== _getCurrentEvents: platform=$platform, category=$selectedCategoryIndex ===');

    final currentCategory = categoryTabs[selectedCategoryIndex];
    if (currentCategory == 'NBA Finals') {
      return _getCurrentNbaFinalsEvents();
    }

    final isNfl = currentCategory == 'NFL';
    final isMlb = currentCategory == 'MLB';

    final sportsbookEvents = isNfl
        ? sportsController.nflEvents
        : (isMlb ? sportsController.mlbEvents : sportsController.sportsbookEvents);
    final defaultTitle = isNfl
        ? 'NFL Odds 2026'
        : (isMlb ? 'MLB Odds 2026' : 'NBA Championship Odds 2026');

    if (platform == 1) {
      // Index 1 = DraftKings
      final events = sportsbookEvents.where((e) => 
        e.bookmark.any((b) => b.marketTitle.toLowerCase() == 'draftkings')
      ).toList();
      print('Returning ${events.length} DraftKings sportsbook events');
      return events.map((e) => {
        'event_id': e.eventId,
        'title': defaultTitle,
        'subtitle': '${e.awayTeam} vs ${e.homeTeam}',
        'endDate': e.date,
        'marketPercentage': _getMoneylineForEvent(e, 'DraftKings'),
        'team': _getFavoriteTeam(e, 'DraftKings'),
        'marketPlace': 'DraftKings',
      }).toList();
    } else if (platform == 2) {
      // Index 2 = FanDuel
      final events = sportsbookEvents.where((e) => 
        e.bookmark.any((b) => b.marketTitle.toLowerCase() == 'fanduel')
      ).toList();
      print('Returning ${events.length} FanDuel sportsbook events');
      return events.map((e) => {
        'event_id': e.eventId,
        'title': defaultTitle,
        'subtitle': '${e.awayTeam} vs ${e.homeTeam}',
        'endDate': e.date,
        'marketPercentage': _getMoneylineForEvent(e, 'FanDuel'),
        'team': _getFavoriteTeam(e, 'FanDuel'),
        'marketPlace': 'FanDuel',
      }).toList();
    } else if (platform == 3) {
      // Index 3 = BetMGM
      final events = sportsbookEvents.where((e) => 
        e.bookmark.any((b) => b.marketTitle.toLowerCase() == 'betmgm')
      ).toList();
      print('Returning ${events.length} BetMGM sportsbook events');
      return events.map((e) => {
        'event_id': e.eventId,
        'title': defaultTitle,
        'subtitle': '${e.awayTeam} vs ${e.homeTeam}',
        'endDate': e.date,
        'marketPercentage': _getMoneylineForEvent(e, 'BetMGM'),
        'team': _getFavoriteTeam(e, 'BetMGM'),
        'marketPlace': 'BetMGM',
      }).toList();
    } else {
      // Index 0 = All Platform
      final all = sportsbookEvents;
      print('Returning ${all.length} All Platform sportsbook events');
      return all.map((e) {
        final firstBookmark = e.bookmark.first;
        return {
          'event_id': e.eventId,
          'title': defaultTitle,
          'subtitle': '${e.awayTeam} vs ${e.homeTeam}',
          'endDate': e.date,
          'marketPercentage': _getMoneylineForEvent(e, firstBookmark.marketTitle),
          'team': _getFavoriteTeam(e, firstBookmark.marketTitle),
          'marketPlace': firstBookmark.marketTitle,
        };
      }).toList();
    }
  }

  /// Helper method to get moneyline for event
  String _getMoneylineForEvent(SportsbookEvent event, String platform) {
    try {
      final bookmark = event.bookmark.firstWhere(
        (b) => b.marketTitle.toLowerCase() == platform.toLowerCase(),
        orElse: () => event.bookmark.first,
      );
      final h2hMarket = bookmark.market.firstWhere(
        (m) => m.key == 'h2h',
        orElse: () => bookmark.market.first,
      );
      final awayMoneyline = h2hMarket.outcome.awayTeam?.american;
      final homeMoneyline = h2hMarket.outcome.homeTeam?.american;
      
      // Return the favorite (algebraically lower value)
      if (awayMoneyline != null && homeMoneyline != null) {
        final awayValue = int.tryParse(awayMoneyline) ?? 0;
        final homeValue = int.tryParse(homeMoneyline) ?? 0;
        return (awayValue < homeValue ? awayMoneyline : homeMoneyline).replaceAll('+', '');
      }
      return awayMoneyline?.replaceAll('+', '') ?? homeMoneyline?.replaceAll('+', '') ?? 'N/A';
    } catch (e) {
      return 'N/A';
    }
  }

  /// Helper method to get favorite team for event
  String _getFavoriteTeam(SportsbookEvent event, String platform) {
    try {
      final bookmark = event.bookmark.firstWhere(
        (b) => b.marketTitle.toLowerCase() == platform.toLowerCase(),
        orElse: () => event.bookmark.first,
      );
      final h2hMarket = bookmark.market.firstWhere(
        (m) => m.key == 'h2h',
        orElse: () => bookmark.market.first,
      );
      final awayMoneyline = h2hMarket.outcome.awayTeam?.american;
      final homeMoneyline = h2hMarket.outcome.homeTeam?.american;

      if (awayMoneyline != null && homeMoneyline != null) {
        final awayValue = int.tryParse(awayMoneyline) ?? 0;
        final homeValue = int.tryParse(homeMoneyline) ?? 0;
        return awayValue < homeValue ? event.awayTeam : event.homeTeam;
      }
      return awayMoneyline != null ? event.awayTeam : event.homeTeam;
    } catch (e) {
      return event.homeTeam;
    }
  }

  /// Helper method to get moneyline for a specific bookmark
  String _getMoneylineForBookmark(Bookmark bookmark) {
    try {
      final h2hMarket = bookmark.market.firstWhere(
        (m) => m.key == 'h2h',
        orElse: () => bookmark.market.first,
      );
      final awayMoneyline = h2hMarket.outcome.awayTeam?.american;
      final homeMoneyline = h2hMarket.outcome.homeTeam?.american;
      
      // Return the favorite (algebraically lower value)
      if (awayMoneyline != null && homeMoneyline != null) {
        final awayValue = int.tryParse(awayMoneyline) ?? 0;
        final homeValue = int.tryParse(homeMoneyline) ?? 0;
        return (awayValue < homeValue ? awayMoneyline : homeMoneyline).replaceAll('+', '');
      }
      return awayMoneyline?.replaceAll('+', '') ?? homeMoneyline?.replaceAll('+', '') ?? 'N/A';
    } catch (e) {
      return 'N/A';
    }
  }

  /// Helper method to get favorite team for a specific bookmark
  String _getFavoriteTeamForBookmark(SportsbookEvent event, Bookmark bookmark) {
    try {
      final h2hMarket = bookmark.market.firstWhere(
        (m) => m.key == 'h2h',
        orElse: () => bookmark.market.first,
      );
      final awayMoneyline = h2hMarket.outcome.awayTeam?.american;
      final homeMoneyline = h2hMarket.outcome.homeTeam?.american;

      if (awayMoneyline != null && homeMoneyline != null) {
        final awayValue = int.tryParse(awayMoneyline) ?? 0;
        final homeValue = int.tryParse(homeMoneyline) ?? 0;
        return awayValue < homeValue ? event.awayTeam : event.homeTeam;
      }
      return awayMoneyline != null ? event.awayTeam : event.homeTeam;
    } catch (e) {
      return event.homeTeam;
    }
  }
  /// Get NBA Finals events based on platform selection
  List<Map<String, dynamic>> _getCurrentNbaFinalsEvents() {
    final platform = controller.selectedPlatform.value;
    if (platform == 1) {
      return [controller.draftkingsEvents.firstWhere((e) => e['is_nba_finals'] == true, orElse: () => {})];
    } else if (platform == 2) {
      return [controller.events.firstWhere((e) => e['is_nba_finals'] == true, orElse: () => {})];
    } else if (platform == 3) {
      return [controller.betmgmEvents.firstWhere((e) => e['is_nba_finals'] == true, orElse: () => {})];
    } else {
      // All platforms
      final all = <Map<String, dynamic>>[];
      final fanduel = controller.events.firstWhere((e) => e['is_nba_finals'] == true, orElse: () => {});
      final draftkings = controller.draftkingsEvents.firstWhere((e) => e['is_nba_finals'] == true, orElse: () => {});
      final betmgm = controller.betmgmEvents.firstWhere((e) => e['is_nba_finals'] == true, orElse: () => {});
      if (fanduel.isNotEmpty) all.add(fanduel);
      if (draftkings.isNotEmpty) all.add(draftkings);
      if (betmgm.isNotEmpty) all.add(betmgm);
      return all;
    }
  }

  /// Build NBA Finals cards
  List<Widget> _buildNbaFinalsCards() {
    final platform = controller.selectedPlatform.value;
    
    // Read directly from controller to get latest AI predictions
    final fanduelTeam = nbaFinalsController.getLowestOddsTeam('FanDuel');
    final draftkingsTeam = nbaFinalsController.getLowestOddsTeam('DraftKings');
    final betmgmTeam = nbaFinalsController.getLowestOddsTeam('BetMGM');

    final List<Widget> cards = [];

    // Filter based on selected platform
    // Platform 0 = All, 1 = DraftKings, 2 = FanDuel, 3 = BetMGM
    
    if (platform == 0 || platform == 2) {
      // FanDuel card
      if (fanduelTeam != null) {
        final aiPrediction = fanduelTeam.aiPrediction ?? nbaFinalsController.getAiPrediction('FanDuel', fanduelTeam.teamName);
        final isAiLoading = nbaFinalsController.isLoading.value || nbaFinalsController.isAiLoading.value;
        final isLoadingAi = aiPrediction == null && isAiLoading;

        cards.add(
          Padding(
            padding: EdgeInsets.only(bottom: 20.h),
            child: FanduelCard(
              eventId: '3',
              title: '2025-26 NBA Finals Winner',
              subtitle: '',
              date: formatPrettyDate(fanduelTeam.date),
              marketPercentage: fanduelTeam.price,
              aiPercentage: isLoadingAi ? null : (aiPrediction ?? 'N/A'),
              team: fanduelTeam.teamName,
              bgColor: fanduelBgColor,
              borderColor: fanduelBgColor,
              platformTagBgColor: AppColors.fanduelColor,
              platformTagBorderColor: Colors.black,
              platform: 'FanDuel',
              isSaved: false,
              showBookmark: false, // Hide bookmark for NBA Finals
              customOnTap: () {
                Get.to(() => NbaFinalsDetailsScreen(
                  platform: 'FanDuel',
                  bgColor: fanduelBgColor,
                ));
              },
            ),
          ),
        );
      }
    }

    if (platform == 0 || platform == 1) {
      // DraftKings card
      if (draftkingsTeam != null) {
        final aiPrediction = draftkingsTeam.aiPrediction ?? nbaFinalsController.getAiPrediction('DraftKings', draftkingsTeam.teamName);
        final isAiLoading = nbaFinalsController.isLoading.value || nbaFinalsController.isAiLoading.value;
        final isLoadingAi = aiPrediction == null && isAiLoading;

        cards.add(
          Padding(
            padding: EdgeInsets.only(bottom: 20.h),
            child: DraftkingsCard(
              eventId: 'dk3',
              title: '2025-26 NBA Finals Winner',
              subtitle: '',
              date: formatPrettyDate(draftkingsTeam.date),
              marketPercentage: draftkingsTeam.price,
              aiPercentage: isLoadingAi ? null : (aiPrediction ?? 'N/A'),
              team: draftkingsTeam.teamName,
              bgColor: draftkingsBgColor,
              borderColor: draftkingsBgColor,
              platformTagBgColor: AppColors.draftkingsColor,
              platformTagBorderColor: Colors.black,
              platform: 'DraftKings',
              isSaved: false,
              showBookmark: false, // Hide bookmark for NBA Finals
              customOnTap: () {
                Get.to(() => NbaFinalsDetailsScreen(
                  platform: 'DraftKings',
                  bgColor: draftkingsBgColor,
                ));
              },
            ),
          ),
        );
      }
    }

    if (platform == 0 || platform == 3) {
      // BetMGM card
      if (betmgmTeam != null) {
        final aiPrediction = betmgmTeam.aiPrediction ?? nbaFinalsController.getAiPrediction('BetMGM', betmgmTeam.teamName);
        final isAiLoading = nbaFinalsController.isLoading.value || nbaFinalsController.isAiLoading.value;
        final isLoadingAi = aiPrediction == null && isAiLoading;

        cards.add(
          Padding(
            padding: EdgeInsets.only(bottom: 20.h),
            child: DraftkingsCard(
              eventId: 'mgm3',
              title: '2025-26 NBA Finals Winner',
              subtitle: '',
              date: formatPrettyDate(betmgmTeam.date),
              marketPercentage: betmgmTeam.price,
              aiPercentage: isLoadingAi ? null : (aiPrediction ?? 'N/A'),
              team: betmgmTeam.teamName,
              bgColor: betmgmBgColor,
              borderColor: betmgmBgColor,
              platformTagBgColor: AppColors.betmgmColor,
              platformTagBorderColor: Colors.black,
              platform: 'BetMGM',
              isSaved: false,
              showBookmark: false, // Hide bookmark for NBA Finals
              customOnTap: () {
                Get.to(() => NbaFinalsDetailsScreen(
                  platform: 'BetMGM',
                  bgColor: betmgmBgColor,
                ));
              },
            ),
          ),
        );
      }
    }

    return cards;
  }

  /// Build sportsbook cards for NBA Odds or MLB
  List<Widget> _buildSportsbookCards({required List<SportsbookEvent> events, required String title}) {
    final platform = sportsController.selectedPlatform.value;

    final List<Widget> cards = [];

    for (var event in events) {
      // Filter by date: only include current or upcoming events
      if (!_isCurrentOrUpcomingDate(event.date)) {
        continue; // Skip past events
      }

      for (var bookmark in event.bookmark) {
        final marketPlace = bookmark.marketTitle;

        // Filter by platform if specific platform is selected
        if (platform != 0) {
          final platformName = platform == 1 ? 'DraftKings' : platform == 2 ? 'FanDuel' : 'BetMGM';
          if (marketPlace.toLowerCase() != platformName.toLowerCase()) continue;
        }

        // Get moneyline and favorite team using robust helpers
        final favoriteTeam = _getFavoriteTeamForBookmark(event, bookmark);
        final moneylineOdds = _getMoneylineForBookmark(bookmark);

        final isFanduel = marketPlace.toLowerCase() == 'fanduel';
        final isBetMgm = marketPlace.toLowerCase() == 'betmgm';

        Color bgColor;
        Color borderColor;

        if (isFanduel) {
          bgColor = fanduelBgColor;
          borderColor = fanduelBgColor;
        } else if (isBetMgm) {
          bgColor = betmgmBgColor;
          borderColor = betmgmBgColor;
        } else {
          bgColor = draftkingsBgColor;
          borderColor = draftkingsBgColor;
        }

        // Find h2h, spreads, and totals markets early for use in onTap and bookmark data
        final h2hMarket = bookmark.market.firstWhere((m) => m.key == 'h2h', orElse: () => bookmark.market.first);
        final spreadsMarket = bookmark.market.firstWhere((m) => m.key == 'spreads', orElse: () => bookmark.market.first);
        final totalsMarket = bookmark.market.firstWhere((m) => m.key == 'totals', orElse: () => bookmark.market.first);

        // Custom onTap for navigating to details screen
        void customOnTap() {
          // Get moneyline odds
          final awayMoneyline = h2hMarket.outcome.awayTeam?.american ?? '-';
          final homeMoneyline = h2hMarket.outcome.homeTeam?.american ?? '-';

          // Get spread odds (american values)
          final awaySpread = spreadsMarket.outcome.awayTeam?.american ?? '-';
          final homeSpread = spreadsMarket.outcome.homeTeam?.american ?? '-';

          // Get total values (just american odds, no points)
          final overTotal = totalsMarket.outcome.over?.american ?? '-';
          final underTotal = totalsMarket.outcome.under?.american ?? '-';

          Get.to(() => SportsCardDetailsScreen(
            title: title,
            subtitle: '${event.awayTeam} vs ${event.homeTeam}',
            date: sportsController.formatPrettyDate(event.date),
            marketPercentage: _formatMoneyline(moneylineOdds),
            aiPercentage: 'N/A',
            team: favoriteTeam,
            isFanduel: isFanduel,
            bgColor: bgColor,
            eventId: event.eventId,
            platform: marketPlace,
            awayTeam: event.awayTeam,
            homeTeam: event.homeTeam,
            spreadAway: awaySpread,
            spreadHome: homeSpread,
            moneylineAway: awayMoneyline,
            moneylineHome: homeMoneyline,
            totalOver: overTotal,
            totalUnder: underTotal,
          ));
        }

        // Check if event is already saved
        final isSaved = sportsController.isEventSaved(event.eventId, marketPlace);

        // Build bookmark data for saving
        final bookmarkData = <String, dynamic>{
          'market_title': bookmark.marketTitle,
          'h2h': {
            'away_team': h2hMarket.outcome.awayTeam?.american,
            'home_team': h2hMarket.outcome.homeTeam?.american,
          },
        };

        cards.add(
          Padding(
            padding: EdgeInsets.only(bottom: 16.h),
            child: GestureDetector(
              onTap: customOnTap,
              child: _buildSportsbookOnlyCard(
                title: title,
                subtitle: '${event.awayTeam} vs ${event.homeTeam}',
                date: sportsController.formatPrettyDate(event.date),
                marketPercentage: _formatMoneyline(moneylineOdds),
                team: favoriteTeam,
                bgColor: bgColor,
                borderColor: borderColor,
                platformTagBgColor: isFanduel ? AppColors.fanduelColor : (isBetMgm ? AppColors.betmgmColor : AppColors.draftkingsColor),
                platformTagBorderColor: Colors.black,
                platform: marketPlace,
                iconAsset: title.toUpperCase().contains('NFL') 
                    ? 'assets/images/nfl.png' 
                    : (title.toUpperCase().contains('MLB') ? 'assets/images/mlb.png' : 'assets/images/NBA.png'),
                isSaved: isSaved,
                eventId: event.eventId,
                bookmark: bookmarkData,
              ),
            ),
          ),
        );
      }
    }

    return cards;
  }

  /// Build card with only sportsbook value (no AI section)
  Widget _buildSportsbookOnlyCard({
    required String title,
    required String subtitle,
    required String date,
    required String marketPercentage,
    required String team,
    required Color bgColor,
    required Color borderColor,
    required Color platformTagBgColor,
    required Color platformTagBorderColor,
    required String platform,
    required String iconAsset,
    required bool isSaved,
    String? eventId,
    Map<String, dynamic>? bookmark,
  }) {
    return GetBuilder<SportsHomeController>(
      id: 'saved_events',
      builder: (sportsHomeController) {
        // Check if event is saved (reactive)
        final eventIsSaved = eventId != null 
            ? sportsHomeController.isEventSaved(eventId, platform)
            : false;

        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: AppColors.gray300, width: 1.w),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.asset(iconAsset, width: 44.w, height: 44.h),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: AppTextStyles.bodyLarge
                                .copyWith(fontWeight: FontWeight.w700)),
                        if (subtitle.isNotEmpty) ...[
                          SizedBox(height: 4.h),
                          Text(subtitle,
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: const Color(0xff848484),
                                fontWeight: FontWeight.w400,
                                fontSize: 14.sp,
                              )),
                        ],
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () async {
                      // If already saved, do nothing
                      if (eventIsSaved) {
                        return;
                      }

                      // Check if we have an event ID
                      if (eventId == null) {
                        print('❌ Event ID is null');
                        return;
                      }

                      print('✅ Saving event: $eventId on $platform');

                      final isNfl = title.toUpperCase().contains('NFL');
                      final isMlb = iconAsset.toLowerCase().contains('mlb') || 
                                    title.toUpperCase().contains('MLB');

                      // Save event via API
                      final success = await sportsHomeController.saveEvent(
                        eventId: eventId,
                        marketPlace: platform,
                        isMlb: isMlb,
                        isNfl: isNfl,
                        title: title,
                        subtitle: subtitle,
                        endDate: date,
                        marketPercentage: marketPercentage,
                        team: team,
                        bookmark: bookmark,
                      );

                      print('💾 Save result: $success');

                      if (success) {
                        // Refresh saved events list
                        await sportsHomeController.fetchSavedEvents();

                        Get.snackbar(
                          'Saved',
                          'Event saved to your list',
                          snackPosition: SnackPosition.BOTTOM,
                          backgroundColor: AppColors.primary.withValues(alpha: 0.9),
                          colorText: Colors.white,
                        );

                        // Update the UI
                        print('🔄 Calling controller.update()');
                        sportsHomeController.update(['saved_events']);
                      } else {
                        Get.snackbar(
                          'Error',
                          'Failed to save event',
                          snackPosition: SnackPosition.BOTTOM,
                          backgroundColor: Colors.red.withValues(alpha: 0.9),
                          colorText: Colors.white,
                        );
                      }
                    },
                    child: Container(
                      padding: EdgeInsets.all(4.w),
                      child: Image.asset(
                        eventIsSaved
                            ? 'assets/icons/bookmark_active.png'
                            : 'assets/icons/bookmark.png',
                        width: 20.w,
                        height: 20.h,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: platformTagBgColor,
                      borderRadius: BorderRadius.circular(6.r),
                      border: Border.all(color: platformTagBorderColor, width: 1.w),
                    ),
                    child: Text(platform,
                        style: AppTextStyles.bodySmall.copyWith(
                            color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(date,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall.copyWith(
                            fontWeight: FontWeight.w400,
                            fontSize: 12.sp,
                            color: const Color(0xff848484))),
                  ),
                ],
              ),
              SizedBox(height: 20.h),
              // Only show Sportsbook section (full width, no AI section)
              Row(
                children: [
                  Expanded(
                    child: SportsComparisonTab(
                      title: 'Sportsbook',
                      percentage: marketPercentage,
                      team: team,
                      percentageColor: const Color(0xff4588C6),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Format moneyline odds - remove '+' for positive values
  String _formatMoneyline(String? odds) {
    if (odds == null || odds == 'N/A') return 'N/A';
    if (odds.startsWith('+')) {
      return odds.substring(1);
    }
    return odds;
  }

  String formatPrettyDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr).toLocal();
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      return "${months[date.month - 1]} ${date.day}, ${date.year}";
    } catch (e) {
      return dateStr;
    }
  }

  /// Helper method to check if a date string is now or in the future
  /// Returns true if the event time is >= current time OR within live grace period
  /// Uses UTC time to match website behavior (no timezone conversion)
  bool _isCurrentOrUpcomingDate(String dateStr) {
    try {
      // Parse the date string as UTC (same as API response)
      final eventDate = DateTime.parse(dateStr); // Keep as UTC
      final now = DateTime.now().toUtc(); // Convert current time to UTC

      // Compare exact datetime in UTC (includes time, not just date)
      final isFuture = eventDate.isAfter(now);
      final isNow = eventDate.isAtSameMomentAs(now);
      
      // Add grace period for LIVE games (3 hours = covers most NBA games)
      final liveGracePeriod = const Duration(hours: 3);
      final isLiveGame = eventDate.isAfter(now.subtract(liveGracePeriod)) && eventDate.isBefore(now);

      final isCurrentOrUpcoming = isFuture || isNow || isLiveGame;

      // Debug logging
      print("=== Date Filter Check ===");
      print("Event Date (UTC): $eventDate (${eventDate.hour.toString().padLeft(2, '0')}:${eventDate.minute.toString().padLeft(2, '0')})");
      print("Now (UTC): $now (${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')})");
      print("Hours Since Start: ${now.difference(eventDate).inHours}h ${now.difference(eventDate).inMinutes % 60}m");
      print("Is Future: $isFuture | Is Now: $isNow | Is Live (within 3h): $isLiveGame");
      print("Is Current/Upcoming: $isCurrentOrUpcoming");
      print("========================");

      return isCurrentOrUpcoming;
    } catch (e) {
      // If parsing fails, include the event to be safe
      print("Error parsing date '$dateStr': $e");
      return true;
    }
  }
}

class SportsEventsController extends GetxController {
  final selectedPlatform = 0.obs;
  final selectedCategory = 'NBA Odds'.obs;
  final isLoading = false.obs;

  final RxList<Map<String, dynamic>> _events = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> _draftkingsEvents = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> _betmgmEvents = <Map<String, dynamic>>[].obs;

  List<Map<String, dynamic>> get events => _events;
  List<Map<String, dynamic>> get draftkingsEvents => _draftkingsEvents;
  List<Map<String, dynamic>> get betmgmEvents => _betmgmEvents;

  final Set<int> _savedFanduelEventIds = <int>{};

  // NBA Finals Controller reference
  NbaFinalsOddsController? nbaFinalsController;

  @override
  void onInit() {
    super.onInit();
    // Ensure NBA Finals controller is initialized and permanent
    if (Get.isRegistered<NbaFinalsOddsController>()) {
      nbaFinalsController = Get.find<NbaFinalsOddsController>();
    } else {
      nbaFinalsController = Get.put(NbaFinalsOddsController(), permanent: true);
    }
    loadStaticData();
  }

  void selectPlatform(int index) {
    selectedPlatform.value = index;
    // Don't reset category - preserve user's current selection
    loadEventsForCurrentSelection();
    update(); // Trigger UI rebuild
  }

  void selectCategory(String category) {
    selectedCategory.value = category;
    loadEventsForCurrentSelection();
    update(); // Trigger UI rebuild
  }

  void loadEventsForCurrentSelection() {
    final platform = selectedPlatform.value;
    final category = selectedCategory.value;

    // Clear all lists first
    _events.clear();
    _draftkingsEvents.clear();
    _betmgmEvents.clear();

    if (platform == 0 || platform == 2) {
      // Index 2 = Fanduel
      if (category == 'NBA Odds' || category == 'NBA') {
        _loadFanduelNbaOdds();
      } else {
        _loadFanduelNbaFinals();
      }
    }
    if (platform == 0 || platform == 1) {
      // Index 1 = Draftkings
      if (category == 'NBA Odds' || category == 'NBA') {
        _loadDraftkingsNbaOdds();
      } else {
        _loadDraftkingsNbaFinals();
      }
    }
    if (platform == 0 || platform == 3) {
      // Index 3 = BetMGM
      if (category == 'NBA Odds' || category == 'NBA') {
        _loadBetMgmNbaOdds();
      } else {
        _loadBetMgmNbaFinals();
      }
    }
  }

  void loadStaticData() {
    loadEventsForCurrentSelection();
  }

  void _loadFanduelNbaOdds() {
    _events.assignAll([
      {
        'event_id': 1,
        'title': 'NBA Championship Odds 2026',
        'subtitle': 'Thunder Vs Pistons',
        'endDate': '2026-06-15T00:00:00',
        'marketPercentage': '700',
        'aiPercentage': '850',
        'team': 'Thunder',
        'marketPlace': 'FanDuel',
      },
      {
        'event_id': 2,
        'title': 'NBA Championship Odds 2026',
        'subtitle': 'Celtics Vs Lakers',
        'endDate': '2026-06-15T00:00:00',
        'marketPercentage': '600',
        'aiPercentage': '550',
        'team': 'Celtics',
        'marketPlace': 'FanDuel',
      },
    ]);
  }

  void _loadFanduelNbaFinals() {
    // Get the team with lowest odds from API
    final lowestTeam = nbaFinalsController?.getLowestOddsTeam('FanDuel');

    if (lowestTeam != null) {
      final aiPrediction = lowestTeam.aiPrediction ?? nbaFinalsController?.getAiPrediction('FanDuel', lowestTeam.teamName);
      final isAiLoading = (nbaFinalsController?.isLoading.value ?? false) ||
                          (nbaFinalsController?.isAiLoading.value ?? false);
      final isLoadingAi = aiPrediction == null && isAiLoading;
      
      print('=== _loadFanduelNbaFinals: team=${lowestTeam.teamName}, aiPrediction=$aiPrediction, isLoadingAi=$isLoadingAi ===');

      _events.assignAll([
        {
          'event_id': 3,
          'title': '2025-26 NBA Finals Winner',
          'subtitle': '',
          'endDate': lowestTeam.date,
          'marketPercentage': lowestTeam.price,
          'aiPercentage': isLoadingAi ? null : (aiPrediction ?? 'N/A'),
          'team': lowestTeam.teamName,
          'marketPlace': 'FanDuel',
          'is_nba_finals': true,
          'platform': 'FanDuel',
        },
      ]);
    } else {
      _events.clear();
    }
  }

  void _loadDraftkingsNbaOdds() {
    _draftkingsEvents.assignAll([
      {
        'event_id': 'dk1',
        'title': 'NBA Championship Odds 2026',
        'subtitle': 'Warriors Vs Suns',
        'endDate': '2026-06-15T00:00:00',
        'marketPercentage': '750',
        'aiPercentage': '800',
        'team': 'Warriors',
        'marketPlace': 'DraftKings',
      },
      {
        'event_id': 'dk2',
        'title': 'NBA Championship Odds 2026',
        'subtitle': 'Bucks Vs 76ers',
        'endDate': '2026-06-15T00:00:00',
        'marketPercentage': '650',
        'aiPercentage': '700',
        'team': 'Bucks',
        'marketPlace': 'DraftKings',
      },
    ]);
  }

  void _loadDraftkingsNbaFinals() {
    // Get the team with lowest odds from API
    final lowestTeam = nbaFinalsController?.getLowestOddsTeam('DraftKings');

    if (lowestTeam != null) {
      final aiPrediction = lowestTeam.aiPrediction ?? nbaFinalsController?.getAiPrediction('DraftKings', lowestTeam.teamName);
      final isAiLoading = (nbaFinalsController?.isLoading.value ?? false) ||
                          (nbaFinalsController?.isAiLoading.value ?? false);
      final isLoadingAi = aiPrediction == null && isAiLoading;

      _draftkingsEvents.assignAll([
        {
          'event_id': 'dk3',
          'title': '2025-26 NBA Finals Winner',
          'subtitle': '',
          'endDate': lowestTeam.date,
          'marketPercentage': lowestTeam.price,
          'aiPercentage': isLoadingAi ? null : (aiPrediction ?? 'N/A'),
          'team': lowestTeam.teamName,
          'marketPlace': 'DraftKings',
          'is_nba_finals': true,
          'platform': 'DraftKings',
        },
      ]);
    } else {
      _draftkingsEvents.clear();
    }
  }

  void _loadBetMgmNbaOdds() {
    _betmgmEvents.assignAll([
      {
        'event_id': 'mgm1',
        'title': 'NBA Championship Odds 2026',
        'subtitle': 'Heat Vs Mavericks',
        'endDate': '2026-06-15T00:00:00',
        'marketPercentage': '900',
        'aiPercentage': '950',
        'team': 'Heat',
        'marketPlace': 'BetMGM',
      },
      {
        'event_id': 'mgm2',
        'title': 'NBA Championship Odds 2026',
        'subtitle': 'Nuggets Vs Clippers',
        'endDate': '2026-06-15T00:00:00',
        'marketPercentage': '800',
        'aiPercentage': '850',
        'team': 'Nuggets',
        'marketPlace': 'BetMGM',
      },
    ]);
  }

  void _loadBetMgmNbaFinals() {
    // Get the team with lowest odds from API
    final lowestTeam = nbaFinalsController?.getLowestOddsTeam('BetMGM');
    print('=== _loadBetMgmNbaFinals: lowestTeam = ${lowestTeam?.teamName ?? "null"} ===');

    if (lowestTeam != null) {
      final aiPrediction = lowestTeam.aiPrediction ?? nbaFinalsController?.getAiPrediction('BetMGM', lowestTeam.teamName);
      final isAiLoading = (nbaFinalsController?.isLoading.value ?? false) ||
                          (nbaFinalsController?.isAiLoading.value ?? false);
      final isLoadingAi = aiPrediction == null && isAiLoading;

      _betmgmEvents.assignAll([
        {
          'event_id': 'mgm3',
          'title': '2025-26 NBA Finals Winner',
          'subtitle': '',
          'endDate': lowestTeam.date,
          'marketPercentage': lowestTeam.price,
          'aiPercentage': isLoadingAi ? null : (aiPrediction ?? 'N/A'),
          'team': lowestTeam.teamName,
          'marketPlace': 'BetMGM',
          'is_nba_finals': true,
          'platform': 'BetMGM',
        },
      ]);
      print('=== BetMGM NBA Finals event loaded with ${_betmgmEvents.length} items ===');
    } else {
      _betmgmEvents.clear();
      print('=== BetMGM NBA Finals: No lowest team found, clearing events ===');
    }
  }

  bool isEventSaved(int eventId) => _savedFanduelEventIds.contains(eventId);

  void saveEvent({required int eventId}) {
    if (_savedFanduelEventIds.contains(eventId)) {
      _savedFanduelEventIds.remove(eventId);
    } else {
      _savedFanduelEventIds.add(eventId);
    }
  }
}
