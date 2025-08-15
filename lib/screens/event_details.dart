// ignore_for_file: use_build_context_synchronously, avoid_print

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
//import 'package:url_launcher/url_launcher_string.dart';

class EventDetailPage extends StatefulWidget {
  final String eventId;
  final String eventTitle;
  final String eventDate;
  final String eventLocation;
  final String eventDescription;
  final String? imageUrl;
  final List<String>? skills;
  final Function? onRsvpComplete;
  final String? currentUserId; // Add this parameter

  const EventDetailPage({
    super.key,
    required this.eventId,
    required this.eventTitle,
    required this.eventDate,
    required this.eventLocation,
    required this.eventDescription,
    this.imageUrl,
    this.skills,
    this.onRsvpComplete,
    this.currentUserId, // Add this parameter
  });

  @override
  EventDetailPageState createState() => EventDetailPageState();
}

class EventDetailPageState extends State<EventDetailPage> {
  bool _hasRSVPed = false;
  String? _organizerPhone;
  bool _isLoadingPhone = true;
  bool _isOwnEvent = false;
  List<Map<String, dynamic>> _rsvpedUsers = [];
  bool _isLoadingRsvps = false;

  @override
  void initState() {
    super.initState();
    _checkRsvpStatus();
    _fetchOrganizerPhone();
    _checkIfOwnEvent();
  }

  Future<void> _checkIfOwnEvent() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final eventDoc = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .get();

      if (eventDoc.exists) {
        final creatorId =
            eventDoc.data()?['createdBy'] ?? eventDoc.data()?['userId'];
        setState(() {
          _isOwnEvent = creatorId == uid;
        });

        // If it's the user's own event, fetch RSVP'd users
        if (_isOwnEvent) {
          _fetchRsvpedUsers();
        }
      }
    } catch (e) {
      print('DEBUG: Error checking event ownership: $e');
    }
  }

  String _formatDate(String dateString) {
    try {
      // If it's already a formatted string, return as is
      if (!dateString.contains('Timestamp') &&
          !dateString.contains('nanoseconds')) {
        return dateString;
      }

      // Handle Timestamp string format
      if (dateString.contains('Timestamp')) {
        // Extract seconds from the timestamp string
        final RegExp regExp = RegExp(r'seconds=(\d+)');
        final match = regExp.firstMatch(dateString);

        if (match != null) {
          final seconds = int.parse(match.group(1)!);
          final DateTime dateTime =
              DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
          return DateFormat('MMM dd, yyyy').format(dateTime);
        }
      }

      // If we can't parse it, return the original string
      return dateString;
    } catch (e) {
      print('DEBUG: Error formatting date: $e');
      return dateString; // Return original if parsing fails
    }
  }

  Future<void> _fetchRsvpedUsers() async {
    setState(() {
      _isLoadingRsvps = true;
    });

    try {
      final eventDoc = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .get();

      if (eventDoc.exists) {
        final List<dynamic> rsvpIds = eventDoc.data()?['rsvps'] ?? [];

        if (rsvpIds.isNotEmpty) {
          // Fetch user details for each RSVP
          List<Map<String, dynamic>> users = [];

          for (String userId in rsvpIds) {
            try {
              final userDoc = await FirebaseFirestore.instance
                  .collection('users')
                  .doc(userId)
                  .get();

              if (userDoc.exists) {
                final userData = userDoc.data()!;
                users.add({
                  'id': userId,
                  'name': userData['fullName'] ??
                      userData['firstName'] ??
                      'Unknown User',
                  'email': userData['email'] ?? '',
                  'profileImage': userData['profileImage'] ??
                      userData['profilePicture'] ??
                      '',
                });
              }
            } catch (e) {
              print('DEBUG: Error fetching user $userId: $e');
              // Add placeholder for users we can't fetch
              users.add({
                'id': userId,
                'name': 'User',
                'email': '',
                'profileImage': '',
              });
            }
          }

          setState(() {
            _rsvpedUsers = users;
            _isLoadingRsvps = false;
          });
        } else {
          setState(() {
            _rsvpedUsers = [];
            _isLoadingRsvps = false;
          });
        }
      }
    } catch (e) {
      print('DEBUG: Error fetching RSVP\'d users: $e');
      setState(() {
        _isLoadingRsvps = false;
      });
    }
  }

  Future<void> _checkRsvpStatus() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final eventDoc = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .get();

      if (eventDoc.exists) {
        final List<dynamic> rsvps = eventDoc.data()?['rsvps'] ?? [];
        setState(() {
          _hasRSVPed = rsvps.contains(uid);
        });
      }
    } catch (e) {
      print('DEBUG: Error checking RSVP status: $e');
    }
  }

  Future<void> _fetchOrganizerPhone() async {
    try {
      final eventDoc = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .get();

      if (!eventDoc.exists) {
        setState(() {
          _isLoadingPhone = false;
        });
        return;
      }

      final phone = eventDoc.data()?['organizerPhone'] as String?;
      setState(() {
        _organizerPhone = (phone != null && phone.isNotEmpty) ? phone : null;
        _isLoadingPhone = false;
      });
    } catch (e, stackTrace) {
      print('DEBUG: Error fetching organizer phone: $e');
      print('DEBUG: Stack trace: $stackTrace');
      setState(() {
        _isLoadingPhone = false;
      });
    }
  }

  void _rsvp(BuildContext context, String eventId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    // Prevent RSVP to own event
    if (_isOwnEvent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("You cannot RSVP to your own event"),
          backgroundColor: Color(0xff22577a),
        ),
      );
      return;
    }

    try {
      final eventRef =
          FirebaseFirestore.instance.collection('events').doc(eventId);

      await eventRef.update({
        'rsvps': FieldValue.arrayUnion([uid])
      });

      final userRef = FirebaseFirestore.instance.collection('users').doc(uid);
      await userRef.update({
        'rsvps': FieldValue.arrayUnion([eventId])
      });

      setState(() {
        _hasRSVPed = true;
      });

      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: const Color(0xfffdfeff),
          title: const Text(
            "RSVP Confirmed",
            style: TextStyle(color: Color(0xff22577a)),
          ),
          content: const Text(
            "Thanks for your interest! You're on the list.",
            style: TextStyle(color: Color(0xff22577a)),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                if (widget.onRsvpComplete != null) {
                  widget.onRsvpComplete!();
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Added to your Upcoming Events."),
                    backgroundColor: Color(0xFF57cc99),
                  ),
                );
              },
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF57cc99),
              ),
              child: const Text("OK"),
            ),
          ],
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Failed to RSVP. Please try again."),
          backgroundColor: Color(0xff22577a),
        ),
      );
    }
  }

  Future<void> _makePhoneCall() async {
    if (_organizerPhone == null || _organizerPhone!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Organizer phone number not available'),
          backgroundColor: Color(0xff22577a),
        ),
      );
      return;
    }

    String phone = _organizerPhone!.replaceAll(RegExp(r'[^\d+]'), '');

    // Convert local Ghana number to international format if needed
    if (phone.startsWith('0')) {
      phone = '+233${phone.substring(1)}';
    } else if (!phone.startsWith('+')) {
      phone = '+233$phone';
    }

    final String callUri = 'tel:$phone';
    print('DEBUG: Attempting to call: $phone');
    print('DEBUG: Call URI: $callUri');

    try {
      if (await canLaunchUrl(Uri.parse(callUri))) {
        await launchUrl(Uri.parse(callUri));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not launch phone call'),
            backgroundColor: Color(0xff22577a),
          ),
        );
      }
    } catch (e) {
      print('DEBUG: Error launching URL: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: const Color(0xff22577a),
        ),
      );
    }
  }

  Future<void> _openInMaps() async {
    final Uri mapUri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(widget.eventLocation)}');
    if (await canLaunchUrl(mapUri)) {
      await launchUrl(mapUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open maps'),
          backgroundColor: Color(0xff22577a),
        ),
      );
    }
  }

  Widget _buildCallButton() {
    if (_isLoadingPhone) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF57cc99),
        ),
      );
    }

    final bool hasPhone =
        _organizerPhone != null && _organizerPhone!.isNotEmpty;

    return ElevatedButton(
      onPressed: hasPhone ? _makePhoneCall : null,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xfffdfeff),
        foregroundColor: const Color(0xff22577a),
        disabledBackgroundColor: Colors.grey.shade300,
        disabledForegroundColor: Colors.grey.shade600,
        padding: const EdgeInsets.symmetric(vertical: 15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: hasPhone ? const Color(0xFF57cc99) : Colors.grey.shade400,
            width: 1,
          ),
        ),
        elevation: hasPhone ? 2 : 0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.phone,
            size: 20,
            color: hasPhone ? const Color(0xff22577a) : Colors.grey,
          ),
          const SizedBox(width: 8),
          Text(
            'Call',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: hasPhone ? const Color(0xff22577a) : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRsvpButton() {
    // Show RSVP list for own events
    if (_isOwnEvent) {
      return ElevatedButton(
        onPressed: _showRsvpList,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF57cc99),
          foregroundColor: const Color(0xfffdfeff),
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFF57cc99), width: 1),
          ),
          elevation: 2,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.people, size: 20),
            const SizedBox(width: 8),
            Text(
              'RSVPs (${_rsvpedUsers.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return ElevatedButton(
      onPressed: _hasRSVPed ? null : () => _rsvp(context, widget.eventId),
      style: ElevatedButton.styleFrom(
        backgroundColor:
            _hasRSVPed ? const Color(0xFF57cc99) : const Color(0xfffdfeff),
        foregroundColor:
            _hasRSVPed ? const Color(0xfffdfeff) : const Color(0xff22577a),
        disabledBackgroundColor: const Color(0xFF57cc99),
        disabledForegroundColor: const Color(0xfffdfeff),
        padding: const EdgeInsets.symmetric(vertical: 15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color:
                _hasRSVPed ? const Color(0xFF57cc99) : const Color(0xFF57cc99),
            width: 1,
          ),
        ),
        elevation: _hasRSVPed ? 0 : 2,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            _hasRSVPed ? Icons.check_circle : Icons.calendar_today,
            size: 20,
          ),
          const SizedBox(width: 8),
          Text(
            _hasRSVPed ? 'RSVP\'d' : 'RSVP',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _showRsvpList() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xfffdfeff),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'RSVPs (${_rsvpedUsers.length})',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xff22577a),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.close,
                      color: Color(0xff22577a),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_isLoadingRsvps)
                const Center(
                  child: CircularProgressIndicator(
                    color: Color(0xFF57cc99),
                  ),
                )
              else if (_rsvpedUsers.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: Column(
                      children: [
                        Icon(
                          Icons.people_outline,
                          size: 48,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'No RSVPs yet',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _rsvpedUsers.length,
                    itemBuilder: (context, index) {
                      final user = _rsvpedUsers[index];
                      return Card(
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFF57cc99),
                            backgroundImage: user['profileImage'].isNotEmpty
                                ? NetworkImage(user['profileImage'])
                                : null,
                            child: user['profileImage'].isEmpty
                                ? Text(
                                    user['name'].isNotEmpty
                                        ? user['name'][0].toUpperCase()
                                        : 'U',
                                    style: const TextStyle(
                                      color: Color(0xfffdfeff),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : null,
                          ),
                          title: Text(
                            user['name'],
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Color(0xff22577a),
                            ),
                          ),
                          subtitle: user['email'].isNotEmpty
                              ? Text(
                                  user['email'],
                                  style: const TextStyle(
                                    color: Color(0xff22577a),
                                    fontSize: 12,
                                  ),
                                )
                              : null,
                          trailing: const Icon(
                            Icons.check_circle,
                            color: Color(0xFF57cc99),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfffdfeff),
      appBar: AppBar(
        title: Text(
          widget.eventTitle,
          style: const TextStyle(
            color: Color(0xff22577a),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xfffdfeff),
        foregroundColor: const Color(0xff22577a),
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xff22577a)),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    widget.imageUrl!,
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        height: 200,
                        width: double.infinity,
                        color: Colors.grey[300],
                        child: const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF57cc99),
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 200,
                        width: double.infinity,
                        color: Colors.grey[300],
                        child: const Center(
                          child: Icon(Icons.broken_image,
                              size: 40, color: Colors.grey),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Text(
                widget.eventTitle,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xff22577a),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today,
                    size: 18,
                    color: Color(0xFF57cc99),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _formatDate(widget.eventDate),
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xff22577a),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.location_on,
                    size: 18,
                    color: Color(0xFF57cc99),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.eventLocation,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xff22577a),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.map_outlined,
                      color: Color(0xFF57cc99),
                    ),
                    onPressed: _openInMaps,
                    tooltip: 'Open in Maps',
                  ),
                ],
              ),
              if (widget.skills != null && widget.skills!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: widget.skills!
                      .map((skill) => Chip(
                            label: Text(skill),
                            backgroundColor: const Color(0xFF57cc99),
                            labelStyle: const TextStyle(
                              color: Color(0xfffdfeff),
                              fontWeight: FontWeight.w500,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ))
                      .toList(),
                ),
              ],
              const SizedBox(height: 20),
              const Text(
                'About this event',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xff22577a),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                widget.eventDescription,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.5,
                  color: Color(0xff22577a),
                ),
              ),
              const SizedBox(height: 30),
              // Show only RSVP button for own events, both buttons for others
              _isOwnEvent
                  ? _buildRsvpButton()
                  : Row(
                      children: [
                        Expanded(child: _buildRsvpButton()),
                        const SizedBox(width: 12),
                        Expanded(child: _buildCallButton()),
                      ],
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
