// ignore_for_file: avoid_print, use_build_context_synchronously, deprecated_member_use

import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:handson/services/firebase_service.dart';
import 'home.dart';

class Suggestion {
  final String placeId;
  final String description;

  Suggestion(this.placeId, this.description);

  @override
  String toString() {
    return 'Suggestion{placeId: $placeId, description: $description}';
  }
}

class PostPage extends StatefulWidget {
  const PostPage({super.key});

  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  File? _coverPhoto;
  final picker = ImagePicker();

  final _titleController = TextEditingController();
  final _orgController = TextEditingController();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  DateTime? _selectedDateTime;

  final List<String> _allSkills = [
    'Graphic Design',
    'Fundraising',
    'Training',
    'Event Planning',
    'Communications'
  ];

  final List<String> _selectedSkills = [];
  List<Suggestion> _locationSuggestions = [];
  bool _showLocationSuggestions = false;
  Timer? _debounceTimer;
  final FocusNode _locationFocusNode = FocusNode();

  final String _googleMapsApiKey = 'AIzaSyDmqhzlSlOFf6zMQbqUueqn6B9znJ3Vqx4';
  late String _sessionToken;
  final http.Client _client = http.Client();

  @override
  void initState() {
    super.initState();
    // Generate a unique session token for this autocomplete session
    _sessionToken = _generateSessionToken();

    // Add listener to the location controller
    _locationController.addListener(_onLocationChanged);

    // Listen to focus changes
    _locationFocusNode.addListener(() {
      if (!_locationFocusNode.hasFocus) {
        // Hide suggestions when field loses focus
        setState(() {
          _showLocationSuggestions = false;
        });
      }
    });
  }

  String _generateSessionToken() {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    Random rnd = Random();
    return String.fromCharCodes(Iterable.generate(
        32, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
  }

  @override
  void dispose() {
    // Clean up
    _debounceTimer?.cancel();
    _locationController.removeListener(_onLocationChanged);
    _titleController.dispose();
    _orgController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    _locationFocusNode.dispose();
    _client.close(); // Close the HTTP client
    super.dispose();
  }

  void _onLocationChanged() {
    final query = _locationController.text;

    // Cancel previous timer
    _debounceTimer?.cancel();

    // Start new timer for debouncing
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _searchLocations(query);
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await picker.pickImage(source: source);
    if (picked != null) {
      setState(() {
        _coverPhoto = File(picked.path);
      });
    }
  }

  Future<List<Suggestion>> fetchSuggestions(String input, String lang) async {
    if (input.isEmpty) return [];

    final encodedInput = Uri.encodeComponent(input);
    final request =
        'https://maps.googleapis.com/maps/api/place/autocomplete/json?input=$encodedInput&types=establishment|geocode&language=$lang&key=$_googleMapsApiKey&sessiontoken=$_sessionToken';

    try {
      final response = await _client.get(Uri.parse(request));

      if (response.statusCode == 200) {
        final result = json.decode(response.body);

        if (result['status'] == 'OK') {
          // Compose suggestions in a list
          return result['predictions']
              .map<Suggestion>(
                  (p) => Suggestion(p['place_id'], p['description']))
              .toList();
        }

        if (result['status'] == 'ZERO_RESULTS') {
          return [];
        }

        throw Exception(result['error_message'] ?? 'Unknown error occurred');
      } else {
        throw Exception(
            'Failed to fetch suggestions: HTTP ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching suggestions: $e');
      return [];
    }
  }

  Future<void> _searchLocations(String query) async {
    if (query.isEmpty) {
      setState(() {
        _locationSuggestions = [];
        _showLocationSuggestions = false;
      });
      return;
    }

    try {
      final suggestions = await fetchSuggestions(query, 'en');

      if (mounted) {
        setState(() {
          _locationSuggestions = suggestions;
          _showLocationSuggestions =
              suggestions.isNotEmpty && _locationFocusNode.hasFocus;
        });
      }
    } catch (e) {
      debugPrint('Location search error: $e');
      if (mounted) {
        setState(() {
          _locationSuggestions = [];
          _showLocationSuggestions = false;
        });
      }
    }
  }

  void _selectLocation(String description) {
    setState(() {
      _locationController.text = description;
      _showLocationSuggestions = false;
      _locationSuggestions = [];
    });
    _locationFocusNode.unfocus(); // Hide keyboard

    // Generate a new session token for the next search session
    _sessionToken = _generateSessionToken();
  }

  Future<void> _submitForm() async {
    if (_coverPhoto == null ||
        _titleController.text.isEmpty ||
        _orgController.text.isEmpty ||
        _locationController.text.isEmpty ||
        _selectedDateTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please complete all fields')),
      );
      return;
    }

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Uploading... Please wait')),
      );

      print('DEBUG: Starting form submission');
      print('DEBUG: Cover photo path: ${_coverPhoto?.path}');

      final imageUrl =
          await FirebaseService.uploadImageToStorage(_coverPhoto!, 'events');
      print('DEBUG: Successfully uploaded image, URL: $imageUrl');

      final coords = await _getLatLngFromAddress(_locationController.text);
      if (coords == null) throw "Location not found";

      final lat = coords['lat'];
      final lng = coords['lng'];

      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw "User not authenticated";

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      print('DEBUG: User data from profile: ${userDoc.data()}');
      final phoneNumber = userDoc.data()?['phoneNumber'] as String?;
      print('DEBUG: Found phone number in profile: $phoneNumber');

      if (phoneNumber == null || phoneNumber.isEmpty) {
        throw "Please add a phone number to your profile first";
      }

      final eventData = {
        'title': _titleController.text.trim(),
        'organization': _orgController.text.trim(),
        'location': _locationController.text.trim(),
        'description': _descriptionController.text.trim(),
        'date': _selectedDateTime,
        'imageUrl': imageUrl,
        'latitude': lat,
        'longitude': lng,
        'skills': _selectedSkills,
        'createdAt': DateTime.now(),
        'userId': user.uid,
        'organizerPhone': phoneNumber,
      };
      print('DEBUG: Saving event with data: $eventData');

      await FirebaseService.saveEventToFirestore(eventData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Event posted successfully!')),
        );

        setState(() {
          _coverPhoto = null;
          _titleController.clear();
          _orgController.clear();
          _locationController.clear();
          _descriptionController.clear();
          _selectedDateTime = null;
          _selectedSkills.clear();
        });

        // Navigate back to home screen
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const HomeScreen()),
        );
      }
    } catch (e) {
      print('DEBUG: Error in _submitForm: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Failed to post event. Please try again.')),
        );
      }
    }
  }

  Future<Map<String, double>?> _getLatLngFromAddress(String address) async {
    final encodedAddress = Uri.encodeComponent(address);
    final url =
        'https://maps.googleapis.com/maps/api/geocode/json?address=$encodedAddress&key=$_googleMapsApiKey';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'OK' && data['results'].isNotEmpty) {
          final location = data['results'][0]['geometry']['location'];
          return {
            'lat': location['lat'],
            'lng': location['lng'],
          };
        } else {
          debugPrint('Geocoding failed: ${data['status']}');
          return null;
        }
      } else {
        debugPrint('Geocoding HTTP error: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      debugPrint('Geocoding error: $e');
      return null;
    }
  }

  void _toggleSkill(String skill) {
    setState(() {
      if (_selectedSkills.contains(skill)) {
        _selectedSkills.remove(skill);
      } else {
        _selectedSkills.add(skill);
      }
    });
  }

  Widget _buildSkillChips() {
    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      children: _allSkills.map((skill) {
        final isSelected = _selectedSkills.contains(skill);
        return ChoiceChip(
          label: Text(skill),
          selected: isSelected,
          onSelected: (_) => _toggleSkill(skill),
          selectedColor: const Color(0xff22577a),
          backgroundColor: const Color(0xfffdfeff),
          labelStyle: TextStyle(
            color:
                isSelected ? const Color(0xfffdfeff) : const Color(0xff22577a),
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: isSelected
                  ? const Color(0xff57cc99)
                  : const Color(0xff22577a),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLocationField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Text field
        TextField(
          controller: _locationController,
          focusNode: _locationFocusNode,
          decoration: _inputStyle("e.g. Legon Campus").copyWith(
            suffixIcon: _locationController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Colors.grey),
                    onPressed: () {
                      _locationController.clear();
                      setState(() {
                        _showLocationSuggestions = false;
                        _locationSuggestions = [];
                      });
                    },
                  )
                : const Icon(Icons.location_on, color: Color(0xff57cc99)),
          ),
          onTap: () {
            // Show suggestions if there are any when tapping the field
            if (_locationSuggestions.isNotEmpty) {
              setState(() {
                _showLocationSuggestions = true;
              });
            }
          },
        ),

        // Suggestions container - directly below the text field
        if (_showLocationSuggestions && _locationSuggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: const Color(0xfffdfeff),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            constraints: const BoxConstraints(maxHeight: 200),
            child: Material(
              color: Colors.transparent,
              child: ListView.separated(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: _locationSuggestions.length,
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  color: Colors.grey.shade200,
                  indent: 16,
                  endIndent: 16,
                ),
                itemBuilder: (context, index) {
                  final suggestion = _locationSuggestions[index];
                  return InkWell(
                    onTap: () => _selectLocation(suggestion.description),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on,
                            color: Color(0xff57cc99),
                            size: 18,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              suggestion.description,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xff22577a),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLabel(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: Color(0xff22577a),
          ),
        ),
      );

  InputDecoration _inputStyle(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: const Color(0xfffdfeff),
        hintStyle: const TextStyle(color: Colors.grey),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xff57cc99), width: 2),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Hide location suggestions when tapping outside
        if (_showLocationSuggestions) {
          setState(() {
            _showLocationSuggestions = false;
          });
        }
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        backgroundColor: const Color(0xfffdfeff),
        appBar: AppBar(
          backgroundColor: const Color(0xff22577a),
          foregroundColor: const Color(0xfffdfeff),
          elevation: 0,
          title: const Text(
            'Post New Event',
            style: TextStyle(
              fontFamily: 'GT Ultra',
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildLabel("Cover Photo"),
              GestureDetector(
                onTap: () => _pickImage(ImageSource.gallery),
                child: Container(
                  height: 180,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(16),
                    image: _coverPhoto != null
                        ? DecorationImage(
                            image: FileImage(_coverPhoto!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: _coverPhoto == null
                      ? const Center(
                          child: Text(
                            "Tap to upload or take a photo",
                            style: TextStyle(color: Colors.black54),
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text("Take Photo"),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xff22577a),
                      side: const BorderSide(color: Color(0xff57cc99)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text("Upload"),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xff22577a),
                      side: const BorderSide(color: Color(0xff57cc99)),
                    ),
                  ),
                ],
              ),
              _buildLabel("Event Title"),
              TextField(
                controller: _titleController,
                decoration: _inputStyle("e.g. Coding Bootcamp"),
              ),
              _buildLabel("Organization"),
              TextField(
                controller: _orgController,
                decoration: _inputStyle("e.g. TechForChange"),
              ),
              _buildLabel("Location"),
              _buildLocationField(),
              _buildLabel("Event Description"),
              TextField(
                controller: _descriptionController,
                decoration: _inputStyle("Describe the event in detail"),
                maxLines: 5,
              ),
              _buildLabel("Date & Time"),
              GestureDetector(
                onTap: _selectDateTime,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xfffdfeff),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _selectedDateTime == null
                              ? "Select date and time"
                              : _formatDateTime(_selectedDateTime!),
                          style: TextStyle(
                            fontSize: 16,
                            color: _selectedDateTime == null
                                ? Colors.grey
                                : const Color(0xff22577a),
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.event,
                        color: Color(0xff57cc99),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              _buildLabel("Skills Needed"),
              _buildSkillChips(),
              const SizedBox(height: 30),
              Center(
                child: ElevatedButton.icon(
                  onPressed: _submitForm,
                  icon: const Icon(Icons.send),
                  label: const Text("Post Event"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xfffdfeff),
                    foregroundColor: const Color(0xff22577a),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 36, vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20), // Extra space at bottom
            ],
          ),
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    // Format: "Mon, Dec 25, 2023 at 2:30 PM"
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    const weekdays = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    final weekday = weekdays[dateTime.weekday];
    final month = months[dateTime.month];
    final day = dateTime.day;
    final year = dateTime.year;

    final hour = dateTime.hour;
    final minute = dateTime.minute;
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final displayMinute = minute.toString().padLeft(2, '0');

    return '$weekday, $month $day, $year at $displayHour:$displayMinute $period';
  }

  Future<void> _selectDateTime() async {
    final now = DateTime.now();

    // First, pick the date
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime ?? now,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xff57cc99),
              onPrimary: Color(0xfffdfeff),
              surface: Color(0xfffdfeff),
              onSurface: Color(0xff22577a),
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null) {
      // Then, pick the time
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: _selectedDateTime != null
            ? TimeOfDay.fromDateTime(_selectedDateTime!)
            : TimeOfDay.now(),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: Color(0xff57cc99),
                onPrimary: Color(0xfffdfeff),
                surface: Color(0xfffdfeff),
                onSurface: Color(0xff22577a),
              ),
            ),
            child: child!,
          );
        },
      );

      if (pickedTime != null) {
        // Combine date and time
        final combinedDateTime = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
          pickedTime.hour,
          pickedTime.minute,
        );

        setState(() {
          _selectedDateTime = combinedDateTime;
        });
      }
    }
  }
}
