import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Add this import
import 'event_details.dart';
import 'package:intl/intl.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String searchQuery = '';
  List<Map<String, dynamic>> allEvents = [];
  List<Map<String, dynamic>> filteredEvents = [];
  bool isLoading = true;
  String? currentUserId;

  @override
  void initState() {
    super.initState();
    getCurrentUser();
    fetchEvents();
  }

  void getCurrentUser() {
    final user = FirebaseAuth.instance.currentUser;
    currentUserId = user?.uid;
  }

  Future<void> fetchEvents() async {
    try {
      final querySnapshot =
          await FirebaseFirestore.instance.collection('events').get();
      final events = querySnapshot.docs.map((doc) {
        return {
          ...doc.data(),
          'id': doc.id,
        };
      }).toList();

      // Filter out events created by the current user
      final userFilteredEvents = events.where((event) {
        final creatorId = event['createdBy'] ??
            event['userId']; // Check both possible field names
        return creatorId != currentUserId;
      }).toList();

      setState(() {
        allEvents = userFilteredEvents;
        filteredEvents = userFilteredEvents;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      debugPrint('Error fetching events: $e');
    }
  }

  void _searchEvents(String query) {
    final lowerQuery = query.toLowerCase();

    setState(() {
      searchQuery = query;
      filteredEvents = allEvents.where((event) {
        final title = event['title']?.toLowerCase() ?? '';
        final organization = event['organization']?.toLowerCase() ?? '';
        final location = event['location']?.toLowerCase() ?? '';
        final description = event['description']?.toLowerCase() ?? '';
        final skills = List<String>.from(event['skills'] ?? []);
        final skillMatch =
            skills.any((s) => s.toLowerCase().contains(lowerQuery));

        return title.contains(lowerQuery) ||
            organization.contains(lowerQuery) ||
            location.contains(lowerQuery) ||
            description.contains(lowerQuery) ||
            skillMatch;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfffdfeff),
      appBar: AppBar(
        title: const Text(
          'Search',
          style: TextStyle(fontFamily: "GT Ultra", fontWeight: FontWeight.bold),
        ),
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xfffdfeff),
        foregroundColor: const Color(0xff22577a),
        centerTitle: true,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Search Field
            TextField(
              onChanged: _searchEvents,
              decoration: InputDecoration(
                hintText: 'Search events, skills, organizations...',
                hintStyle: TextStyle(color: Colors.grey.shade600),
                prefixIcon: const Icon(
                  Icons.search,
                  color: Color(0xff57cc99),
                ),
                filled: true,
                fillColor: const Color(0xfffdfeff),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: Color(0xff57cc99), width: 2),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Search Results Counter
            if (searchQuery.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    Text(
                      'Found ${filteredEvents.length} event${filteredEvents.length != 1 ? 's' : ''}',
                      style: const TextStyle(
                        color: Color(0xff22577a),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

            // Search Results
            Expanded(
              child: isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xff57cc99),
                      ),
                    )
                  : filteredEvents.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                searchQuery.isEmpty
                                    ? Icons.search
                                    : Icons.event_busy,
                                size: 64,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                searchQuery.isEmpty
                                    ? 'Start typing to search events'
                                    : 'No events found for "$searchQuery"',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 16,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          itemCount: filteredEvents.length,
                          itemBuilder: (context, index) {
                            final event = filteredEvents[index];
                            return _buildEventCard(
                              context,
                              event: event,
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventCard(BuildContext context,
      {required Map<String, dynamic> event}) {
    final String eventId = event['id'] ?? '';
    final String title = event['title'] ?? 'No Title';
    final String organization = event['organization'] ?? 'Unknown Org';
    final String location = event['location'] ?? 'Unknown Location';
    final String description = event['description'] ?? '';
    final dynamic date = event['date'];
    final List<String> skills = List<String>.from(event['skills'] ?? []);
    final String? imageUrl = event['imageUrl'];

    String formattedDate = '';
    if (date is Timestamp) {
      DateTime dateTime = date.toDate();
      formattedDate = DateFormat('MMM dd, yyyy').format(dateTime);
    } else if (date is String) {
      formattedDate = date;
    }

    return Card(
      elevation: 3,
      shadowColor: Colors.black12,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            PageRouteBuilder(
              pageBuilder: (context, animation, secondaryAnimation) =>
                  EventDetailPage(
                eventId: eventId,
                eventTitle: title,
                eventDate: formattedDate,
                eventLocation: location,
                eventDescription: description,
                imageUrl: imageUrl,
                skills: skills,
                //currentUserId: currentUserId, // Pass current user ID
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
            // Event Image from Firebase Storage
            if (imageUrl != null && imageUrl.isNotEmpty) ...[
              Image.network(
                imageUrl,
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
                        color: const Color(0xff57cc99),
                      ),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  debugPrint(
                      'Error loading image from Firebase Storage: $error');
                  return Container(
                    height: 160,
                    color: Colors.grey.shade300,
                    child: const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.image_not_supported,
                            size: 50,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Image not available',
                            style: TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ] else ...[
              // Placeholder when no image is available
              Container(
                height: 160,
                color: Colors.grey.shade300,
                child: const Center(
                  child: Icon(
                    Icons.event,
                    size: 50,
                    color: Colors.grey,
                  ),
                ),
              ),
            ],

            // Event Details
            Container(
              padding: const EdgeInsets.all(16),
              color: const Color(0xff57cc99),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Color(0xfffdfeff),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    organization,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xfffdfeff),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.location_on,
                          size: 16, color: Color(0xfffdfeff)),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          location,
                          style: const TextStyle(color: Color(0xfffdfeff)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Icon(Icons.calendar_today,
                          size: 16, color: Color(0xfffdfeff)),
                      const SizedBox(width: 4),
                      Text(
                        formattedDate,
                        style: const TextStyle(color: Color(0xfffdfeff)),
                      ),
                    ],
                  ),
                  if (skills.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: skills.map((skill) {
                        return Chip(
                          label: Text(skill),
                          backgroundColor: const Color(0xfffdfeff),
                          labelStyle: const TextStyle(
                            color: Color(0xff22577a),
                            fontSize: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        );
                      }).toList(),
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
}
