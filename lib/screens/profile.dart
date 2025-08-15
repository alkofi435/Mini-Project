// ignore_for_file: deprecated_member_use, use_build_context_synchronously, unused_element, avoid_print
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'event_details.dart';
import 'login.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, dynamic>? userData;
  List<Map<String, dynamic>> rsvpEvents = [];

  int totalEvents = 0;
  int totalSkills = 0;
  int totalCauses = 0;
  File? _profileImage;
  bool _isUploadingImage = false;

  // Color scheme constants
  static const Color primaryBackground = Color(0xFFFDFEFF);
  static const Color primaryGreen = Color(0xFF57CC99);
  static const Color primaryBlue = Color(0xFF22577A);

  @override
  void initState() {
    super.initState();
    fetchUserInfo();
    fetchRsvpEvents();
    fetchUserEventCount();
  }

  Future<void> fetchUserInfo() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final doc =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists) {
      setState(() {
        userData = doc.data();
        totalSkills = (userData?['skills']?.length ?? 0);
        totalCauses = (userData?['causes']?.length ?? 0);
      });
    }
  }

  Future<void> fetchUserEventCount() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final snapshot = await FirebaseFirestore.instance
        .collection('events')
        .where('userId', isEqualTo: uid)
        .get();

    setState(() {
      totalEvents = snapshot.docs.length;
    });
  }

  Future<void> fetchRsvpEvents() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final snapshot = await FirebaseFirestore.instance
        .collection('events')
        .where('rsvps', arrayContains: uid)
        .orderBy('date', descending: false)
        .get();

    setState(() {
      rsvpEvents = snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id; // Store the document ID
        return data;
      }).toList();
    });
  }

  Future<void> _updateProfilePicture() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 80,
    );

    if (pickedFile != null) {
      setState(() {
        _profileImage = File(pickedFile.path);
        _isUploadingImage = true;
      });

      try {
        // Upload the image to Firebase Storage
        final imageUrl = await _uploadImageToFirebaseStorage(_profileImage!);

        if (imageUrl != null) {
          final user = FirebaseAuth.instance.currentUser;

          // Update the profile picture in Firestore with the returned URL
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user?.uid)
              .update({'profilePicture': imageUrl});

          setState(() {
            userData?['profilePicture'] = imageUrl;
            _isUploadingImage = false;
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Profile picture updated successfully"),
                backgroundColor: primaryGreen,
              ),
            );
          }
        } else {
          setState(() {
            _isUploadingImage = false;
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Error uploading profile picture"),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      } catch (e) {
        setState(() {
          _isUploadingImage = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Error uploading image: $e"),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<String?> _uploadImageToFirebaseStorage(File imageFile) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;

      // Create a reference to the Firebase Storage location
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_pictures')
          .child('${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');

      // Upload the file
      final uploadTask = storageRef.putFile(
        imageFile,
        SettableMetadata(
          contentType: 'image/jpeg',
        ),
      );

      // Wait for upload to complete
      final snapshot = await uploadTask;

      // Get the download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      print("Error uploading image to Firebase Storage: $e");
      return null;
    }
  }

  void _showEditProfileDialog() {
    final nameController =
        TextEditingController(text: userData?['fullName'] ?? '');
    final bioController = TextEditingController(text: userData?['bio'] ?? '');
    List<String> editableCauses = List<String>.from(userData?['causes'] ?? []);
    List<String> editableSkills = List<String>.from(userData?['skills'] ?? []);

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: primaryBackground,
          title: const Text(
            "Edit Profile",
            style: TextStyle(color: primaryBlue, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: "Full Name",
                    labelStyle: TextStyle(color: primaryBlue),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: primaryGreen),
                    ),
                  ),
                  style: const TextStyle(color: primaryBlue),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: bioController,
                  decoration: const InputDecoration(
                    labelText: "Bio (optional)",
                    labelStyle: TextStyle(color: primaryBlue),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: primaryGreen),
                    ),
                  ),
                  style: const TextStyle(color: primaryBlue),
                  maxLines: 3,
                ),
                const SizedBox(height: 20),

                // Causes Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "My Causes",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: primaryBlue,
                      ),
                    ),
                    IconButton(
                      onPressed: () => _showAddItemDialog(
                        context,
                        "Add Cause",
                        "Enter a new cause you're interested in:",
                        (newCause) {
                          setDialogState(() {
                            if (!editableCauses.contains(newCause)) {
                              editableCauses.add(newCause);
                            }
                          });
                        },
                      ),
                      icon: const Icon(Icons.add_circle, color: primaryGreen),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: editableCauses
                      .map((cause) => Chip(
                            label: Text(cause),
                            backgroundColor: primaryGreen.withOpacity(0.2),
                            labelStyle: const TextStyle(color: primaryBlue),
                            deleteIcon: const Icon(Icons.close,
                                size: 16, color: primaryBlue),
                            onDeleted: () {
                              setDialogState(() {
                                editableCauses.remove(cause);
                              });
                            },
                          ))
                      .toList(),
                ),
                const SizedBox(height: 20),

                // Skills Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "My Skills",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: primaryBlue,
                      ),
                    ),
                    IconButton(
                      onPressed: () => _showAddItemDialog(
                        context,
                        "Add Skill",
                        "Enter a new skill you have:",
                        (newSkill) {
                          setDialogState(() {
                            if (!editableSkills.contains(newSkill)) {
                              editableSkills.add(newSkill);
                            }
                          });
                        },
                      ),
                      icon: const Icon(Icons.add_circle, color: primaryGreen),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: editableSkills
                      .map((skill) => Chip(
                            label: Text(skill),
                            backgroundColor: primaryGreen.withOpacity(0.2),
                            labelStyle: const TextStyle(color: primaryBlue),
                            deleteIcon: const Icon(Icons.close,
                                size: 16, color: primaryBlue),
                            onDeleted: () {
                              setDialogState(() {
                                editableSkills.remove(skill);
                              });
                            },
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Cancel", style: TextStyle(color: primaryBlue)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primaryGreen),
              onPressed: () async {
                final uid = FirebaseAuth.instance.currentUser?.uid;
                if (uid == null) return;

                try {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(uid)
                      .update({
                    'fullName': nameController.text.trim(),
                    'bio': bioController.text.trim(),
                    'causes': editableCauses,
                    'skills': editableSkills,
                    'updatedAt': Timestamp.now(),
                  });

                  // Update local state
                  await fetchUserInfo();

                  if (mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Profile updated successfully"),
                        backgroundColor: primaryGreen,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Error updating profile: $e"),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              child: const Text("Save", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddItemDialog(
      BuildContext context, String title, String hint, Function(String) onAdd) {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: primaryBackground,
        title: Text(title, style: const TextStyle(color: primaryBlue)),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: primaryBlue.withOpacity(0.6)),
            focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: primaryGreen),
            ),
          ),
          style: const TextStyle(color: primaryBlue),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel", style: TextStyle(color: primaryBlue)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: primaryGreen),
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) {
                onAdd(text);
                Navigator.of(context).pop();
              }
            },
            child: const Text("Add", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: primaryBackground,
        title: const Text(
          "Delete Account",
          style: TextStyle(color: primaryBlue),
        ),
        content: const Text(
          "Are you sure you want to delete your account? This action cannot be undone.",
          style: TextStyle(color: primaryBlue),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel", style: TextStyle(color: primaryBlue)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              final user = FirebaseAuth.instance.currentUser;

              // Delete user's profile picture from Storage if it exists
              if (userData?['profilePicture'] != null) {
                try {
                  final storageRef = FirebaseStorage.instance
                      .refFromURL(userData!['profilePicture']);
                  await storageRef.delete();
                } catch (e) {
                  print("Error deleting profile picture: $e");
                }
              }

              // Delete user document from Firestore
              if (user?.uid != null) {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user!.uid)
                    .delete();
              }

              // Delete the user account
              await user?.delete();

              if (!mounted) return;
              Navigator.of(context).popUntil((route) => route.isFirst);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Account deleted successfully"),
                  backgroundColor: primaryGreen,
                ),
              );
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showDeleteEventDialog(String eventId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: primaryBackground,
        title: const Text(
          "Delete Event",
          style: TextStyle(color: primaryBlue),
        ),
        content: const Text(
          "Are you sure you want to delete this event? This action cannot be undone.",
          style: TextStyle(color: primaryBlue),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel", style: TextStyle(color: primaryBlue)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              // Delete the event from Firestore
              await FirebaseFirestore.instance
                  .collection('events')
                  .doc(eventId)
                  .delete();

              // Refresh the event count
              await fetchUserEventCount();

              if (!mounted) return;
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Event deleted successfully"),
                  backgroundColor: primaryGreen,
                ),
              );
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showEditEventDialog(Map<String, dynamic> event) {
    final titleController = TextEditingController(text: event['title']);
    final descriptionController =
        TextEditingController(text: event['description']);
    final locationController = TextEditingController(text: event['location']);

    DateTime selectedDate = event['date'] is Timestamp
        ? (event['date'] as Timestamp).toDate()
        : DateTime.now();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: primaryBackground,
        title: const Text(
          "Edit Event",
          style: TextStyle(color: primaryBlue),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: "Event Title",
                  labelStyle: TextStyle(color: primaryBlue),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: primaryGreen),
                  ),
                ),
                style: const TextStyle(color: primaryBlue),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descriptionController,
                decoration: const InputDecoration(
                  labelText: "Description",
                  labelStyle: TextStyle(color: primaryBlue),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: primaryGreen),
                  ),
                ),
                style: const TextStyle(color: primaryBlue),
                maxLines: 3,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: locationController,
                decoration: const InputDecoration(
                  labelText: "Location",
                  labelStyle: TextStyle(color: primaryBlue),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: primaryGreen),
                  ),
                ),
                style: const TextStyle(color: primaryBlue),
              ),
              const SizedBox(height: 15),
              ListTile(
                title: Text(
                  "Date: ${_formatEventDate(Timestamp.fromDate(selectedDate))}",
                  style: const TextStyle(color: primaryBlue),
                ),
                trailing: const Icon(Icons.calendar_today, color: primaryGreen),
                onTap: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null && picked != selectedDate) {
                    selectedDate = picked;
                    // Rebuild dialog to show new date (simplified approach)
                    Navigator.of(context).pop();
                    _showEditEventDialog({
                      ...event,
                      'title': titleController.text,
                      'description': descriptionController.text,
                      'location': locationController.text,
                      'date': Timestamp.fromDate(selectedDate),
                    });
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel", style: TextStyle(color: primaryBlue)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: primaryGreen),
            onPressed: () async {
              // Update the event in Firestore
              await FirebaseFirestore.instance
                  .collection('events')
                  .doc(event['id'])
                  .update({
                'title': titleController.text,
                'description': descriptionController.text,
                'location': locationController.text,
                'date': Timestamp.fromDate(selectedDate),
                'updatedAt': Timestamp.now(),
              });

              if (!mounted) return;
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Event updated successfully"),
                  backgroundColor: primaryGreen,
                ),
              );
            },
            child: const Text("Save", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _navigateToEventDetails(Map<String, dynamic> event) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EventDetailPage(
          eventId: event['id'],
          eventTitle: event['title'] ?? 'Untitled Event',
          eventDate: event['date']?.toString() ?? '',
          eventLocation: event['location'] ?? '',
          eventDescription: event['description'] ?? '',
          imageUrl: event['imageUrl'],
          skills: event['skills']?.cast<String>(),
          onRsvpComplete: () {
            // This will be called when RSVP is completed
            fetchRsvpEvents();
          },
        ),
      ),
    );
  }

  String _formatEventDate(dynamic date) {
    if (date is Timestamp) {
      final dateTime = date.toDate();
      return '${dateTime.day} ${_monthName(dateTime.month)}, ${dateTime.year}';
    }
    return 'No date';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: primaryBackground,
      body: SafeArea(
        child: userData == null
            ? const Center(
                child: CircularProgressIndicator(color: primaryGreen),
              )
            : Column(
                children: [
                  _buildHeader(),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        _buildStatsCard(),
                        const SizedBox(height: 20),
                        _buildCausesSection(),
                        const SizedBox(height: 20),
                        _buildSkillsSection(),
                        const SizedBox(height: 20),
                        _buildPastEventsSection(),
                        const SizedBox(height: 20),
                        _buildUpcomingEventsSection(),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      color: primaryBackground,
      child: Row(
        children: [
          Stack(
            children: [
              GestureDetector(
                onTap: _isUploadingImage ? null : _updateProfilePicture,
                child: CircleAvatar(
                  radius: 35,
                  backgroundColor: primaryGreen.withOpacity(0.2),
                  backgroundImage: !_isUploadingImage
                      ? (_profileImage != null
                          ? FileImage(_profileImage!)
                          : (userData?['profilePicture'] != null
                                  ? NetworkImage(userData!['profilePicture'])
                                  : const AssetImage(
                                      'assets/default_profile.png'))
                              as ImageProvider)
                      : null,
                  child: _isUploadingImage
                      ? const CircularProgressIndicator(
                          color: primaryGreen,
                          strokeWidth: 3,
                        )
                      : null,
                ),
              ),
              if (!_isUploadingImage)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: primaryGreen,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.add_a_photo, size: 18),
                      onPressed: _updateProfilePicture,
                      color: Colors.white,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userData?['fullName'] ?? 'Unknown User',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'GT Ultra',
                    color: primaryBlue,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Joined ${_formatJoinDate(userData?['createdAt'])}',
                  style: TextStyle(
                    color: primaryBlue.withOpacity(0.7),
                    fontSize: 14,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: primaryBlue),
            onSelected: (value) async {
              if (value == 'edit') {
                _showEditProfileDialog();
              } else if (value == 'logout') {
                await FirebaseAuth.instance.signOut();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Logged out successfully"),
                      backgroundColor: primaryGreen,
                    ),
                  );
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                        builder: (context) => const LoginScreen()),
                    (route) => false,
                  );
                }
              } else if (value == 'delete') {
                _showDeleteConfirmationDialog();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child:
                    Text('Edit Profile', style: TextStyle(color: primaryBlue)),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Text('Log Out', style: TextStyle(color: primaryBlue)),
              ),
              const PopupMenuItem(
                value: 'delete',
                child:
                    Text('Delete Account', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatJoinDate(dynamic timestamp) {
    if (timestamp is Timestamp) {
      final date = timestamp.toDate();
      return '${_monthName(date.month)} ${date.year}';
    }
    return 'Unknown';
  }

  static String _monthName(int month) {
    const months = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return months[month];
  }

  Widget _buildStatsCard() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
      decoration: BoxDecoration(
        color: primaryBlue,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: primaryBlue.withOpacity(0.2),
            spreadRadius: 0,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatColumn(label: 'Events', value: '$totalEvents'),
          _StatColumn(label: 'Skills', value: '$totalSkills'),
          _StatColumn(label: 'Causes', value: '$totalCauses'),
        ],
      ),
    );
  }

  Widget _buildCausesSection() {
    final causes = List<String>.from(userData?['causes'] ?? []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'My Causes',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            fontFamily: 'GT Ultra',
            color: primaryBlue,
          ),
        ),
        const SizedBox(height: 12),
        causes.isEmpty
            ? Container(
                padding: const EdgeInsets.symmetric(vertical: 20),
                alignment: Alignment.center,
                child: Text(
                  'No causes added yet.\nEdit your profile to add causes!',
                  style: TextStyle(
                    fontSize: 14,
                    color: primaryBlue.withOpacity(0.6),
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                ),
              )
            : Wrap(
                spacing: 10,
                runSpacing: 10,
                children: causes.map((cause) => _customChip(cause)).toList(),
              ),
      ],
    );
  }

  Widget _buildSkillsSection() {
    final skills = List<String>.from(userData?['skills'] ?? []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'My Skills',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            fontFamily: 'GT Ultra',
            color: primaryBlue,
          ),
        ),
        const SizedBox(height: 12),
        skills.isEmpty
            ? Container(
                padding: const EdgeInsets.symmetric(vertical: 20),
                alignment: Alignment.center,
                child: Text(
                  'No skills added yet.\nEdit your profile to add skills!',
                  style: TextStyle(
                    fontSize: 14,
                    color: primaryBlue.withOpacity(0.6),
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                ),
              )
            : Wrap(
                spacing: 10,
                runSpacing: 10,
                children: skills.map((skill) => _customChip(skill)).toList(),
              ),
      ],
    );
  }

  Widget _buildPastEventsSection() {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return const SizedBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'My Events',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            fontFamily: 'GT Ultra',
            color: primaryBlue,
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('events')
              .where('userId', isEqualTo: userId)
              .orderBy('createdAt', descending: true)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: primaryGreen),
              );
            }
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 20),
                alignment: Alignment.center,
                child: Text(
                  'No events posted yet.\nClick the "+" button to post an event!',
                  style: TextStyle(
                    fontSize: 16,
                    color: primaryBlue.withOpacity(0.6),
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                ),
              );
            }

            final events = snapshot.data!.docs;
            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: events.length,
              itemBuilder: (context, index) {
                final event = events[index].data() as Map<String, dynamic>;
                // Add the document ID to the event data
                final eventWithId = Map<String, dynamic>.from(event);
                eventWithId['id'] = events[index].id;

                return _buildEventItem(
                  eventWithId,
                  onTap: () => _navigateToEventDetails(eventWithId),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildEventItem(Map<String, dynamic> event, {VoidCallback? onTap}) {
    final title = event['title'] ?? 'Untitled Event';
    final date = event['date'] is Timestamp
        ? (event['date'] as Timestamp).toDate()
        : DateTime.now();

    final formattedDate = '${date.day} ${_monthName(date.month)}, ${date.year}';
    final isUserEvent =
        event['userId'] == FirebaseAuth.instance.currentUser?.uid;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: primaryGreen.withOpacity(0.3)),
          boxShadow: [
            BoxShadow(
              color: primaryGreen.withOpacity(0.1),
              spreadRadius: 0,
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: primaryBlue,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formattedDate,
                    style: TextStyle(
                      color: primaryBlue.withOpacity(0.7),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            // Only show edit/delete options if the event belongs to the user
            if (isUserEvent)
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: primaryGreen),
                    onPressed: () => _showEditEventDialog(event),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _showDeleteEventDialog(event['id']),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpcomingEventsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Upcoming Events',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            fontFamily: 'GT Ultra',
            color: primaryBlue,
          ),
        ),
        const SizedBox(height: 12),
        rsvpEvents.isEmpty
            ? Container(
                padding: const EdgeInsets.symmetric(vertical: 20),
                alignment: Alignment.center,
                child: Text(
                  'You have not RSVP\'d to any upcoming events.',
                  style: TextStyle(
                    fontSize: 16,
                    color: primaryBlue.withOpacity(0.6),
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                ),
              )
            : Column(
                children: rsvpEvents
                    .map((event) => _buildEventItem(
                          event,
                          onTap: () => _navigateToEventDetails(event),
                        ))
                    .toList(),
              ),
      ],
    );
  }

  Widget _customChip(String label) {
    return Chip(
      label: Text(label),
      backgroundColor: primaryGreen,
      labelStyle: const TextStyle(
        color: Colors.white,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String label;
  final String value;

  const _StatColumn({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontFamily: 'Inter',
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.white,
            fontFamily: 'Inter',
          ),
        ),
      ],
    );
  }
}
