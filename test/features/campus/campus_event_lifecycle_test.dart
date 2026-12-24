import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/campus/domain/models/campus_models.dart';

void main() {
  group('CampusEventLifecycle time-based categorization', () {
    final now = DateTime(2026, 12, 25, 14, 0);

    test('categorizes ISO timestamp windows into upcoming, live, and completed',
        () {
      expect(
        CampusEventLifecycle.resolve(
          startsAt: DateTime(2026, 12, 25, 16, 0),
          endsAt: DateTime(2026, 12, 25, 18, 0),
          now: now,
        ),
        CampusEventLifecycle.upcoming,
      );

      expect(
        CampusEventLifecycle.resolve(
          startsAt: DateTime(2026, 12, 25, 13, 0),
          endsAt: DateTime(2026, 12, 25, 15, 30),
          now: now,
        ),
        CampusEventLifecycle.live,
      );

      expect(
        CampusEventLifecycle.resolve(
          startsAt: DateTime(2026, 12, 25, 9, 0),
          endsAt: DateTime(2026, 12, 25, 11, 0),
          now: now,
        ),
        CampusEventLifecycle.completed,
      );
    });

    test('uses default 2-hour duration when only startsAt is provided', () {
      expect(
        CampusEventLifecycle.resolve(
          startsAt: DateTime(2026, 12, 25, 12, 30),
          now: now,
        ),
        CampusEventLifecycle.live,
      );
      expect(
        CampusEventLifecycle.resolve(
          startsAt: DateTime(2026, 12, 25, 11, 30),
          now: now,
        ),
        CampusEventLifecycle.completed,
      );
    });

    test('overrides stale explicit upcoming status when ISO timestamps exist',
        () {
      expect(
        CampusEventLifecycle.resolve(
          rawStatus: 'upcoming',
          startsAt: DateTime(2026, 12, 25, 10, 0),
          endsAt: DateTime(2026, 12, 25, 12, 0),
          now: now,
        ),
        CampusEventLifecycle.completed,
      );
    });

    test('infers lifecycle from human-readable date and time labels', () {
      expect(
        CampusEventLifecycle.resolve(
          dateLabel: 'Today',
          timeLabel: '1:00 PM - 3:30 PM',
          now: now,
        ),
        CampusEventLifecycle.live,
      );
      expect(
        CampusEventLifecycle.resolve(
          dateLabel: 'Yesterday',
          timeLabel: '6:00 PM',
          now: now,
        ),
        CampusEventLifecycle.completed,
      );
      expect(
        CampusEventLifecycle.resolve(
          dateLabel: 'Tomorrow',
          timeLabel: '10:00 AM',
          now: now,
        ),
        CampusEventLifecycle.upcoming,
      );
    });

    test('explicit completed status always wins', () {
      expect(
        CampusEventLifecycle.resolve(
          rawStatus: 'cancelled',
          startsAt: DateTime(2026, 12, 26, 10, 0),
          now: now,
        ),
        CampusEventLifecycle.completed,
      );
    });

    test('preserves demo/curated explicit status when no ISO timestamps exist',
        () {
      expect(
        CampusEventLifecycle.resolve(
          rawStatus: 'upcoming',
          dateLabel: 'Sat, 14 Nov',
          now: now,
        ),
        CampusEventLifecycle.upcoming,
      );
      expect(
        CampusEventLifecycle.resolve(
          rawStatus: 'live',
          dateLabel: 'Sun, 15 Nov',
          now: now,
        ),
        CampusEventLifecycle.live,
      );
    });
  });

  group('CampusVenueMode.classify', () {
    test('detects online, TBA, hybrid, and physical venues accurately', () {
      expect(CampusVenueMode.classify('Online'), CampusVenueMode.online);
      expect(
        CampusVenueMode.classify('Virtual · Zoom'),
        CampusVenueMode.online,
      );
      expect(
        CampusVenueMode.classify('Google Meet'),
        CampusVenueMode.online,
      );
      expect(
        CampusVenueMode.classify('Online via Discord'),
        CampusVenueMode.online,
      );

      expect(CampusVenueMode.classify(''), CampusVenueMode.tba);
      expect(CampusVenueMode.classify('TBA'), CampusVenueMode.tba);
      expect(CampusVenueMode.classify('To be announced'), CampusVenueMode.tba);
      expect(CampusVenueMode.classify('TBD'), CampusVenueMode.tba);

      expect(
        CampusVenueMode.classify('NITW Auditorium + Online'),
        CampusVenueMode.hybrid,
      );
      expect(
        CampusVenueMode.classify('Hybrid · NAB 101'),
        CampusVenueMode.hybrid,
      );

      expect(
        CampusVenueMode.classify('Innovation Garage'),
        CampusVenueMode.physical,
      );
      expect(
        CampusVenueMode.classify('Central Library, NITW'),
        CampusVenueMode.physical,
      );
    });
  });

  group('CampusOpportunity description, image_url, and newest-first sorting',
      () {
    test('parses description, image_url, and sorts newest uploaded first', () {
      final oldOpp = CampusOpportunity.fromJson(<String, dynamic>{
        'id': 'opp_old',
        'organization': 'CSE Lab',
        'role_title': 'Old Fellowship',
        'type_badge': 'Research',
        'deadline': 'Jan 10',
        'stipend_or_perk': '₹15,000 / mo',
        'eligibility': 'B.Tech',
        'description': 'Earlier research fellowship.',
        'image_url': 'https://cdn.example.com/old.png',
        'created_at': '2026-12-20T09:00:00Z',
      });
      final newOpp = CampusOpportunity.fromJson(<String, dynamic>{
        'id': 'opp_new',
        'organization': 'AI Club',
        'role_title': 'New Internship',
        'type_badge': 'Internship',
        'deadline': 'Jan 20',
        'stipend_or_perk': '₹25,000 / mo',
        'eligibility': 'B.Tech',
        'description': 'Work on on-device models.',
        'image_url': 'https://cdn.example.com/new.png',
        'created_at': '2026-12-25T03:00:00Z',
      });
      final untimed = CampusOpportunity.fromJson(<String, dynamic>{
        'id': 'opp_no_ts',
        'organization': 'Placement Cell',
        'role_title': 'Untimed Role',
        'type_badge': 'Internship',
        'deadline': 'Feb 1',
        'stipend_or_perk': '₹20,000 / mo',
        'eligibility': 'All',
        'description': '   ',
        'image_url': null,
      });

      expect(newOpp.description, 'Work on on-device models.');
      expect(newOpp.imageUrl, 'https://cdn.example.com/new.png');
      expect(untimed.description, isNull);
      expect(untimed.imageUrl, isNull);

      final sorted = sortCampusOpportunitiesNewestFirst(<CampusOpportunity>[
        oldOpp,
        untimed,
        newOpp,
      ]);
      expect(
        sorted.map((o) => o.id).toList(),
        <String>['opp_new', 'opp_old', 'opp_no_ts'],
      );
    });
  });
}
