// ignore_for_file: avoid_print, deprecated_member_use

import 'package:handson/screens/discover.dart';
import 'package:handson/screens/search.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'profile.dart';
import 'event_details.dart';
import 'post.dart';
import 'package:intl/intl.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  HomeScreenState createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeContent(),
    const SearchPage(),
    const SizedBox.shrink(),
    const DiscoverPage(),
    const ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFfdfeff),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          transitionBuilder: (child, animation) {
            return FadeTransition(opacity: animation, child: child);
          },
          child: _screens[_currentIndex],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.of(context).push(
            PageRouteBuilder(
              pageBuilder: (context, animation, secondaryAnimation) =>
                  const PostPage(),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                final tween =
                    Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
                        .chain(CurveTween(curve: Curves.easeInOut));
                return SlideTransition(
                  position: animation.drive(tween),
                  child: child,
                );
              },
            ),
          );
        },
        backgroundColor: const Color(0xFF57cc99),
        foregroundColor: const Color(0xFFfdfeff),
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.add, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: const Color(0xFFfdfeff),
        currentIndex: _currentIndex,
        onTap: (index) {
          if (index != 2) {
            setState(() => _currentIndex = index);
          }
        },
        selectedItemColor: const Color(0xFF22577a),
        unselectedItemColor: Colors.grey[500],
        showSelectedLabels: false,
        showUnselectedLabels: false,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search_rounded),
            label: 'Search',
          ),
          BottomNavigationBarItem(
            icon: SizedBox.shrink(),
            label: '',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.explore_rounded),
            label: 'Discover',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class HomeContent extends StatefulWidget {
  const HomeContent({super.key});

  @override
  State<HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<HomeContent> {
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = true;
  List<String> _userSkills = [];

  @override
  void initState() {
    super.initState();
    _loadUserSkills();
  }

  Future<void> _loadUserSkills() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .get();

        if (userDoc.exists) {
          final userData = userDoc.data();
          setState(() {
            _userSkills = List<String>.from(userData?['skills'] ?? []);
          });
        }
      }
    } catch (e) {
      print('Error loading user skills: $e');
    }
  }

  Future<List<Map<String, dynamic>>> _loadFilteredEventsFromFirestore() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        setState(() => _isLoading = false);
        return [];
      }

      // Get all events
      final snapshot =
          await FirebaseFirestore.instance.collection('events').get();

      setState(() => _isLoading = false);

      // Filter events
      final filteredEvents = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'title': data['title'] ?? 'Untitled Event',
          'organization': data['organization'] ?? 'Unknown Organization',
          'location': data['location'] ?? 'Location not specified',
          'date': data['date'] ?? Timestamp.now(),
          'description': data['description'] ?? 'No description available',
          'imageUrl': data['imageUrl'],
          'skills': List<String>.from(data['skills'] ?? []),
          'userId': data['userId'], // The user who posted this event
        };
      }).where((event) {
        // Filter out events posted by current user
        if (event['userId'] == currentUser.uid) {
          return false;
        }

        // If user has no skills selected, show all events (except their own)
        if (_userSkills.isEmpty) {
          return true;
        }

        // Check if event has any skills that match user's skills
        final eventSkills = List<String>.from(event['skills']);
        return eventSkills
            .any((eventSkill) => _userSkills.contains(eventSkill));
      }).toList();

      // Sort by date (newest first)
      filteredEvents.sort((a, b) {
        final aDate =
            a['date'] is Timestamp ? a['date'].toDate() : DateTime.now();
        final bDate =
            b['date'] is Timestamp ? b['date'].toDate() : DateTime.now();
        return bDate.compareTo(aDate);
      });

      return filteredEvents;
    } catch (e) {
      print('Error loading events: $e');
      setState(() => _isLoading = false);
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildHeader(),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _loadFilteredEventsFromFirestore(),
            builder: (context, snapshot) {
              if (_isLoading) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: Color(0xFF57cc99),
                  ),
                );
              }
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return _buildEmptyState();
              }
              return ListView(
                controller: _scrollController,
                padding: const EdgeInsets.only(bottom: 80),
                children: [
                  _buildWelcomeSection(),
                  _buildPersonalizationInfo(),
                  const SizedBox(height: 16),
                  ...snapshot.data!.map((event) => _buildEventCard(event)),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPersonalizationInfo() {
    if (_userSkills.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF57cc99).withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF57cc99).withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.lightbulb_outline,
              color: const Color(0xFF57cc99),
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Personalize your feed',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF22577a),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Add skills to your profile to see more relevant events',
                    style: TextStyle(
                      color: Color(0xFF22577a),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                // Navigate to profile to add skills
                setState(() {
                  //_currentIndex = 4; // Profile tab
                });
              },
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF57cc99),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              ),
              child: const Text(
                'Add Skills',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF57cc99).withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              Icons.filter_list,
              color: const Color(0xFF57cc99),
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Showing events matching: ${_userSkills.take(3).join(', ')}${_userSkills.length > 3 ? ' +${_userSkills.length - 3} more' : ''}',
                style: const TextStyle(
                  color: Color(0xFF22577a),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _userSkills.isEmpty ? Icons.tune : Icons.event_busy,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              _userSkills.isEmpty
                  ? 'Personalize your experience'
                  : 'No matching events found',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _userSkills.isEmpty
                  ? 'Add skills to your profile to see events that match your interests'
                  : 'Try adjusting your skills or check back later for new events',
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            if (_userSkills.isEmpty) ...[
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  // Navigate to profile
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (context) => const ProfilePage()),
                  );
                },
                icon: const Icon(Icons.person_add),
                label: const Text('Add Skills to Profile'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF57cc99),
                  foregroundColor: const Color(0xFFfdfeff),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEventCard(Map<String, dynamic> event) {
    // Find matching skills between user and event
    final eventSkills = List<String>.from(event['skills']);
    final matchingSkills =
        eventSkills.where((skill) => _userSkills.contains(skill)).toList();

    return Card(
      elevation: 3,
      shadowColor: Colors.black12,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            PageRouteBuilder(
              pageBuilder: (context, animation, secondaryAnimation) =>
                  EventDetailPage(
                eventId: event['id'],
                eventTitle: event['title'],
                eventDate: event['date'] is Timestamp
                    ? DateFormat('MMM dd, yyyy').format(event['date'].toDate())
                    : event['date'].toString(),
                eventLocation: event['location'],
                eventDescription: event['description'],
                imageUrl: event['imageUrl'],
                skills: List<String>.from(event['skills'] ?? []),
              ),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                final tween =
                    Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero)
                        .chain(CurveTween(curve: Curves.easeInOut));
                return SlideTransition(
                  position: animation.drive(tween),
                  child: FadeTransition(
                    opacity: animation,
                    child: child,
                  ),
                );
              },
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Matching skills indicator at the top
            if (matchingSkills.isNotEmpty)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                color: const Color(0xFF57cc99).withOpacity(0.2),
                child: Row(
                  children: [
                    Icon(
                      Icons.verified,
                      size: 14,
                      color: const Color(0xFF57cc99),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Matches your skills: ${matchingSkills.take(2).join(', ')}${matchingSkills.length > 2 ? ' +${matchingSkills.length - 2} more' : ''}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF22577a),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Event Image from Firebase Storage
            if (event['imageUrl'] != null &&
                event['imageUrl'].toString().isNotEmpty) ...[
              Image.network(
                event['imageUrl'],
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    height: 160,
                    color: Colors.grey.shade200,
                    child: Center(
                      child: CircularProgressIndicator(
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                        color: const Color(0xFF57cc99),
                      ),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  print('Error loading image from Firebase Storage: $error');
                  return Container(
                    height: 160,
                    color: Colors.grey.shade300,
                    child: const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.image_not_supported,
                              size: 50, color: Colors.grey),
                          SizedBox(height: 8),
                          Text(
                            'Image not available',
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ] else ...[
              // Placeholder when no image URL
              Container(
                height: 160,
                color: Colors.grey.shade300,
                child: const Center(
                  child: Icon(Icons.event, size: 50, color: Colors.grey),
                ),
              ),
            ],

            // Event Details Container
            Container(
              padding: const EdgeInsets.all(16),
              color: const Color(0xFF57cc99),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title with overflow handling
                  Text(
                    event['title'],
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFfdfeff),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),

                  // Organization with overflow handling
                  Text(
                    event['organization'],
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFFfdfeff),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),

                  // Location and Date Row with better handling
                  Row(
                    children: [
                      const Icon(Icons.location_on,
                          size: 16, color: Color(0xFFfdfeff)),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          event['location'],
                          style: const TextStyle(
                            color: Color(0xFFfdfeff),
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Icon(Icons.calendar_today,
                          size: 16, color: Color(0xFFfdfeff)),
                      const SizedBox(width: 4),
                      Text(
                        event['date'] is Timestamp
                            ? DateFormat('MMM dd')
                                .format(event['date'].toDate())
                            : event['date'].toString(),
                        style: const TextStyle(
                          color: Color(0xFFfdfeff),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),

                  // Skills chips with matching skills highlighted
                  if (eventSkills.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: eventSkills.take(3).map((skill) {
                          final isMatching = _userSkills.contains(skill);
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Chip(
                              label: Text(skill),
                              backgroundColor: isMatching
                                  ? const Color(0xFFfdfeff)
                                  : const Color(0xFFfdfeff).withOpacity(0.7),
                              labelStyle: TextStyle(
                                color: const Color(0xFF22577a),
                                fontSize: 12,
                                fontWeight: isMatching
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: isMatching
                                    ? const BorderSide(
                                        color: Color(0xFF57cc99), width: 1.5)
                                    : BorderSide.none,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                            ),
                          );
                        }).toList()
                          ..addAll([
                            // Show "+X more" if there are more than 3 skills
                            if (eventSkills.length > 3)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Chip(
                                  label:
                                      Text('+${eventSkills.length - 3} more'),
                                  backgroundColor:
                                      const Color(0xFFfdfeff).withOpacity(0.8),
                                  labelStyle: const TextStyle(
                                    color: Color(0xFF22577a),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                ),
                              )
                          ]),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Smaller logo
          Image.asset('assets/logo_notext.png', height: 32),

          // Notification button
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF57cc99),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.notifications_none,
              color: Color(0xFFfdfeff),
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(FirebaseAuth.instance.currentUser?.uid)
                .snapshots(),
            builder: (context, snapshot) {
              String greeting = 'Hello 👋';
              if (snapshot.hasData && snapshot.data != null) {
                try {
                  String fullName = snapshot.data!.get('fullName') ?? '';
                  String firstName = fullName.split(' ').first;
                  if (firstName.isNotEmpty) {
                    greeting = 'Hello, $firstName 👋';
                  }
                } catch (_) {}
              }
              return Text(
                greeting,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF22577a),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          const Text(
            'Find events and opportunities to contribute to causes you care about.',
            style: TextStyle(
              fontSize: 16,
              color: Color(0xFF22577a),
            ),
          ),
        ],
      ),
    );
  }
}
