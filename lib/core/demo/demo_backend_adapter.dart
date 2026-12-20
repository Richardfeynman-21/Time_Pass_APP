import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Stateful in-memory backend fixture implementing all Trashly REST contracts.
///
/// Used both in `--dart-define=DEMO_AUTH=true` offline demo mode and as the
/// shared HTTP adapter in automated tests.
class DemoBackendAdapter implements HttpClientAdapter {
  DemoBackendAdapter({
    this.authenticated = true,
    this.onboarded = true,
    this.acceptAnyBearerToken = false,
  }) {
    _seedInitialState();
  }

  bool authenticated;
  bool onboarded;
  final bool acceptAnyBearerToken;
  int _idSeq = 100;
  bool isOnAlumniWishlist = false;

  late Map<String, dynamic> userJson;
  late Map<String, dynamic> verifiedProfileJson;
  late List<Map<String, dynamic>> posts;
  late Map<String, Map<String, dynamic>> threadsById;
  late List<Map<String, dynamic>> confessions;
  late List<Map<String, dynamic>> events;
  late Set<String> remindedEventIds;
  late List<Map<String, dynamic>> opportunities;
  late Set<String> savedOpportunityIds;
  late List<Map<String, dynamic>> alumniQuestions;
  late List<Map<String, dynamic>> connectProfiles;
  late List<Map<String, dynamic>> connectRequests;
  late Set<String> sentLikeProfileIds;
  late Set<String> hiddenProfileIds;
  late Set<String> reportedProfileIds;
  late List<Map<String, dynamic>> conversations;
  late List<Map<String, dynamic>> sparks;
  late List<String> recentSearches;
  late List<String> quickPickSuggestions;
  late List<Map<String, dynamic>> deckPresets;
  late List<Map<String, dynamic>> myActivityItems;

  void _seedInitialState() {
    isOnAlumniWishlist = false;
    verifiedProfileJson = <String, dynamic>{
      'gender_label': 'Female',
      'domain_label': "@student.nitw.ac.in · Class of '26",
      'cohort_badge': 'Permanently locked',
      'mode': 'student',
      'email': 'student26@student.nitw.ac.in',
      'is_nitw_student': true,
    };

    userJson = <String, dynamic>{
      'handle': 'campus_owl_26',
      'locked_email': 'student26@student.nitw.ac.in',
      'campus_tag': "B.Tech CSE '26",
      'bio': 'Coffee walks, late-night library marathons & indie cinema.',
      'avatar_emoji': '🦉',
      'matches_count': 6,
      'posts_count': 4,
      'confessions_count': 2,
      'deck': onboarded
          ? <String, dynamic>{
              'active_deck_id': 'coffee_chill',
              'lead_prompt_label': 'Currently Watching',
              'lead_prompt_answer': 'Dune: Part Two & Severance',
              'second_prompt_label': 'Favorite Campus Spot',
              'second_prompt_answer': 'Library terrace after 8 PM',
              'vibe_chips': <String>['Night Owl', 'Movie Buff', 'Coffee Walk'],
              'show_deck_in_connect': true,
            }
          : <String, dynamic>{
              'active_deck_id': '',
              'lead_prompt_label': '',
              'lead_prompt_answer': '',
              'second_prompt_label': '',
              'second_prompt_answer': '',
              'vibe_chips': <String>[],
              'show_deck_in_connect': false,
            },
      'about_me': <String, dynamic>{
        'gender': 'Female',
        'interests': <String>['Indie Cinema', 'Filter Coffee', 'Hackathons'],
      },
      'privacy': <String, dynamic>{
        'visibility_mode': 'campusOnly',
        'mutual_reveal_enabled': true,
        'hide_branch_and_year': false,
        'anonymous_confession_mode': true,
      },
      'notifications': <String, dynamic>{
        'notif_matches': true,
        'notif_messages': true,
        'notif_confessions': true,
      },
    };

    recentSearches = <String>[
      'Interstellar',
      'ECE Lab',
      'Hostel Wi-Fi',
      '@velvet_chai',
      'Library 2nd Floor',
    ];

    quickPickSuggestions = <String>[
      'silent_spark',
      'mess_critic',
      'library_ghost',
    ];

    deckPresets = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'coffee_chill',
        'emoji': '☕',
        'title': 'Midnight Coffee & Cinema',
        'badge_label': 'Match Deck · Chill',
        'prompt_label': 'Currently Watching',
        'prompt_answer': 'Dune: Part Two & Severance',
        'chips': <String>['Night Owl', 'Movie Buff', 'Coffee Walk'],
      },
      <String, dynamic>{
        'id': 'campus_runner',
        'emoji': '🏃',
        'title': 'Morning Track & Filter Coffee',
        'badge_label': 'Match Deck · Active',
        'prompt_label': 'Favorite Campus Spot',
        'prompt_answer': 'Stadium track at 6:30 AM',
        'chips': <String>['Early Bird', 'Athletics', 'Filter Coffee'],
      },
    ];

    posts = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': '1',
        'kind': 'movies',
        'author_handle': '@velvet_chai',
        'author_badge': "CSE '26",
        'gender_label': 'Female',
        'time_ago': '18m ago',
        'title': 'Interstellar IMAX re-release meetup at Warangal?',
        'body':
            'Anyone down for late masala dosa then Friday night show if we split cab fare?',
        'score': 142,
        'user_vote': 'none',
        'comment_count': 3,
        'is_bookmarked': false,
        'image_urls': <String>[],
        'tags': <String>['#Movies', '#Cinema', '#FoodDebate'],
        'poll': <String, dynamic>{
          'id': 'poll_1',
          'question': 'Best showtime for Friday?',
          'allow_multiple': false,
          'options': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'o1', 'text': '6:30 PM Show', 'votes': 14},
            <String, dynamic>{'id': 'o2', 'text': '9:45 PM Show', 'votes': 26},
          ],
          'user_voted_option_id': null,
          'user_voted_option_ids': <String>[],
        },
      },
      <String, dynamic>{
        'id': '2',
        'kind': 'guess_who',
        'author_handle': '@anonymous',
        'gender_label': 'Anonymous',
        'time_ago': '42m ago',
        'title': 'Acoustic session on the 1.8K terrace past midnight',
        'body':
            'You stayed until 2 AM debugging our DSP project even though your own quiz was at 8 AM.',
        'score': 94,
        'user_vote': 'none',
        'comment_count': 2,
        'is_bookmarked': false,
        'clues': <String>['Starts with A', "CSE '26"],
        'guesses_remaining': 19,
        'target_confession_id': 'conf_202',
        'tags': <String>['#Confessions', '#GuessWho'],
      },
      <String, dynamic>{
        'id': '3',
        'kind': 'whisper_audio',
        'author_handle': '@silent_circuit',
        'author_badge': "ECE '25",
        'gender_label': 'Male',
        'time_ago': '1h ago',
        'title': 'Acoustic whisper from Innovation Garage terrace',
        'body': 'Late-night breeze and zero assignments pending for once.',
        'score': 37,
        'user_vote': 'none',
        'comment_count': 1,
        'is_bookmarked': false,
        'audio_media_id': 'aud_3',
        'audio_url': '',
        'voice_mask': 'deepShadow',
        'audio_duration_label': '0:18',
        'waveform_bars': <double>[0.2, 0.5, 0.8, 0.4, 0.7, 0.9, 0.3, 0.6],
        'tags': <String>['#Whisper', '#DeepShadow'],
      },
      <String, dynamic>{
        'id': '4',
        'kind': 'standard',
        'author_handle': '@cinema_owl',
        'gender_label': 'Male',
        'time_ago': '2h ago',
        'title': 'Midnight mess chai counter restocked right now',
        'body': 'Hot samosas and ginger tea out behind Mega block.',
        'score': 112,
        'user_vote': 'none',
        'comment_count': 4,
        'is_bookmarked': false,
        'tags': <String>['#SpringSpree26', '#HostelCanteen'],
      },
    ];

    threadsById = <String, Map<String, dynamic>>{
      '1': <String, dynamic>{
        'id': '1',
        'kind': 'movies',
        'author_handle': '@velvet_chai',
        'gender_label': 'Female',
        'author_meta': "CSE '26 · 18m ago",
        'author_badge': 'OP',
        'zone_label': 'Main Gate',
        'title': 'Interstellar IMAX re-release meetup at Warangal?',
        'body':
            'Anyone down for late masala dosa then Friday night show if we split cab fare?',
        'tags': <String>['#Movies', '#SpringSpree26'],
        'score': 142,
        'user_vote': 'none',
        'total_responses': 3,
        'is_bookmarked': false,
        'is_muted': false,
        'is_hidden': false,
        'is_reported': false,
        'poll': <String, dynamic>{
          'id': 'poll_1',
          'question': 'Best showtime for Friday?',
          'allow_multiple': false,
          'options': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'o1', 'text': '6:30 PM Show', 'votes': 14},
            <String, dynamic>{'id': 'o2', 'text': '9:45 PM Show', 'votes': 26},
          ],
          'user_voted_option_id': null,
          'user_voted_option_ids': <String>[],
        },
        'comments': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'c1',
            'author_handle': '@silent_circuit',
            'gender_label': 'Male',
            'is_op': false,
            'author_meta': "ECE '25",
            'body': 'Count me in for the 9:45 PM show!',
            'score': 19,
            'is_upvoted': false,
            'time_ago': '14m ago',
            'age_minutes': 14,
            'replies': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'c1_r1',
                'author_handle': '@velvet_chai',
                'gender_label': 'Female',
                'is_op': true,
                'body': 'Awesome, locking 3 seats near row J.',
                'score': 7,
                'is_upvoted': false,
                'time_ago': '10m ago',
                'age_minutes': 10,
                'replies': <Map<String, dynamic>>[],
              },
            ],
          },
          <String, dynamic>{
            'id': 'c2',
            'author_handle': '@campus_runner',
            'gender_label': 'Male',
            'is_op': false,
            'body': 'Extra masala dosa before we leave?',
            'score': 5,
            'is_upvoted': false,
            'time_ago': '3m ago',
            'age_minutes': 3,
            'replies': <Map<String, dynamic>>[],
          },
        ],
      },
      '2': <String, dynamic>{
        ..._buildThreadStub(
          '2',
          '@anonymous',
          'Acoustic session on the 1.8K terrace past midnight',
        ),
        'kind': 'guess_who',
        'author_meta': 'Anonymous · 42m ago',
        'body':
            'You stayed until 2 AM debugging our DSP project even though your own quiz was at 8 AM.',
        'score': 94,
        'total_responses': 2,
        'clues': <String>['Starts with A', "CSE '26"],
        'guesses_remaining': 19,
        'target_confession_id': 'conf_202',
        'tags': <String>['#Confessions', '#GuessWho'],
      },
      '3': <String, dynamic>{
        ..._buildThreadStub(
          '3',
          '@silent_circuit',
          'Acoustic whisper from Innovation Garage terrace',
        ),
        'kind': 'whisper_audio',
        'author_meta': "ECE '25 · 1h ago",
        'gender_label': 'Male',
        'author_badge': "ECE '25",
        'body': 'Late-night breeze and zero assignments pending for once.',
        'score': 37,
        'total_responses': 1,
        'audio_media_id': 'aud_3',
        'audio_url': '',
        'voice_mask': 'deepShadow',
        'audio_duration_label': '0:18',
        'waveform_bars': <double>[0.2, 0.5, 0.8, 0.4, 0.7, 0.9, 0.3, 0.6],
        'tags': <String>['#Whisper', '#DeepShadow'],
      },
      '4': _buildThreadStub(
          '4', '@hostel_observer', 'Midnight mess chai counter restocked'),
      'my_post_1': <String, dynamic>{
        ..._buildThreadStub(
          'my_post_1',
          '@campus_owl_26',
          'Late-night filter coffee run near 1.8K mess hits different after lab',
        ),
        'author_badge': "CSE '26",
        'author_meta': 'Campus Life · 2h ago',
        'body':
            'Brought headphones and finished half my OS assignment before the evening breeze kicked in.',
        'score': 68,
        'total_responses': 14,
        'tags': <String>['#CampusLife', '#18KMess'],
      },
      'my_post_2': <String, dynamic>{
        ..._buildThreadStub(
          'my_post_2',
          '@campus_owl_26',
          'Unpopular opinion: 1.8K mess dosa beats every food court stall',
        ),
        'author_badge': "CSE '26",
        'author_meta': 'Hostel & Mess · 3d ago',
        'body':
            'Crispy edges, unlimited coconut chutney at 7:30 AM, and zero wait time if you show up before the 8:15 rush.',
        'score': 142,
        'total_responses': 38,
        'tags': <String>['#HostelAndMess', '#FoodDebate'],
      },
      'my_post_3': <String, dynamic>{
        ..._buildThreadStub(
          'my_post_3',
          '@campus_owl_26',
          'Golden hour on the main quad before evening club meetups',
        ),
        'author_badge': "CSE '26",
        'author_meta': 'Campus · 1w ago',
        'body': 'Acoustic warmups near the auditorium steps looked unreal today.',
        'score': 215,
        'total_responses': 29,
        'tags': <String>['#Campus', '#Quad'],
      },
      'my_post_4': <String, dynamic>{
        ..._buildThreadStub(
          'my_post_4',
          '@campus_owl_26',
          'Library 2nd floor outlets near the quiet wing are all fixed',
        ),
        'author_badge': "CSE '26",
        'author_meta': 'Academics · 2w ago',
        'body': 'Tested four desks in the back corner — full charge for mid-sems prep.',
        'score': 54,
        'total_responses': 11,
        'tags': <String>['#Library', '#StudySpot'],
      },
    };

    myActivityItems = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'my_post_1',
        'kind': 'post',
        'category_label': 'Post · Campus Life',
        'time_ago': '2h ago',
        'title':
            'Late-night filter coffee run near 1.8K mess hits different after lab',
        'body':
            'Brought headphones and finished half my OS assignment before the evening breeze kicked in.',
        'score': 68,
        'replies_count': 14,
        'target_thread_id': 'my_post_1',
      },
      <String, dynamic>{
        'id': 'my_conf_1',
        'kind': 'confession',
        'category_label': 'Confession · Guess Who',
        'time_ago': 'Yesterday',
        'body':
            'Saw you sketching circuit diagrams on the library terrace while everyone else was panicking before the signals quiz.',
        'clues': <String>['ECE / CSE', 'Central Library', '6:30 PM'],
        'guesses_count': 14,
        'status_label': '2 close',
        'target_confession_id': 'conf_204',
      },
      <String, dynamic>{
        'id': 'my_post_2',
        'kind': 'post',
        'category_label': 'Post · Hostel & Mess',
        'time_ago': '3d ago',
        'title':
            'Unpopular opinion: 1.8K mess dosa beats every food court stall',
        'body':
            'Crispy edges, unlimited coconut chutney at 7:30 AM, and zero wait time if you show up before the 8:15 rush.',
        'score': 142,
        'replies_count': 38,
        'target_thread_id': 'my_post_2',
      },
      <String, dynamic>{
        'id': 'my_conf_2',
        'kind': 'confession',
        'category_label': 'Confession · Guess Who',
        'time_ago': '5d ago',
        'body':
            'To the person wearing the vintage NITW hoodie in C-block corridor — your indie rock playlist taste is elite.',
        'clues': <String>['C-Block', "'26 Batch"],
        'guesses_count': 9,
        'status_label': 'Active',
        'target_confession_id': 'conf_202',
      },
      <String, dynamic>{
        'id': 'my_post_3',
        'kind': 'post',
        'category_label': 'Post · Campus',
        'time_ago': '1w ago',
        'title': 'Golden hour on the main quad before evening club meetups',
        'body': 'Acoustic warmups near the auditorium steps looked unreal today.',
        'score': 215,
        'replies_count': 29,
        'target_thread_id': 'my_post_3',
      },
      <String, dynamic>{
        'id': 'my_post_4',
        'kind': 'post',
        'category_label': 'Post · Academics',
        'time_ago': '2w ago',
        'title':
            'Library 2nd floor outlets near the quiet wing are all fixed',
        'body':
            'Tested four desks in the back corner — full charge for mid-sems prep.',
        'score': 54,
        'replies_count': 11,
        'target_thread_id': 'my_post_4',
      },
    ];

    confessions = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'conf_204',
        'number': 204,
        'confession_title': 'Guess Who',
        'author_handle': '@anonymous',
        'gender_label': 'Female',
        'time_ago': '24m ago',
        'body':
            'You stayed until 2 AM debugging our DSP lab even though your own quiz was at 8 AM.',
        'first_letter_clue': 'A',
        'branch_clue': "CSE '26",
        'guess_count': 19,
        'is_featured': true,
        'guesses': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'g_1',
            'alias': '#Alias14',
            'guess_text': 'Sounds like team lead from DSP batch B!',
            'time_ago': '12m ago',
          },
          <String, dynamic>{
            'id': 'g_2',
            'alias': '#Alias27',
            'guess_text': 'Definitely the third-row debugger from lab 2.',
            'time_ago': '6m ago',
          },
        ],
      },
      <String, dynamic>{
        'id': 'conf_202',
        'number': 202,
        'confession_title': 'Guess Who',
        'author_handle': '@anonymous',
        'gender_label': 'Male',
        'time_ago': '1h ago',
        'body':
            'Acoustic session on the 1.8K terrace past midnight made everyone forget tomorrow morning.',
        'first_letter_clue': 'S',
        'branch_clue': "ECE '25",
        'guess_count': 8,
        'is_featured': false,
        'guesses': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'g_3',
            'alias': '#Alias09',
            'guess_text': 'Guitarist from 4th floor wing C?',
            'time_ago': '35m ago',
          },
        ],
      },
    ];

    remindedEventIds = <String>{};
    events = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'ev_1',
        'organizer': 'Center for Innovation & Incubation',
        'is_verified_organizer': true,
        'is_official': true,
        'category_tag': 'Hackathon',
        'status_label': 'Registrations Open',
        'event_status': 'upcoming',
        'is_updated': true,
        'countdown_label': 'Starts in 2d 14h',
        'date_label': 'Sat, 14 Nov',
        'title': 'Annual Campus Hackathon 2026',
        'venue_time_line': 'Innovation Garage · 9:00 AM IST',
        'subtitle': '36-hour campus build sprint with hardware & AI tracks.',
        'pinned_notice': 'Hackathon 2026: venue room expanded to Garage Hall B.',
        'release_note':
            'Due to record student registrations, we are opening Garage Hall B alongside the main arena so every shortlisted team has dedicated lab benches and power strips. Check-in starts at 8:15 AM.',
        'release_note_age': '18m ago',
        'venue_note': 'Near Central Library, NITW Campus',
        'walk_note': '4 min walk from 1.8K Hostel',
        'attendee_count': 312,
        'attendee_verb': 'confirmed',
        'cover_image_url': 'https://cdn.example.invalid/hackathon_2026.jpg',
        'active_thread_count': 42,
        'updates': <Map<String, dynamic>>[
          <String, dynamic>{
            'tag': 'Updated',
            'field_label': 'Venue expanded',
            'old_value': 'Main Auditorium',
            'new_value': 'Innovation Garage Hall B',
            'message': 'Venue expanded to Innovation Garage Hall B',
            'timestamp': 'Today · 6:42 PM',
          },
          <String, dynamic>{
            'tag': 'Rescheduled',
            'field_label': 'Opening keynote',
            'old_value': '8:30 AM',
            'new_value': '9:00 AM',
            'message': 'Opening keynote shifted from 8:30 AM to 9:00 AM',
            'timestamp': 'Yesterday · 4:15 PM',
          },
          <String, dynamic>{
            'tag': 'New',
            'message':
                'Announcement published with 350 free student passes and hardware kits.',
            'timestamp': '10 Nov · 11:00 AM',
          },
        ],
        'schedule': <Map<String, dynamic>>[
          <String, dynamic>{
            'time': '8:15 AM',
            'title': 'Check-in & Hardware Kit Pickup',
            'speaker': 'Innovation Garage Crew',
          },
          <String, dynamic>{
            'time': '9:00 AM',
            'title': 'Opening Keynote & Problem Tracks',
            'speaker': 'Dr. R. Subramanian · Dean R&D',
          },
          <String, dynamic>{
            'time': '11:30 AM',
            'title': 'Mentor Office Hours & Build Sprint',
            'speaker': 'NITW Alumni Engineering Panel',
          },
        ],
        'thread_messages': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'tm_1',
            'handle': 'CrimsonOwl',
            'time_ago': '14m',
            'body':
                'Anyone looking for a frontend or hardware teammate for the AI track?',
            'replies': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'tm_1_r1',
                'handle': 'VelvetPanda',
                'time_ago': '9m',
                'body':
                    'DM me! We have 2 systems folks and need someone comfortable with ESP32.',
              },
            ],
          },
          <String, dynamic>{
            'id': 'tm_2',
            'handle': 'CobaltFox',
            'time_ago': '4m',
            'body': 'Anyone heading from 1.8K Hostel around 8:00 AM?',
          },
        ],
      },
      <String, dynamic>{
        'id': 'ev_2',
        'organizer': 'Placement Cell',
        'is_verified_organizer': true,
        'is_official': true,
        'category_tag': 'Career AMA',
        'status_label': 'Live Now',
        'event_status': 'live',
        'date_label': 'Sun, 15 Nov',
        'title': 'Summer Internship AMA with 2022 Alumni',
        'venue_time_line': 'ALC Seminar Hall · 5:30 PM IST',
        'subtitle': 'Pre-placement resume walkthroughs & interview prep.',
        'release_note':
            'Live resume teardowns and mock bar-raiser Q&A with 2022 batch alumni across software, quant, and hardware roles. Bring a printed or tablet copy of your resume.',
        'release_note_age': '12m ago',
        'venue_note': 'Dr. BR Ambedkar Learning Centre, Floor 2',
        'walk_note': '3 min walk from Main Quad',
        'attendee_count': 188,
        'attendee_verb': 'going',
        'headshot_url': 'https://cdn.example.invalid/alumni_headshot.jpg',
        'active_thread_count': 28,
        'updates': <Map<String, dynamic>>[
          <String, dynamic>{
            'tag': 'New',
            'message': 'Live Q&A slido link shared inside the hall.',
            'timestamp': 'Today · 5:15 PM',
          },
        ],
        'schedule': <Map<String, dynamic>>[
          <String, dynamic>{
            'time': '5:30 PM',
            'title': 'Fireside: Standing Out in OA & Interviews',
            'speaker': 'Ananya Rao · NITW \'22',
          },
          <String, dynamic>{
            'time': '6:15 PM',
            'title': 'Live Resume Critique Round',
            'speaker': 'Placement Cell Mentors',
          },
        ],
        'thread_messages': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'tm_3',
            'handle': 'AmberHawk',
            'time_ago': '6m',
            'body': 'Front rows are still open near the left aisle if you hurry.',
          },
        ],
      },
      <String, dynamic>{
        'id': 'ev_3',
        'organizer': 'Robotics Club NITW',
        'is_verified_organizer': true,
        'is_official': false,
        'category_tag': 'Technical',
        'status_label': 'Completed',
        'event_status': 'completed',
        'date_label': 'Wed, 11 Nov',
        'title': 'Autonomous Rover Field Trials',
        'venue_time_line': 'Robotics Arena · 10:30 AM IST',
        'subtitle': 'Obstacle navigation benchmark and telemetry showcase.',
        'release_note':
            'Thank you to all 14 teams who completed the outdoor terrain benchmark. Final leaderboard and sensor logs have been archived with the club mentors.',
        'release_note_age': '3d ago',
        'venue_note': 'Outdoor Robotics Test Track',
        'walk_note': '6 min walk from Mechanical Block',
        'attendee_count': 96,
        'attendee_verb': 'attended',
        'active_thread_count': 11,
      },
    ];

    savedOpportunityIds = <String>{};
    opportunities = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'opp_1',
        'organization': 'Systems Lab NITW',
        'role_title': 'Summer Undergraduate Research Fellowship',
        'type_badge': 'Research',
        'deadline': 'Closes in 2 days',
        'days_remaining': 2,
        'closing_countdown': '2d 6h',
        'closing_progress': 0.74,
        'stipend_or_perk': '₹25,000/mo + LOR',
        'stipend_amount': '₹25,000',
        'stipend_unit': '/ month',
        'duration_location': '6 months · On-campus Lab · LOR included',
        'eligibility': 'Pre-final & final year CSE/ECE',
        'eligibility_tags': <String>['Pre-final year', 'CSE, ECE', 'CGPA 7.5+'],
        'description':
            'Work directly with Systems Lab faculty on low-latency distributed storage, edge inference, and kernel profiling. Includes publication mentorship and LOR.',
        'is_verified': true,
      },
      <String, dynamic>{
        'id': 'opp_2',
        'organization': 'Alumni Ventures Fund',
        'role_title': 'Product Engineering Fellow',
        'type_badge': 'Internship',
        'deadline': 'Closes in 5 days',
        'days_remaining': 5,
        'stipend_or_perk': '₹40,000/mo',
        'stipend_amount': '₹40,000',
        'stipend_unit': '/ month',
        'duration_location': '3 months · On-site / Hybrid',
        'eligibility': 'All B.Tech / M.Tech branches',
        'eligibility_tags': <String>['B.Tech & M.Tech', 'All branches', 'Portfolio'],
        'description':
            'Partner with early-stage alumni founders to ship production web and mobile features across fintech and developer-tool startups.',
        'is_verified': true,
      },
      <String, dynamic>{
        'id': 'opp_3',
        'organization': 'Innovation Lab',
        'role_title': 'Campus Hardware & Robotics Prototyping Grant',
        'type_badge': 'Grant',
        'deadline': 'Closes in 12 days',
        'days_remaining': 12,
        'stipend_or_perk': 'Up to ₹75,000 per team',
        'stipend_prefix': 'Up to',
        'stipend_amount': '₹75,000',
        'stipend_unit': 'per team',
        'duration_location': 'Spring Cohort · On-campus',
        'eligibility': 'All branches · Open team (2–5)',
        'eligibility_tags': <String>['All branches', 'Open team (2–5)'],
        'description':
            'Non-dilutive prototyping grant covering PCBs, sensors, actuators, and compute credits for student-led hardware teams.',
        'is_verified': true,
      },
    ];

    alumniQuestions = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'aq_1',
        'asker_handle': '@quiet_coder',
        'target_mentor': 'Priya Nair · SDE-2',
        'topic': 'Systems & Rust',
        'question':
            'How useful are distributed systems side projects vs pure DSA for summer internships?',
        'answer_preview':
            'A solid Rust/Go systems project gives you concrete stories during bar-raiser rounds.',
        'answers_count': 4,
        'time_ago': '2h ago',
      },
    ];

    sentLikeProfileIds = <String>{};
    hiddenProfileIds = <String>{};
    reportedProfileIds = <String>{};
    connectRequests = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'req_1',
        'requested_at_label': '12m ago',
        'profile': <String, dynamic>{
          'id': 'p4',
          'emoji': '🎧',
          'handle': '@midnight_synth',
          'gender_label': 'Female',
          'gender_symbol': '♀',
          'verification_label': "Verified NITW · ECE '26",
          'prompts': <Map<String, dynamic>>[
            <String, dynamic>{
              'label': 'Weekend Ritual',
              'answer': 'Lo-fi beats & late-night chai runs near 1.8K',
              'icon': 'music',
              'tone': 'blue',
            },
          ],
          'vibe_tags': <String>['Music', 'Night Owl', 'Coffee Walk'],
          'audience_tags': <String>['verifiedStudents', 'movieAndMusic', 'nightOwls'],
        },
      },
      <String, dynamic>{
        'id': 'req_2',
        'requested_at_label': '34m ago',
        'profile': <String, dynamic>{
          'id': 'p5',
          'emoji': '📷',
          'handle': '@golden_hour_lens',
          'gender_label': 'Male',
          'gender_symbol': '♂',
          'verification_label': "Verified NITW · CSE '25",
          'prompts': <Map<String, dynamic>>[
            <String, dynamic>{
              'label': 'Favorite Campus Spot',
              'answer': 'Main quad steps right before sunset',
              'icon': 'explore',
              'tone': 'orange',
            },
          ],
          'vibe_tags': <String>['Photography', 'Indie Film', 'Stargazing'],
          'audience_tags': <String>['verifiedStudents', 'movieAndMusic'],
        },
      },
    ];
    connectProfiles = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'p1',
        'emoji': '☕',
        'handle': '@coffee_at_2am',
        'gender_label': 'Female',
        'gender_symbol': '♀',
        'is_online': true,
        'verification_label': "Verified NITW · CSE '25",
        'prompts': <Map<String, dynamic>>[
          <String, dynamic>{
            'label': 'Currently Watching',
            'answer': 'Dune Part Two & Severance',
            'icon': 'movie',
            'tone': 'blue',
          },
          <String, dynamic>{
            'label': 'Favorite Campus Spot',
            'answer': 'Library terrace right after midnight rain',
            'icon': 'explore',
            'tone': 'orange',
          },
        ],
        'vibe_tags': <String>['Night Owl', 'Movie Buff', 'Ambient Techno'],
        'audience_tags': <String>[
          'verifiedStudents',
          'nightOwls',
          'movieAndMusic',
        ],
      },
      <String, dynamic>{
        'id': 'p2',
        'emoji': '🌿',
        'handle': '@botanics_dept',
        'gender_label': 'Female',
        'gender_symbol': '♀',
        'verification_label': "Verified NITW · Biotech '26",
        'prompts': <Map<String, dynamic>>[
          <String, dynamic>{
            'label': 'Weekend Ritual',
            'answer': 'Sketching campus flora & indie film marathons',
            'icon': 'movie',
            'tone': 'blue',
          },
        ],
        'vibe_tags': <String>['Sketching', 'Indie Film', 'Botany'],
        'audience_tags': <String>[
          'verifiedStudents',
          'stemAndOutdoors',
          'movieAndMusic',
        ],
      },
      <String, dynamic>{
        'id': 'p3',
        'emoji': '🔭',
        'handle': '@zero_gravity',
        'gender_label': 'Male',
        'gender_symbol': '♂',
        'verification_label': "Verified NITW · Physics '25",
        'prompts': <Map<String, dynamic>>[
          <String, dynamic>{
            'label': 'Late Night Debate',
            'answer': 'Astrophotography vs building telescope mounts',
            'icon': 'night',
            'tone': 'orange',
          },
        ],
        'vibe_tags': <String>['Stargazing', 'Robotics', 'Night Owl'],
        'audience_tags': <String>[
          'verifiedStudents',
          'stemAndOutdoors',
          'nightOwls',
        ],
      },
    ];

    sparks = <Map<String, dynamic>>[
      <String, dynamic>{
        'profile_id': 'p1',
        'handle': '@coffee_at_2am',
        'initials': 'CA',
        'emoji': '☕',
        'gender_label': 'Female',
        'gender_symbol': '♀',
        'is_online': true,
        'ring_colors': <String>['#2563EB', '#60A5FA'],
        'conversation_id': '1',
      },
    ];

    conversations = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': '1',
        'peer_id': 'p1',
        'handle': '@coffee_at_2am',
        'initials': 'CA',
        'emoji': '☕',
        'gender_label': 'Female',
        'gender_symbol': '♀',
        'is_online': true,
        'is_verified': true,
        'is_encrypted': true,
        'time_ago': '2m ago',
        'unread_count': 1,
        'is_read_receipt_shown': false,
        'is_muted': false,
        'reveal_status': 'anonymous',
        'messages': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'm_1',
            'sender_label': '@coffee_at_2am',
            'is_outbound': false,
            'text': 'Hey! Saw you also obsess over Dune and library marathons.',
            'timestamp_label': '23:41',
          },
          <String, dynamic>{
            'id': 'm_2',
            'sender_label': 'You',
            'is_outbound': true,
            'text': 'Yeah! The IMAX sound design was unforgettable.',
            'timestamp_label': '23:42',
          },
        ],
      },
      <String, dynamic>{
        'id': '2',
        'peer_id': 'p2',
        'handle': '@botanics_dept',
        'initials': 'BD',
        'emoji': '🌿',
        'gender_label': 'Female',
        'gender_symbol': '♀',
        'is_online': false,
        'is_verified': true,
        'is_encrypted': true,
        'time_ago': '19m ago',
        'unread_count': 0,
        'is_read_receipt_shown': false,
        'is_muted': false,
        'reveal_status': 'anonymous',
        'messages': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'm_21',
            'sender_label': '@botanics_dept',
            'is_outbound': false,
            'text': 'Bringing cold brew to the greenhouse walk?',
            'timestamp_label': '22:15',
          },
        ],
      },
      <String, dynamic>{
        'id': '3',
        'peer_id': 'p3',
        'handle': '@night_owl_404',
        'initials': 'NO',
        'emoji': '🦉',
        'gender_label': 'Male',
        'gender_symbol': '♂',
        'is_online': false,
        'is_verified': true,
        'is_encrypted': true,
        'time_ago': '45m ago',
        'unread_count': 0,
        'is_read_receipt_shown': false,
        'is_muted': false,
        'reveal_status': 'peerRequested',
        'messages': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'm_31',
            'sender_label': '@night_owl_404',
            'is_outbound': false,
            'text': 'See you before the morning lecture!',
            'timestamp_label': '21:30',
          },
        ],
      },
      <String, dynamic>{
        'id': '4',
        'peer_id': 'p4_vinyl',
        'handle': '@campus_vinyl',
        'initials': 'CV',
        'emoji': '🎧',
        'gender_label': 'Male',
        'gender_symbol': '♂',
        'is_online': false,
        'is_verified': true,
        'is_encrypted': true,
        'time_ago': '1h ago',
        'unread_count': 0,
        'is_read_receipt_shown': true,
        'is_muted': false,
        'reveal_status': 'mutuallyRevealed',
        'revealed_identity': <String, dynamic>{
          'real_name': 'Kabir V.',
          'branch': "EEE '25",
        },
        'messages': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'm_41',
            'sender_label': '@campus_vinyl',
            'is_outbound': false,
            'text': 'Catching the SAC acoustic set tonight!',
            'timestamp_label': '20:10',
          },
        ],
      },
    ];
  }

  bool _hasConfiguredDeck() {
    final deck = userJson['deck'] as Map<String, dynamic>?;
    if (deck == null) return false;
    final deckId = (deck['active_deck_id'] as String? ?? '').trim();
    final answer = (deck['lead_prompt_answer'] as String? ?? '').trim();
    final chips = deck['vibe_chips'] as List<dynamic>? ?? const <dynamic>[];
    return deckId.isNotEmpty || answer.isNotEmpty || chips.isNotEmpty;
  }

  Map<String, dynamic> _buildThreadStub(
    String id,
    String handle,
    String title,
  ) {
    return <String, dynamic>{
      'id': id,
      'author_handle': handle,
      'author_meta': '1h ago',
      'title': title,
      'body': 'Live campus thread discussion #$id.',
      'tags': <String>['#Campus'],
      'score': 21,
      'user_vote': 'none',
      'total_responses': 1,
      'is_bookmarked': false,
      'is_muted': false,
      'is_hidden': false,
      'is_reported': false,
      'comments': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'c_${id}_1',
          'author_handle': '@library_ghost',
          'is_op': false,
          'body': 'See everyone near the main gate!',
          'score': 4,
          'is_upvoted': false,
          'time_ago': '20m ago',
          'age_minutes': 20,
          'replies': <Map<String, dynamic>>[],
        },
      ],
    };
  }

  Map<String, dynamic> _parseBody(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is String && data.isNotEmpty) {
      final decoded = jsonDecode(data);
      if (decoded is Map<String, dynamic>) return decoded;
    }
    return <String, dynamic>{};
  }

  ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> payload) {
    return ResponseBody.fromString(
      jsonEncode(payload),
      statusCode,
      headers: const <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final uri = options.uri;
    var path = uri.path;
    const prefix = '/api/v1';
    if (path.startsWith(prefix)) {
      path = path.substring(prefix.length);
    }
    if (path.isEmpty) path = '/';

    final method = options.method.toUpperCase();
    final body = _parseBody(options.data);
    final query = uri.queryParameters;

    // Handle direct presigned PUT uploads in demo mode.
    if (method == 'PUT' && path.startsWith('/upload/')) {
      return ResponseBody.fromString('', 200);
    }

    // 1. Auth & Session
    if (method == 'POST' && path == '/auth/google/start') {
      return _jsonResponse(200, <String, dynamic>{
        'auth_url': 'https://accounts.google.com/o/oauth2/v2/auth',
        'session_id': 'sess_1',
      });
    }
    if (method == 'GET' && path.startsWith('/auth/session/')) {
      return _jsonResponse(200, <String, dynamic>{
        'status': 'completed',
        'access_token': 'demo-access-token',
        'refresh_token': 'demo-refresh-token',
        'expires_in': 3600,
        'onboarded': onboarded,
        'verified_profile': verifiedProfileJson,
        'user': userJson,
      });
    }
    if (method == 'GET' && path == '/auth/me') {
      final hasBearer =
          (options.headers['Authorization'] as String?)?.isNotEmpty == true;
      final isAllowed = authenticated || (acceptAnyBearerToken && hasBearer);
      if (!isAllowed) {
        return _jsonResponse(401, const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'UNAUTHORIZED',
            'message': 'Session expired.',
          },
        });
      }
      if (!authenticated && acceptAnyBearerToken && hasBearer) {
        authenticated = true;
        onboarded = true;
      }
      final unread = conversations.fold<int>(
        0,
        (sum, c) => sum + ((c['unread_count'] as num?)?.toInt() ?? 0),
      );
      return _jsonResponse(200, <String, dynamic>{
        'user': userJson,
        'verified_profile': verifiedProfileJson,
        'onboarded': onboarded,
        'unread_connect_count': unread,
      });
    }
    if (method == 'POST' && path == '/auth/refresh') {
      return _jsonResponse(200, const <String, dynamic>{
        'access_token': 'demo-access-refreshed',
        'refresh_token': 'demo-refresh-refreshed',
      });
    }
    if (method == 'POST' && path == '/auth/logout') {
      authenticated = false;
      onboarded = false;
      return _jsonResponse(200, const <String, dynamic>{'ok': true});
    }
    if (method == 'POST' && path == '/auth/alumni/verify') {
      verifiedProfileJson = <String, dynamic>{
        ...verifiedProfileJson,
        'mode': 'alumni',
        'domain_label': "Verified Alumni · Class of '22",
      };
      return _jsonResponse(200, <String, dynamic>{
        'verified_profile': verifiedProfileJson,
      });
    }

    // 2. Handles & Onboarding & Profile
    if (method == 'GET' && path == '/users/handles/check') {
      final raw = (query['handle'] ?? '').trim().toLowerCase();
      const reserved = <String>{'admin', 'nitw_official', 'trashly_mod'};
      final availability = raw.length < 3
          ? 'tooShort'
          : (reserved.contains(raw) ? 'taken' : 'available');
      return _jsonResponse(200, <String, dynamic>{
        'availability': availability,
        'handle': query['handle'] ?? '',
      });
    }
    if (method == 'GET' && path == '/users/handles/suggestions') {
      return _jsonResponse(200, <String, dynamic>{
        'handles': quickPickSuggestions,
      });
    }
    if (method == 'POST' && path == '/users/onboarding') {
      final handle = (body['handle'] as String? ?? 'campus_owl_26').trim();
      userJson = <String, dynamic>{...userJson, 'handle': handle};
      authenticated = true;
      onboarded = true;
      return _jsonResponse(200, <String, dynamic>{'user': userJson});
    }
    if (method == 'GET' && path == '/users/me') {
      return _jsonResponse(200, userJson);
    }
    if (method == 'PATCH' && path == '/users/me') {
      userJson = <String, dynamic>{
        ...userJson,
        if (body.containsKey('bio')) 'bio': body['bio'],
        if (body.containsKey('avatar_emoji'))
          'avatar_emoji': body['avatar_emoji'],
      };
      return _jsonResponse(200, userJson);
    }
    if (method == 'PATCH' && path == '/users/me/handle') {
      final handle = (body['handle'] as String? ?? '').trim();
      const reserved = <String>{'admin', 'nitw_official', 'trashly_mod'};
      if (reserved.contains(handle.toLowerCase())) {
        return _jsonResponse(409, const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'HANDLE_TAKEN',
            'message': 'That handle is already taken.',
            'field': 'handle',
          },
        });
      }
      userJson = <String, dynamic>{...userJson, 'handle': handle};
      return _jsonResponse(200, <String, dynamic>{
        'handle': handle,
        'user': userJson,
      });
    }
    if ((method == 'PUT' || method == 'PATCH') && path == '/users/me/deck') {
      userJson['deck'] = <String, dynamic>{
        ...(userJson['deck'] as Map<String, dynamic>),
        ...body,
      };
      return _jsonResponse(200, userJson);
    }
    if (method == 'PATCH' && path == '/users/me/about') {
      userJson['about_me'] = <String, dynamic>{
        ...(userJson['about_me'] as Map<String, dynamic>),
        ...body,
      };
      return _jsonResponse(200, userJson);
    }
    if (method == 'PATCH' && path == '/users/me/privacy') {
      userJson['privacy'] = <String, dynamic>{
        ...(userJson['privacy'] as Map<String, dynamic>),
        ...body,
      };
      return _jsonResponse(200, userJson);
    }
    if (method == 'PATCH' && path == '/users/me/notifications') {
      userJson['notifications'] = <String, dynamic>{
        ...(userJson['notifications'] as Map<String, dynamic>),
        ...body,
      };
      return _jsonResponse(200, userJson);
    }
    if ((method == 'PATCH' || method == 'POST') &&
        (path == '/users/me/password' ||
            path == '/users/me/devices' ||
            path == '/support/feedback')) {
      return _jsonResponse(200, const <String, dynamic>{'ok': true});
    }
    if (method == 'DELETE' && path == '/users/me') {
      authenticated = false;
      onboarded = false;
      return _jsonResponse(200, const <String, dynamic>{'ok': true});
    }
    if (method == 'GET' && path == '/users/me/activity') {
      final filter = (query['filter'] ?? 'all').toLowerCase();
      final filtered = myActivityItems.where((item) {
        if (filter == 'post' || filter == 'posts') {
          return item['kind'] == 'post';
        }
        if (filter == 'confession' || filter == 'confessions') {
          return item['kind'] == 'confession';
        }
        return true;
      }).toList();
      final postsCount =
          myActivityItems.where((item) => item['kind'] == 'post').length;
      final confessionsCount =
          myActivityItems.where((item) => item['kind'] == 'confession').length;
      return _jsonResponse(200, <String, dynamic>{
        'items': filtered,
        'posts_count': postsCount,
        'confessions_count': confessionsCount,
      });
    }
    if (method == 'GET' && path == '/users/me/recent-searches') {
      return _jsonResponse(200, <String, dynamic>{'terms': recentSearches});
    }
    if (method == 'DELETE' && path == '/users/me/recent-searches') {
      final term = query['term'];
      if (term == null || term.isEmpty) {
        recentSearches.clear();
      } else {
        recentSearches.remove(term);
      }
      return _jsonResponse(200, <String, dynamic>{'terms': recentSearches});
    }

    // 3. Feed & Search
    if (method == 'GET' && path == '/feed') {
      final filter = query['filter'] ?? 'all';
      var list = List<Map<String, dynamic>>.from(posts);
      if (filter == 'confessions') {
        list = list
            .where((p) => p['kind'] == 'guess_who' || p['kind'] == 'guessWho')
            .toList();
      } else if (filter == 'whisper') {
        list = list
            .where((p) =>
                p['kind'] == 'whisper_audio' || p['kind'] == 'whisperAudio')
            .toList();
      } else if (filter == 'polls') {
        list = list.where((p) {
          final kind = p['kind'] as String? ?? '';
          final tags = (p['tags'] as List<dynamic>? ?? const <dynamic>[])
              .map((t) => t.toString().toLowerCase());
          return p['poll'] != null ||
              kind == 'polls' ||
              kind == 'poll' ||
              tags.contains('#polls') ||
              tags.contains('#poll');
        }).toList();
      }
      return _jsonResponse(200, <String, dynamic>{
        'items': list,
        'next_cursor': null,
        'trending_headline': 'Live Campus Chatter',
      });
    }
    if (method == 'GET' && path == '/feed/search') {
      final q = (query['q'] ?? '').trim().toLowerCase();
      final items = q.isEmpty
          ? <Map<String, dynamic>>[]
          : posts.where((p) {
              final title = (p['title'] as String? ?? '').toLowerCase();
              final bodyText = (p['body'] as String? ?? '').toLowerCase();
              final handle = (p['author_handle'] as String? ?? '').toLowerCase();
              final tags = (p['tags'] as List<dynamic>? ?? const <dynamic>[])
                  .map((e) => e.toString().toLowerCase())
                  .join(' ');
              return title.contains(q) ||
                  bodyText.contains(q) ||
                  handle.contains(q) ||
                  tags.contains(q);
            }).toList();
      return _jsonResponse(200, <String, dynamic>{
        'items': items,
        'next_cursor': null,
      });
    }
    if (method == 'GET' && path == '/search/discovery') {
      return _jsonResponse(200, const <String, dynamic>{
        'trending_topics': <Map<String, dynamic>>[
          <String, dynamic>{
            'rank': '01',
            'hashtag': '#SpringSpree26',
            'summary': 'Lineup & passes chatter',
            'is_hot': true,
            'post_count': 84,
          },
          <String, dynamic>{
            'rank': '02',
            'hashtag': '#HostelCanteen',
            'summary': 'Midnight chai & dosa updates',
            'is_hot': true,
            'post_count': 61,
          },
          <String, dynamic>{
            'rank': '03',
            'hashtag': '#Interstellar',
            'summary': 'Friday cab share threads',
            'is_hot': false,
            'post_count': 33,
          },
        ],
        'visual_whispers': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'vw_1',
            'title': 'Night Canteen Coffee',
            'subtitle': '4th floor balcony',
            'target_thread_id': '1',
          },
          <String, dynamic>{
            'id': 'vw_2',
            'title': 'Innovation Garage',
            'subtitle': 'Late-night sprint',
            'target_thread_id': '3',
          },
        ],
        'channels': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'ch_1',
            'emoji': '🕒',
            'title': 'All Campus',
            'subtitle': 'Latest timeline posts & confessions',
            'target_filter': 'all',
          },
          <String, dynamic>{
            'id': 'ch_2',
            'emoji': '🕵️',
            'title': 'Guess Who',
            'subtitle': 'Anonymous clues',
            'target_filter': 'confessions',
          },
          <String, dynamic>{
            'id': 'ch_3',
            'emoji': '🎬',
            'title': 'Film Club',
            'subtitle': 'Screenings & cab shares',
            'target_filter': 'polls',
          },
          <String, dynamic>{
            'id': 'ch_4',
            'emoji': '🎙️',
            'title': 'Whisper Audio',
            'subtitle': 'Scrambled voice drops',
            'target_filter': 'whisper',
          },
        ],
        'all_tags': <String>[
          '#SpringSpree26',
          '#FoodDebate',
          '#HostelCanteen',
          '#Movies',
          '#Confessions',
          '#Whisper',
        ],
      });
    }
    if (method == 'POST' && path == '/posts') {
      final newId = '${++_idSeq}';
      final rawPoll = body['poll'] as Map<String, dynamic>?;
      final rawPollOptions =
          rawPoll?['options'] as List<dynamic>? ?? const <dynamic>[];
      final createdPoll = rawPollOptions.length >= 2
          ? <String, dynamic>{
              'id': 'poll_$newId',
              'question': rawPoll?['question'],
              'allow_multiple': rawPoll?['allow_multiple'] == true,
              'options': <Map<String, dynamic>>[
                for (var i = 0; i < rawPollOptions.length; i++)
                  <String, dynamic>{
                    'id': 'opt_${newId}_$i',
                    'text': rawPollOptions[i].toString(),
                    'votes': 0,
                  },
              ],
              'user_voted_option_id': null,
              'user_voted_option_ids': <String>[],
            }
          : null;
      final created = <String, dynamic>{
        'id': newId,
        'kind': body['kind'] ?? 'standard',
        'author_handle': body['is_anon'] == true
            ? '@anonymous'
            : '@${userJson['handle']}',
        'author_avatar_emoji':
            body['is_anon'] == true ? null : userJson['avatar_emoji'],
        'gender_label': body['is_anon'] == true ? 'Anonymous' : 'Female',
        'time_ago': 'Just now',
        'title': body['title'] ?? '',
        'body': body['body'] ?? '',
        'score': 1,
        'user_vote': 'up',
        'comment_count': 0,
        'is_bookmarked': false,
        'image_urls': <String>[],
        'audience': body['audience'],
        'is_anon': body['is_anon'] ?? false,
        'audio_media_id': body['audio_media_id'],
        'voice_mask': body['voice_mask'],
        'audio_duration_label': body['audio_media_id'] != null ? '0:02' : null,
        'waveform_bars': body['audio_media_id'] != null
            ? <double>[0.4, 0.7, 0.5, 0.8]
            : <double>[],
        'tags': body['tags'] ?? <String>[],
        'poll': ?createdPoll,
      };
      posts.insert(0, created);
      threadsById[newId] = <String, dynamic>{
        ...created,
        'author_meta': '${created['gender_label']} · Just now',
        'total_responses': 0,
        'is_muted': false,
        'is_hidden': false,
        'is_reported': false,
        'comments': <Map<String, dynamic>>[],
      };
      myActivityItems.insert(0, <String, dynamic>{
        'id': newId,
        'kind': 'post',
        'category_label': 'Post · Campus',
        'time_ago': 'Just now',
        'title': created['title'],
        'body': created['body'],
        'score': 1,
        'replies_count': 0,
        'target_thread_id': newId,
      });
      userJson = <String, dynamic>{
        ...userJson,
        'posts_count':
            myActivityItems.where((item) => item['kind'] == 'post').length,
      };
      return _jsonResponse(201, created);
    }

    final postVoteMatch = RegExp(r'^/posts/([^/]+)/vote$').firstMatch(path);
    if (method == 'POST' && postVoteMatch != null) {
      final id = postVoteMatch.group(1)!;
      final dir = body['direction'] as String? ?? 'none';
      int? updatedScore;
      for (final p in posts) {
        if (p['id'] == id) {
          final prev = p['user_vote'] as String? ?? 'none';
          var score = (p['score'] as num).toInt();
          if (prev == 'up') score -= 1;
          if (prev == 'down') score += 1;
          if (dir == 'up') score += 1;
          if (dir == 'down') score -= 1;
          p['score'] = score;
          p['user_vote'] = dir;
          updatedScore = score;
        }
      }
      final thread = threadsById[id];
      if (thread != null) {
        if (updatedScore == null) {
          final prev = thread['user_vote'] as String? ?? 'none';
          var score = (thread['score'] as num).toInt();
          if (prev == 'up') score -= 1;
          if (prev == 'down') score += 1;
          if (dir == 'up') score += 1;
          if (dir == 'down') score -= 1;
          updatedScore = score;
        }
        thread['score'] = updatedScore;
        thread['user_vote'] = dir;
      }
      if (updatedScore != null) {
        return _jsonResponse(200, <String, dynamic>{
          'score': updatedScore,
          'user_vote': dir,
        });
      }
      return _jsonResponse(
          200, <String, dynamic>{'score': 1, 'user_vote': dir});
    }

    final postBookmarkMatch =
        RegExp(r'^/posts/([^/]+)/bookmark$').firstMatch(path);
    if (postBookmarkMatch != null) {
      final id = postBookmarkMatch.group(1)!;
      final isBookmarked = method == 'POST';
      for (final p in posts) {
        if (p['id'] == id) p['is_bookmarked'] = isBookmarked;
      }
      final thread = threadsById[id];
      if (thread != null) {
        thread['is_bookmarked'] = isBookmarked;
      }
      return _jsonResponse(
          200, <String, dynamic>{'is_bookmarked': isBookmarked});
    }

    final postPollMatch =
        RegExp(r'^/posts/([^/]+)/poll/vote$').firstMatch(path);
    if (method == 'POST' && postPollMatch != null) {
      final id = postPollMatch.group(1)!;
      final hasOptionIds = body.containsKey('option_ids');
      final rawOptionIds = body['option_ids'] as List<dynamic>?;
      final singleOptionId = body['option_id'] as String?;
      final requestedIds = hasOptionIds
          ? (rawOptionIds ?? const <dynamic>[])
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList(growable: false)
          : (singleOptionId != null && singleOptionId.trim().isNotEmpty
              ? <String>[singleOptionId.trim()]
              : <String>[]);

      Map<String, dynamic>? updatedPoll;
      void applyVote(Map<String, dynamic> poll) {
        final allowMultiple = poll['allow_multiple'] == true;
        final nextIds = allowMultiple
            ? requestedIds
            : (requestedIds.isNotEmpty
                ? <String>[requestedIds.first]
                : <String>[]);
        final prevRaw = poll['user_voted_option_ids'] as List<dynamic>?;
        final prevSingle = poll['user_voted_option_id'] as String?;
        final prevIds = (prevRaw != null && prevRaw.isNotEmpty)
            ? prevRaw.map((e) => e.toString()).toSet()
            : (prevSingle != null && prevSingle.isNotEmpty
                ? <String>{prevSingle}
                : <String>{});
        final nextSet = nextIds.toSet();
        final opts = poll['options'] as List<Map<String, dynamic>>;
        for (final opt in opts) {
          final optId = opt['id'] as String;
          final wasSelected = prevIds.contains(optId);
          final isSelected = nextSet.contains(optId);
          if (wasSelected && !isSelected && (opt['votes'] as int) > 0) {
            opt['votes'] = (opt['votes'] as int) - 1;
          } else if (!wasSelected && isSelected) {
            opt['votes'] = (opt['votes'] as int) + 1;
          }
        }
        poll['user_voted_option_id'] = nextIds.isNotEmpty ? nextIds.first : null;
        poll['user_voted_option_ids'] = nextIds;
      }

      for (final p in posts) {
        if (p['id'] == id && p['poll'] is Map<String, dynamic>) {
          final poll = p['poll'] as Map<String, dynamic>;
          applyVote(poll);
          updatedPoll = poll;
        }
      }
      final thread = threadsById[id];
      if (thread != null && thread['poll'] is Map<String, dynamic>) {
        final threadPoll = thread['poll'] as Map<String, dynamic>;
        if (!identical(threadPoll, updatedPoll)) {
          applyVote(threadPoll);
        }
        updatedPoll ??= threadPoll;
      }
      if (updatedPoll != null) {
        return _jsonResponse(200, <String, dynamic>{'poll': updatedPoll});
      }
      return _jsonResponse(200, const <String, dynamic>{});
    }

    final postDeleteMatch = RegExp(r'^/posts/([^/]+)$').firstMatch(path);
    if (method == 'DELETE' && postDeleteMatch != null) {
      final id = postDeleteMatch.group(1)!;
      posts.removeWhere((p) => p['id'] == id);
      threadsById.remove(id);
      myActivityItems.removeWhere(
        (item) =>
            item['kind'] == 'post' &&
            (item['id'] == id || item['target_thread_id'] == id),
      );
      final updatedCount =
          myActivityItems.where((item) => item['kind'] == 'post').length;
      userJson = <String, dynamic>{
        ...userJson,
        'posts_count': updatedCount,
      };
      return _jsonResponse(200, <String, dynamic>{
        'ok': true,
        'posts_count': updatedCount,
      });
    }

    final postReportMatch =
        RegExp(r'^/posts/([^/]+)/report$').firstMatch(path);
    if (method == 'POST' && postReportMatch != null) {
      return _jsonResponse(200, const <String, dynamic>{'ok': true});
    }

    final postCommentMatch =
        RegExp(r'^/posts/([^/]+)/comments$').firstMatch(path);
    if (method == 'POST' && postCommentMatch != null) {
      final threadId = postCommentMatch.group(1)!;
      final thread = threadsById.putIfAbsent(
        threadId,
        () => _buildThreadStub(threadId, '@campus_owl_26', 'Thread #$threadId'),
      );
      final commentId = 'c_${++_idSeq}';
      final parentId = body['parent_comment_id'] as String?;
      final newComment = <String, dynamic>{
        'id': commentId,
        'author_handle': '@${userJson['handle']}',
        'is_op': false,
        'body': body['body'] ?? '',
        'score': 1,
        'is_upvoted': false,
        'time_ago': 'Just now',
        'age_minutes': 0,
        'replies': <Map<String, dynamic>>[],
      };
      final comments = thread['comments'] as List<Map<String, dynamic>>;
      if (parentId == null || parentId.isEmpty) {
        comments.add(newComment);
      } else {
        bool insertIntoParent(List<Map<String, dynamic>> nodes) {
          for (final node in nodes) {
            if (node['id'] == parentId) {
              final replies =
                  (node['replies'] as List<dynamic>? ?? <Map<String, dynamic>>[])
                      .cast<Map<String, dynamic>>();
              replies.add(newComment);
              node['replies'] = replies;
              return true;
            }
            final childReplies = node['replies'];
            if (childReplies is List<Map<String, dynamic>> &&
                insertIntoParent(childReplies)) {
              return true;
            }
          }
          return false;
        }

        if (!insertIntoParent(comments)) {
          comments.add(newComment);
        }
      }
      thread['total_responses'] =
          ((thread['total_responses'] as num?)?.toInt() ?? 0) + 1;
      for (final p in posts) {
        if (p['id'] == threadId) {
          p['comment_count'] = thread['total_responses'];
        }
      }
      return _jsonResponse(201, <String, dynamic>{
        'comment': newComment,
        'total_responses': thread['total_responses'],
      });
    }

    // 4. Threads
    final threadMatch = RegExp(r'^/threads/([^/]+)$').firstMatch(path);
    if (method == 'GET' && threadMatch != null) {
      final id = threadMatch.group(1)!;
      final thread = threadsById.putIfAbsent(
        id,
        () => _buildThreadStub(id, '@campus_owl_26', 'Campus Thread $id'),
      );
      return _jsonResponse(200, thread);
    }
    final threadActionMatch =
        RegExp(r'^/threads/([^/]+)/(mute|hide|bookmark|report)$')
            .firstMatch(path);
    if (threadActionMatch != null) {
      final id = threadActionMatch.group(1)!;
      final action = threadActionMatch.group(2)!;
      final thread = threadsById.putIfAbsent(
        id,
        () => _buildThreadStub(id, '@campus_owl_26', 'Campus Thread $id'),
      );
      if (action == 'mute') thread['is_muted'] = !(thread['is_muted'] as bool);
      if (action == 'hide') thread['is_hidden'] = method == 'POST';
      if (action == 'bookmark') thread['is_bookmarked'] = method == 'POST';
      if (action == 'report') thread['is_reported'] = true;
      return _jsonResponse(200, thread);
    }
    final commentVoteMatch =
        RegExp(r'^/comments/([^/]+)/vote$').firstMatch(path);
    if (method == 'POST' && commentVoteMatch != null) {
      return _jsonResponse(200, const <String, dynamic>{'ok': true});
    }

    // 5. Confessions
    if (method == 'GET' && path == '/confessions') {
      return _jsonResponse(200, <String, dynamic>{
        'items': confessions,
        'next_cursor': null,
      });
    }
    if (method == 'POST' && path == '/confessions') {
      final nextNum = 206 + _idSeq++;
      final rawTitle = (body['confession_title'] as String? ?? '').trim();
      final resolvedTitle = rawTitle.isEmpty ? 'Guess Who' : rawTitle;
      final created = <String, dynamic>{
        'id': 'conf_$nextNum',
        'number': nextNum,
        'confession_title': resolvedTitle,
        'author_handle': '@anonymous',
        'gender_label': 'Female',
        'time_ago': 'Just now',
        'body': body['body'] ?? '',
        'first_letter_clue': body['first_letter_clue'] ?? '',
        'branch_clue': body['branch_clue'] ?? '',
        'custom_clues': body['custom_clues'],
        'post_without_clues': body['post_without_clues'] ?? false,
        'guess_count': 0,
        'guesses': <Map<String, dynamic>>[],
        'is_featured': false,
      };
      confessions.insert(0, created);
      final linkedFeedPost = <String, dynamic>{
        'id': 'fp_$nextNum',
        'kind': 'guess_who',
        'author_handle': '@anonymous',
        'gender_label': created['gender_label'],
        'time_ago': 'Just now',
        'title': 'Confession #$nextNum · $resolvedTitle',
        'body': created['body'],
        'score': 1,
        'user_vote': 'up',
        'comment_count': 0,
        'is_bookmarked': false,
        'clues': <String>[
          if ((created['first_letter_clue'] as String).isNotEmpty)
            'Starts with ${created['first_letter_clue']}',
          if ((created['branch_clue'] as String).isNotEmpty)
            created['branch_clue'] as String,
        ],
        'guesses_remaining': 0,
        'target_confession_id': created['id'],
        'tags': const <String>['#Confessions', '#GuessWho'],
      };
      posts.insert(0, linkedFeedPost);
      myActivityItems.insert(0, <String, dynamic>{
        'id': created['id'],
        'kind': 'confession',
        'category_label': 'Confession · Guess Who',
        'time_ago': 'Just now',
        'body': created['body'],
        'clues': linkedFeedPost['clues'],
        'guesses_count': 0,
        'status_label': 'Active',
        'target_confession_id': created['id'],
      });
      userJson = <String, dynamic>{
        ...userJson,
        'confessions_count': myActivityItems
            .where((item) => item['kind'] == 'confession')
            .length,
      };
      return _jsonResponse(201, <String, dynamic>{
        'confession': created,
        'feed_post': linkedFeedPost,
      });
    }
    final confDetailMatch =
        RegExp(r'^/confessions/([^/]+)$').firstMatch(path);
    if (method == 'GET' && confDetailMatch != null) {
      final id = confDetailMatch.group(1)!;
      final item = confessions.firstWhere(
        (c) => c['id'] == id,
        orElse: () => confessions.first,
      );
      return _jsonResponse(200, item);
    }
    final confGuessesMatch =
        RegExp(r'^/confessions/([^/]+)/guesses$').firstMatch(path);
    if (confGuessesMatch != null) {
      final id = confGuessesMatch.group(1)!;
      final conf = confessions.firstWhere(
        (c) => c['id'] == id,
        orElse: () => confessions.first,
      );
      if (method == 'GET') {
        return _jsonResponse(200, <String, dynamic>{
          'items': conf['guesses'],
          'guess_count': conf['guess_count'],
          'next_cursor': null,
        });
      }
      if (method == 'POST') {
        final newGuess = <String, dynamic>{
          'id': 'g_${++_idSeq}',
          'alias': '#Alias$_idSeq',
          'guess_text': body['guess_text'] ?? '',
          'time_ago': 'Just now',
        };
        (conf['guesses'] as List<Map<String, dynamic>>).insert(0, newGuess);
        conf['guess_count'] = ((conf['guess_count'] as num?)?.toInt() ?? 0) + 1;
        return _jsonResponse(201, <String, dynamic>{
          'guess': newGuess,
          'guess_count': conf['guess_count'],
        });
      }
    }

    // 6. Official Campus Hub
    if (method == 'GET' && path == '/campus/events') {
      return _jsonResponse(200, <String, dynamic>{
        'items': events,
        'reminded_event_ids': remindedEventIds.toList(),
        'priority_event_ids': <String>['ev_1'],
        'next_cursor': null,
      });
    }
    final reminderMatch =
        RegExp(r'^/campus/events/([^/]+)/reminder$').firstMatch(path);
    if (reminderMatch != null) {
      final id = reminderMatch.group(1)!;
      final reminded = method == 'POST';
      if (reminded) {
        remindedEventIds.add(id);
      } else {
        remindedEventIds.remove(id);
      }
      var count = 0;
      for (final e in events) {
        if (e['id'] == id) {
          count = ((e['attendee_count'] as num).toInt()) + (reminded ? 1 : -1);
          if (count < 0) count = 0;
          e['attendee_count'] = count;
        }
      }
      return _jsonResponse(200, <String, dynamic>{
        'is_reminded': reminded,
        'attendee_count': count,
      });
    }
    if (method == 'GET' && path == '/campus/opportunities') {
      return _jsonResponse(200, <String, dynamic>{
        'items': opportunities,
        'saved_opportunity_ids': savedOpportunityIds.toList(),
      });
    }
    final oppSaveMatch =
        RegExp(r'^/campus/opportunities/([^/]+)/save$').firstMatch(path);
    if (oppSaveMatch != null) {
      final id = oppSaveMatch.group(1)!;
      final saved = method == 'POST';
      if (saved) {
        savedOpportunityIds.add(id);
      } else {
        savedOpportunityIds.remove(id);
      }
      return _jsonResponse(200, <String, dynamic>{'is_saved': saved});
    }
    if (method == 'GET' && path == '/campus/alumni/questions') {
      return _jsonResponse(200, <String, dynamic>{
        'items': alumniQuestions,
      });
    }
    if (method == 'POST' && path == '/campus/alumni/questions') {
      final created = <String, dynamic>{
        'id': 'aq_${++_idSeq}',
        'asker_handle': '@${userJson['handle']}',
        'target_mentor': body['target_mentor'] ?? 'NITW Alumni Panel',
        'topic': body['topic'] ?? 'General',
        'question': body['question'] ?? '',
        'answers_count': 0,
        'time_ago': 'Just now',
      };
      alumniQuestions.insert(0, created);
      return _jsonResponse(201, created);
    }
    if (method == 'GET' && path == '/campus/alumni/wishlist') {
      return _jsonResponse(200, <String, dynamic>{
        'is_on_wishlist': isOnAlumniWishlist,
      });
    }
    if (method == 'POST' && path == '/campus/alumni/wishlist') {
      isOnAlumniWishlist = true;
      return _jsonResponse(201, const <String, dynamic>{
        'ok': true,
        'is_on_wishlist': true,
      });
    }

    // 7. Campus Connect
    if (method == 'GET' && path == '/connect/deck-presets') {
      return _jsonResponse(200, <String, dynamic>{
        'presets': deckPresets,
        'prompt_options': <String>[
          'Currently Watching',
          'Favorite Campus Spot',
          'Weekend Ritual',
          'Late Night Debate',
        ],
        'vibe_pool': <String>[
          'Night Owl',
          'Movie Buff',
          'Coffee Walk',
          'Ambient Techno',
          'Robotics',
        ],
        'interest_pool': <String>[
          'Indie Cinema',
          'Filter Coffee',
          'Hackathons',
          'Stargazing',
          'Chess',
        ],
      });
    }
    if (method == 'GET' && path == '/connect/deck') {
      if (!_hasConfiguredDeck()) {
        return _jsonResponse(403, const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'DECK_REQUIRED',
            'message': 'Create your Match Deck before viewing other profiles.',
          },
        });
      }
      final filter = query['filter'];
      final list = connectProfiles.where((p) {
        if (reportedProfileIds.contains(p['id'])) return false;
        if (hiddenProfileIds.contains(p['id'])) return false;
        if (filter == null ||
            filter.isEmpty ||
            filter == 'verifiedStudents') {
          return true;
        }
        final tags = p['audience_tags'] as List<dynamic>? ?? const <dynamic>[];
        return tags.contains(filter);
      }).toList();
      return _jsonResponse(200, <String, dynamic>{
        'profiles': list,
      });
    }
    if (method == 'GET' && path == '/connect/pulse') {
      return _jsonResponse(200, const <String, dynamic>{
        'matches_tonight': 18,
        'active_users_now': 24,
      });
    }
    if (method == 'GET' && path == '/connect/sparks') {
      return _jsonResponse(200, <String, dynamic>{'sparks': sparks});
    }
    if (method == 'GET' && path == '/connect/requests') {
      if (!_hasConfiguredDeck()) {
        return _jsonResponse(403, const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'DECK_REQUIRED',
            'message': 'Create your Match Deck before viewing Connect requests.',
          },
        });
      }
      return _jsonResponse(200, <String, dynamic>{
        'requests': connectRequests,
      });
    }
    final connectReqActionMatch = RegExp(
      r'^/connect/requests/([^/]+)/(accept|decline)$',
    ).firstMatch(path);
    if (method == 'POST' && connectReqActionMatch != null) {
      final reqId = connectReqActionMatch.group(1)!;
      final action = connectReqActionMatch.group(2)!;
      final idx = connectRequests.indexWhere((r) => r['id'] == reqId);
      if (idx < 0) {
        return _jsonResponse(404, const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'NOT_FOUND',
            'message': 'Request not found.',
          },
        });
      }
      final req = connectRequests.removeAt(idx);
      if (action == 'decline') {
        return _jsonResponse(200, const <String, dynamic>{'ok': true});
      }
      final profile = req['profile'] as Map<String, dynamic>;
      final handle = profile['handle'] as String? ?? '@campus';
      final cleaned = handle.replaceAll('@', '');
      final initials = cleaned.length >= 2
          ? cleaned.substring(0, 2).toUpperCase()
          : 'CT';
      final newConv = <String, dynamic>{
        'id': 'chat_${++_idSeq}',
        'peer_id': profile['id'],
        'handle': handle,
        'initials': initials,
        'emoji': profile['emoji'] ?? '✨',
        'gender_label': profile['gender_label'],
        'gender_symbol': profile['gender_symbol'],
        'is_online': profile['is_online'] ?? false,
        'is_verified': true,
        'is_encrypted': true,
        'time_ago': 'Just now',
        'unread_count': 0,
        'is_read_receipt_shown': false,
        'is_muted': false,
        'reveal_status': 'anonymous',
        'messages': <Map<String, dynamic>>[],
      };
      conversations.insert(0, newConv);
      return _jsonResponse(200, <String, dynamic>{
        'is_mutual_match': true,
        'conversation': newConv,
      });
    }
    if (method == 'POST' && path == '/connect/deck/reset') {
      if (!_hasConfiguredDeck()) {
        return _jsonResponse(403, const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'DECK_REQUIRED',
            'message': 'Create your Match Deck before viewing other profiles.',
          },
        });
      }
      hiddenProfileIds.clear();
      final list = connectProfiles
          .where((p) => !reportedProfileIds.contains(p['id']))
          .toList();
      return _jsonResponse(200, <String, dynamic>{'profiles': list});
    }
    final connectActionMatch = RegExp(
      r'^/connect/profiles/([^/]+)/(pass|like|hide|report)$',
    ).firstMatch(path);
    if (method == 'POST' && connectActionMatch != null) {
      final profileId = connectActionMatch.group(1)!;
      final action = connectActionMatch.group(2)!;
      if (action == 'hide') hiddenProfileIds.add(profileId);
      if (action == 'report') reportedProfileIds.add(profileId);
      if (action == 'like') {
        sentLikeProfileIds.add(profileId);
        final matchingReqIdx = connectRequests.indexWhere((r) {
          final p = r['profile'] as Map<String, dynamic>?;
          return p?['id'] == profileId;
        });
        final isMutual = profileId == 'p1' || matchingReqIdx >= 0;
        if (matchingReqIdx >= 0) {
          connectRequests.removeAt(matchingReqIdx);
        }
        return _jsonResponse(200, <String, dynamic>{
          'is_mutual_match': isMutual,
          if (isMutual) 'conversation': conversations.first,
        });
      }
      return _jsonResponse(200, const <String, dynamic>{'ok': true});
    }

    // 8. Messages & Reveal
    if (method == 'GET' && path == '/chats') {
      return _jsonResponse(200, <String, dynamic>{
        'items': conversations,
        'next_cursor': null,
      });
    }
    final chatDetailMatch = RegExp(r'^/chats/([^/]+)$').firstMatch(path);
    if (method == 'GET' && chatDetailMatch != null) {
      final id = chatDetailMatch.group(1)!;
      final conv = conversations.where((c) => c['id'] == id).firstOrNull;
      if (conv == null) {
        return _jsonResponse(404, const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'NOT_FOUND',
            'message': 'Conversation not found.',
          },
        });
      }
      return _jsonResponse(200, conv);
    }
    final chatMessagesMatch =
        RegExp(r'^/chats/([^/]+)/messages$').firstMatch(path);
    if (chatMessagesMatch != null) {
      final id = chatMessagesMatch.group(1)!;
      final conv = conversations.where((c) => c['id'] == id).firstOrNull;
      if (conv == null) {
        return _jsonResponse(404, const <String, dynamic>{
          'error': <String, dynamic>{'code': 'NOT_FOUND', 'message': 'Missing'},
        });
      }
      final msgs = conv['messages'] as List<Map<String, dynamic>>;
      if (method == 'GET') {
        if ((query['mark_read'] ?? '').toLowerCase() == 'true') {
          conv['unread_count'] = 0;
        }
        final limit = (int.tryParse(query['limit'] ?? '') ?? 20).clamp(1, 100);
        final offset = (int.tryParse(query['cursor'] ?? '') ?? 0).clamp(0, msgs.length);
        final newestFirst = msgs.reversed.toList(growable: false);
        final end = (offset + limit).clamp(0, newestFirst.length);
        final page = newestFirst.sublist(offset, end);
        final nextCursor = end < newestFirst.length ? '$end' : null;
        return _jsonResponse(200, <String, dynamic>{
          'items': page,
          'next_cursor': nextCursor,
        });
      }
      if (method == 'POST') {
        final replyToId = body['reply_to_message_id']?.toString();
        Map<String, dynamic>? replyTarget;
        if (replyToId != null && replyToId.isNotEmpty) {
          for (final m in msgs) {
            if (m['id']?.toString() == replyToId) {
              replyTarget = m;
              break;
            }
          }
        }
        final replyText = replyTarget == null
            ? null
            : ((replyTarget['text'] as String? ?? '').trim().isNotEmpty
                ? replyTarget['text'] as String
                : (replyTarget['audio_url'] != null
                    ? 'Voice note'
                    : (replyTarget['media_url'] != null
                        ? 'Photo'
                        : 'Message')));
        final created = <String, dynamic>{
          'id': 'm_${++_idSeq}',
          'sender_label': 'You',
          'is_outbound': true,
          'text': body['text'] ?? '',
          'timestamp_label': 'Now',
          'reply_to_message_id': replyToId,
          'reply_preview_text': ?replyText,
          if (replyTarget != null)
            'reply_to_sender_label': replyTarget['is_outbound'] == true
                ? 'yourself'
                : (conv['handle'] as String? ?? replyTarget['sender_label']),
          'audio_url':
              body['audio_media_id'] != null ? 'https://cdn.example/a.m4a' : null,
          'audio_duration_label':
              body['audio_media_id'] != null ? '0:02' : null,
        };
        msgs.add(created);
        conv['unread_count'] = 0;
        return _jsonResponse(201, created);
      }
    }
    final chatReadMatch = RegExp(r'^/chats/([^/]+)/read$').firstMatch(path);
    if (method == 'POST' && chatReadMatch != null) {
      final id = chatReadMatch.group(1)!;
      for (final c in conversations) {
        if (c['id'] == id) c['unread_count'] = 0;
      }
      return _jsonResponse(200, const <String, dynamic>{'ok': true});
    }
    final chatRevealMatch =
        RegExp(r'^/chats/([^/]+)/reveal$').firstMatch(path);
    if (method == 'POST' && chatRevealMatch != null) {
      final id = chatRevealMatch.group(1)!;
      final accept = body['accept'] as bool? ?? true;
      for (final c in conversations) {
        if (c['id'] == id) {
          if (!accept) {
            c['reveal_status'] = 'anonymous';
            c.remove('revealed_identity');
            return _jsonResponse(200, const <String, dynamic>{
              'reveal_status': 'anonymous',
            });
          }
          final current = c['reveal_status'] as String? ?? 'anonymous';
          final next = current == 'peerRequested'
              ? 'mutuallyRevealed'
              : 'selfRequested';
          c['reveal_status'] = next;
          if (next == 'mutuallyRevealed') {
            c['revealed_identity'] = c['handle'] == '@night_owl_404'
                ? <String, dynamic>{
                    'real_name': 'Rohan K.',
                    'branch': "ME '25",
                  }
                : <String, dynamic>{
                    'real_name': 'Diya M.',
                    'branch': "CSE '25",
                  };
          }
          return _jsonResponse(200, <String, dynamic>{
            'reveal_status': next,
            if (next == 'mutuallyRevealed')
              'revealed_identity': c['revealed_identity'],
          });
        }
      }
      return _jsonResponse(200, const <String, dynamic>{
        'reveal_status': 'selfRequested',
      });
    }
    final chatReactMatch = RegExp(
      r'^/chats/([^/]+)/messages/([^/]+)/reactions?$',
    ).firstMatch(path);
    if (chatReactMatch != null) {
      final chatId = chatReactMatch.group(1)!;
      final msgId = chatReactMatch.group(2)!;
      final emoji = body['emoji'] as String? ?? query['emoji'] ?? '❤️';
      final isSet = method == 'POST' || method == 'PUT';
      final reactions = <String, int>{};
      if (isSet) {
        reactions[emoji] = 1;
      }
      for (final c in conversations) {
        if (c['id'] == chatId) {
          final msgs = c['messages'] as List<Map<String, dynamic>>;
          for (final m in msgs) {
            if (m['id'] == msgId) {
              m['reactions'] = reactions;
              m['my_reaction'] = isSet ? emoji : null;
            }
          }
        }
      }
      return _jsonResponse(200, <String, dynamic>{
        'reactions': reactions,
        'my_reaction': isSet ? emoji : null,
      });
    }
    final chatForwardMatch = RegExp(
      r'^/chats/([^/]+)/messages/([^/]+)/forward$',
    ).firstMatch(path);
    if (method == 'POST' && chatForwardMatch != null) {
      final targetChatId = body['target_chat_id'] as String? ?? '';
      final forwarded = <String, dynamic>{
        'id': 'm_${++_idSeq}',
        'sender_label': 'You',
        'is_outbound': true,
        'text': 'Forwarded message',
        'timestamp_label': 'Now',
      };
      for (final c in conversations) {
        if (c['id'] == targetChatId) {
          (c['messages'] as List<Map<String, dynamic>>).add(forwarded);
        }
      }
      return _jsonResponse(201, forwarded);
    }
    final chatMuteMatch = RegExp(r'^/chats/([^/]+)/mute$').firstMatch(path);
    if (chatMuteMatch != null) {
      final id = chatMuteMatch.group(1)!;
      var muted = false;
      for (final c in conversations) {
        if (c['id'] == id) {
          muted = !(c['is_muted'] as bool? ?? false);
          c['is_muted'] = muted;
        }
      }
      return _jsonResponse(200, <String, dynamic>{'is_muted': muted});
    }
    final chatDeleteMatch = RegExp(r'^/chats/([^/]+)$').firstMatch(path);
    if (method == 'DELETE' && chatDeleteMatch != null) {
      final id = chatDeleteMatch.group(1)!;
      conversations.removeWhere((c) => c['id'] == id);
      return _jsonResponse(200, const <String, dynamic>{'ok': true});
    }
    final chatLeaveMatch = RegExp(r'^/chats/([^/]+)/leave$').firstMatch(path);
    if (chatLeaveMatch != null) {
      final id = chatLeaveMatch.group(1)!;
      conversations.removeWhere((c) => c['id'] == id);
      return _jsonResponse(200, const <String, dynamic>{'ok': true});
    }
    if (path.contains('/report')) {
      return _jsonResponse(200, const <String, dynamic>{'ok': true});
    }

    // 9. Media
    if (method == 'POST' && path == '/media/presign') {
      final mediaId = 'med_${++_idSeq}';
      return _jsonResponse(200, <String, dynamic>{
        'media_id': mediaId,
        'upload_url': 'https://demo.trashly.local/api/v1/upload/$mediaId',
        'public_url': 'https://cdn.example.invalid/$mediaId.jpg',
      });
    }
    if (method == 'POST' && path == '/media/whisper-audio') {
      return _jsonResponse(201, const <String, dynamic>{
        'media_id': 'aud_test_1',
        'audio_url': 'https://cdn.example.invalid/aud_test_1.m4a',
        'duration_seconds': 2,
        'duration_label': '0:02',
        'waveform_bars': <double>[0.4, 0.7, 0.5, 0.8],
      });
    }
    if (method == 'GET' && path.startsWith('/media/audio/')) {
      return _jsonResponse(200, const <String, dynamic>{
        'stream_url': null,
      });
    }

    return _jsonResponse(200, const <String, dynamic>{});
  }

  @override
  void close({bool force = false}) {}
}

/// Shared in-memory demo backend used when `--dart-define=DEMO_AUTH=true`.
final demoBackendProvider = Provider<DemoBackendAdapter>((ref) {
  final adapter = DemoBackendAdapter(
    authenticated: false,
    onboarded: false,
    acceptAnyBearerToken: true,
  );
  ref.onDispose(adapter.close);
  return adapter;
});
