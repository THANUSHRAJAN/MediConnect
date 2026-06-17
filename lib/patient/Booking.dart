import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'dart:async';

class FindDoctorsPage extends StatefulWidget {
  @override
  _FindDoctorsPageState createState() => _FindDoctorsPageState();
}

class _FindDoctorsPageState extends State<FindDoctorsPage> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  bool isLoading = true;
  bool isBooking = false;
  String? userId;

  // List of doctors
  List<Map<String, dynamic>> allDoctors = [];
  List<Map<String, dynamic>> filteredDoctors = [];

  // Selected doctor and slot
  Map<String, dynamic>? selectedDoctor;
  Map<String, dynamic>? selectedSlot;

  // Search controller
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Filter options
  String selectedSpecialization = 'All';
  List<String> specializations = ['All'];

  // Payment related
  String selectedPaymentMethod = 'card'; // 'card' or 'upi'
  final TextEditingController cardNumberController = TextEditingController();
  final TextEditingController cardExpiryController = TextEditingController();
  final TextEditingController cardCvvController = TextEditingController();
  final TextEditingController cardNameController = TextEditingController();
  final TextEditingController upiIdController = TextEditingController();

  // Booking step
  int bookingStep = 1; // 1: select doctor, 2: select slot, 3: payment

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final Color primaryBlue = Color(0xFF2A6EBB);
  final Color secondaryTeal = Color(0xFF4ECDC4);
  final Color backgroundColor = Color(0xFFF8FAFC);
  final Color darkText = Color(0xFF1A365D);

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 800),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _animationController.forward();

    _getCurrentUser();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _animationController.dispose();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    cardNumberController.dispose();
    cardExpiryController.dispose();
    cardCvvController.dispose();
    cardNameController.dispose();
    upiIdController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.toLowerCase();
      _filterDoctors();
    });
  }

  void _filterDoctors() {
    filteredDoctors = allDoctors.where((doctor) {
      // Search filter
      bool matchesSearch = _searchQuery.isEmpty ||
          (doctor['name'] ?? '').toLowerCase().contains(_searchQuery) ||
          (doctor['specialist'] ?? '').toLowerCase().contains(_searchQuery) ||
          (doctor['hospital'] ?? '').toLowerCase().contains(_searchQuery) ||
          (doctor['location'] ?? '').toLowerCase().contains(_searchQuery);

      // Specialization filter
      bool matchesSpecialization = selectedSpecialization == 'All' ||
          (doctor['specialist'] ?? '') == selectedSpecialization;

      return matchesSearch && matchesSpecialization;
    }).toList();
  }

  Future<void> _getCurrentUser() async {
    User? user = _auth.currentUser;
    if (user != null) {
      setState(() {
        userId = user.uid;
      });
      await _fetchDoctors();
    }
  }

  Future<void> _fetchDoctors() async {
    setState(() {
      isLoading = true;
    });

    try {
      // Fetch all doctors from doctorinfo node
      DatabaseEvent event = await _database.child('doctorinfo').once();
      DataSnapshot snapshot = event.snapshot;

      if (snapshot.value != null) {
        Map<dynamic, dynamic> doctorsMap = snapshot.value as Map<dynamic, dynamic>;

        Set<String> specSet = {'All'};

        allDoctors = doctorsMap.entries.map((entry) {
          Map<String, dynamic> doctorData = Map<String, dynamic>.from(entry.value);
          doctorData['doctorId'] = entry.key;

          // Add to specializations set
          if (doctorData['specialist'] != null) {
            specSet.add(doctorData['specialist']);
          }

          // Process time slots to include booking status
          if (doctorData['timeSlots'] != null) {
            List<dynamic> slots = doctorData['timeSlots'] as List;
            doctorData['timeSlots'] = slots.map((slot) {
              Map<String, dynamic> slotData = Map<String, dynamic>.from(slot);
              slotData['isBooked'] = false; // Default not booked
              slotData['bookedBy'] = null;
              return slotData;
            }).toList();
          }

          return doctorData;
        }).toList();

        setState(() {
          specializations = specSet.toList();
          filteredDoctors = List.from(allDoctors);
        });

        // Now check for booked slots
        await _checkBookedSlots();
      }
    } catch (e) {
      print("Error fetching doctors: $e");
      _showSnackBar('Error loading doctors', Colors.red);
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _checkBookedSlots() async {
    try {
      // Fetch all appointments to check booked slots
      DatabaseEvent event = await _database.child('appointments').once();
      DataSnapshot snapshot = event.snapshot;

      if (snapshot.value != null) {
        Map<dynamic, dynamic> appointments = snapshot.value as Map<dynamic, dynamic>;

        // Mark slots as booked
        for (var doctor in allDoctors) {
          String doctorId = doctor['doctorId'];

          for (var slot in doctor['timeSlots']) {
            String slotId = slot['id'];

            // Check if this slot is booked
            bool isBooked = appointments.values.any((appt) {
              return appt['doctorId'] == doctorId &&
                  appt['slotId'] == slotId &&
                  appt['status'] != 'cancelled';
            });

            if (isBooked) {
              slot['isBooked'] = true;
            }
          }
        }

        // Refresh filtered list
        _filterDoctors();
      }
    } catch (e) {
      print("Error checking booked slots: $e");
    }
  }

  Future<void> _bookAppointment() async {
    if (selectedDoctor == null || selectedSlot == null) {
      _showSnackBar('Please select doctor and slot', Colors.orange);
      return;
    }

    if (selectedPaymentMethod == 'card') {
      if (cardNumberController.text.isEmpty ||
          cardExpiryController.text.isEmpty ||
          cardCvvController.text.isEmpty ||
          cardNameController.text.isEmpty) {
        _showSnackBar('Please fill all card details', Colors.orange);
        return;
      }
    } else if (selectedPaymentMethod == 'upi') {
      if (upiIdController.text.isEmpty) {
        _showSnackBar('Please enter UPI ID', Colors.orange);
        return;
      }
    }

    setState(() {
      isBooking = true;
    });

    try {
      String appointmentId = _database.child('appointments').push().key!;

      // Create appointment data
      Map<String, dynamic> appointmentData = {
        'appointmentId': appointmentId,
        'patientId': userId,
        'doctorId': selectedDoctor!['doctorId'],
        'doctorName': selectedDoctor!['name'],
        'doctorSpecialist': selectedDoctor!['specialist'],
        'slotId': selectedSlot!['id'],
        'slotStart': selectedSlot!['startFormatted'],
        'slotEnd': selectedSlot!['endFormatted'],
        'slotDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'fees': selectedDoctor!['fees'],
        'paymentMethod': selectedPaymentMethod,
        'paymentStatus': 'completed',
        'status': 'confirmed',
        'bookingTime': DateTime.now().toIso8601String(),
        'hospitalName': selectedDoctor!['hospital'],
        'doctorLocation': selectedDoctor!['location'],
      };

      // Save appointment
      await _database.child('appointments').child(appointmentId).set(appointmentData);

      // Also save to patient's appointments for easy access
      await _database.child('patient_appointments').child(userId!).child(appointmentId).set(appointmentData);

      // Mark slot as booked in doctor's timeSlots (optional - you might want to update the actual slot)
      // This is useful for real-time slot locking
      await _database.child('booked_slots').child(selectedDoctor!['doctorId']).child(selectedSlot!['id']).set({
        'bookedBy': userId,
        'bookedAt': DateTime.now().toIso8601String(),
        'appointmentId': appointmentId,
      });

      _showSuccessDialog();

    } catch (e) {
      print("Error booking appointment: $e");
      _showSnackBar('Error booking appointment', Colors.red);
    } finally {
      setState(() {
        isBooking = false;
      });
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Column(
            children: [
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check_circle_rounded, color: Colors.green, size: 48),
              ),
              SizedBox(height: 16),
              Text('Booking Confirmed!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Your appointment has been booked successfully.'),
              SizedBox(height: 16),
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: primaryBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text('Dr. ${selectedDoctor!['name']}', style: TextStyle(fontWeight: FontWeight.w600)),
                    Text('${selectedSlot!['startFormatted']} - ${selectedSlot!['endFormatted']}'),
                    Text('Fee: ₹${selectedDoctor!['fees']}', style: TextStyle(color: primaryBlue)),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _resetBooking();
              },
              child: Text('Done'),
            ),
          ],
        );
      },
    );
  }

  void _resetBooking() {
    setState(() {
      bookingStep = 1;
      selectedDoctor = null;
      selectedSlot = null;
      cardNumberController.clear();
      cardExpiryController.clear();
      cardCvvController.clear();
      cardNameController.clear();
      upiIdController.clear();
    });
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  String _getSpecializationIcon(String? spec) {
    switch (spec?.toLowerCase()) {
      case 'general': return '👨‍⚕️';
      case 'cardiologist': return '❤️';
      case 'dermatologist': return '🧴';
      case 'pediatrician': return '👶';
      case 'orthopedic': return '🦴';
      case 'neurologist': return '🧠';
      case 'ophthalmologist': return '👁️';
      case 'dentist': return '🦷';
      default: return '👨‍⚕️';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,

      body: isLoading
          ? Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(primaryBlue),
        ),
      )
          : bookingStep == 1
          ? _buildDoctorList()
          : bookingStep == 2
          ? _buildSlotSelection()
          : _buildPaymentPage(),
    );
  }

  Widget _buildDoctorList() {
    return Column(
      children: [
        // Search and Filter Bar
        Container(
          color: Colors.white,
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              // Search Bar
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: _searchQuery.isNotEmpty ? primaryBlue : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by name, specialization, hospital...',
                    hintStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
                    prefixIcon: Icon(Icons.search_rounded, color: primaryBlue),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                      icon: Icon(Icons.clear_rounded, color: Colors.grey[500]),
                      onPressed: () => _searchController.clear(),
                    )
                        : null,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              SizedBox(height: 12),

              // Specialization Filter
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: specializations.map((spec) {
                    bool isSelected = selectedSpecialization == spec;
                    return Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(spec),
                        selected: isSelected,
                        onSelected: (selected) {
                          setState(() {
                            selectedSpecialization = spec;
                            _filterDoctors();
                          });
                        },
                        backgroundColor: Colors.grey[100],
                        selectedColor: primaryBlue.withOpacity(0.1),
                        checkmarkColor: primaryBlue,
                        labelStyle: TextStyle(
                          color: isSelected ? primaryBlue : Colors.grey[700],
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),

        // Results Count
        if (_searchQuery.isNotEmpty || selectedSpecialization != 'All')
          Container(
            color: Colors.white,
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Text(
                  'Found ${filteredDoctors.length} doctor${filteredDoctors.length != 1 ? 's' : ''}',
                  style: TextStyle(color: primaryBlue, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),

        // Doctor List
        Expanded(
          child: filteredDoctors.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_off_rounded, size: 80, color: Colors.grey[300]),
                SizedBox(height: 16),
                Text('No doctors found', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                Text('Try different search terms', style: TextStyle(color: Colors.grey[500])),
              ],
            ),
          )
              : ListView.builder(
            padding: EdgeInsets.all(16),
            itemCount: filteredDoctors.length,
            itemBuilder: (context, index) {
              final doctor = filteredDoctors[index];
              return _buildDoctorCard(doctor);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDoctorCard(Map<String, dynamic> doctor) {
    return GestureDetector(
      onTap: () {
        setState(() {
          selectedDoctor = doctor;
          bookingStep = 2;
        });
      },
      child: Container(
        margin: EdgeInsets.only(bottom: 16),
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primaryBlue.withOpacity(0.1), secondaryTeal.withOpacity(0.1)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Text(
                      _getSpecializationIcon(doctor['specialist']),
                      style: TextStyle(fontSize: 32),
                    ),
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dr. ${doctor['name'] ?? ''}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: darkText,
                        ),
                      ),
                      SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: primaryBlue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              doctor['specialist'] ?? 'General',
                              style: TextStyle(
                                fontSize: 11,
                                color: primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            '₹${doctor['fees'] ?? '0'}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),

            // Details
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _buildInfoChip(Icons.local_hospital_outlined, doctor['hospital'] ?? 'Not specified'),
                _buildInfoChip(Icons.location_on_outlined, doctor['location'] ?? 'Not specified'),
                _buildInfoChip(Icons.school_outlined, '${doctor['experience'] ?? '0'} yrs exp'),
                _buildInfoChip(Icons.language_outlined, doctor['languages'] ?? 'Not specified'),
              ],
            ),

            if (doctor['about']?.isNotEmpty ?? false) ...[
              SizedBox(height: 12),
              Text(
                doctor['about'],
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],

            SizedBox(height: 12),

            // Available Slots Preview
            if (doctor['timeSlots'] != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Available Today',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: darkText),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        selectedDoctor = doctor;
                        bookingStep = 2;
                      });
                    },
                    child: Text('View All', style: TextStyle(color: primaryBlue, fontSize: 12)),
                  ),
                ],
              ),
              SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: (doctor['timeSlots'] as List).take(4).map((slot) {
                    if (slot['isBooked'] == true) return Container();
                    return Container(
                      margin: EdgeInsets.only(right: 8),
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: primaryBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        slot['startFormatted'] ?? '',
                        style: TextStyle(fontSize: 11, color: primaryBlue, fontWeight: FontWeight.w600),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String text) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.grey[600]),
          SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildSlotSelection() {
    if (selectedDoctor == null) return Container();

    List<dynamic> slots = selectedDoctor!['timeSlots'] ?? [];

    // Group slots by time of day
    List<dynamic> morningSlots = [];
    List<dynamic> afternoonSlots = [];
    List<dynamic> eveningSlots = [];

    for (var slot in slots) {
      int hour = slot['startHour'] ?? 0;
      if (hour < 12) {
        morningSlots.add(slot);
      } else if (hour < 17) {
        afternoonSlots.add(slot);
      } else {
        eveningSlots.add(slot);
      }
    }

    return Column(
      children: [
        // Doctor Info
        Container(
          color: Colors.white,
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: primaryBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    _getSpecializationIcon(selectedDoctor!['specialist']),
                    style: TextStyle(fontSize: 24),
                  ),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dr. ${selectedDoctor!['name']}',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${selectedDoctor!['specialist']} • ₹${selectedDoctor!['fees']}',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Available',
                  style: TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),

        // Slots
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (morningSlots.isNotEmpty) _buildSlotSection('Morning', morningSlots),
                if (afternoonSlots.isNotEmpty) _buildSlotSection('Afternoon', afternoonSlots),
                if (eveningSlots.isNotEmpty) _buildSlotSection('Evening', eveningSlots),
              ],
            ),
          ),
        ),

        // Selected Slot and Continue
        if (selectedSlot != null)
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: Offset(0, -5),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Selected Slot', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                      Text(
                        '${selectedSlot!['startFormatted']} - ${selectedSlot!['endFormatted']}',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: primaryBlue),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      bookingStep = 3;
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text('Continue to Payment'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSlotSection(String title, List<dynamic> slots) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: slots.map((slot) {
            bool isBooked = slot['isBooked'] == true;
            bool isSelected = selectedSlot?['id'] == slot['id'];

            return GestureDetector(
              onTap: isBooked ? null : () {
                setState(() {
                  selectedSlot = slot;
                });
              },
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isBooked
                      ? Colors.grey[200]
                      : isSelected
                      ? primaryBlue
                      : Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: isBooked
                        ? Colors.grey[300]!
                        : isSelected
                        ? primaryBlue
                        : primaryBlue.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  slot['startFormatted'] ?? '',
                  style: TextStyle(
                    color: isBooked
                        ? Colors.grey[500]
                        : isSelected
                        ? Colors.white
                        : primaryBlue,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        SizedBox(height: 16),
      ],
    );
  }

  Widget _buildPaymentPage() {
    return Column(
      children: [
        // Booking Summary
        Container(
          color: Colors.white,
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Booking Summary', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.medical_services_rounded, size: 16, color: primaryBlue),
                  SizedBox(width: 8),
                  Text('Dr. ${selectedDoctor!['name']}', style: TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
              SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.access_time_rounded, size: 16, color: primaryBlue),
                  SizedBox(width: 8),
                  Text('${selectedSlot!['startFormatted']} - ${selectedSlot!['endFormatted']}'),
                ],
              ),
              SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.attach_money_rounded, size: 16, color: primaryBlue),
                  SizedBox(width: 8),
                  Text('₹${selectedDoctor!['fees']}', style: TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ],
          ),
        ),

        // Payment Methods
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Select Payment Method', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                SizedBox(height: 16),

                // Card Option
                Container(
                  margin: EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selectedPaymentMethod == 'card' ? primaryBlue : Colors.grey[200]!,
                      width: selectedPaymentMethod == 'card' ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(Icons.credit_card_rounded, color: primaryBlue),
                        title: Text('Credit/Debit Card'),
                        trailing: Radio(
                          value: 'card',
                          groupValue: selectedPaymentMethod,
                          onChanged: (value) {
                            setState(() {
                              selectedPaymentMethod = value.toString();
                            });
                          },
                          activeColor: primaryBlue,
                        ),
                        onTap: () {
                          setState(() {
                            selectedPaymentMethod = 'card';
                          });
                        },
                      ),
                      if (selectedPaymentMethod == 'card') ...[
                        Padding(
                          padding: EdgeInsets.all(16),
                          child: Column(
                            children: [
                              _buildPaymentField(
                                controller: cardNumberController,
                                hint: 'Card Number',
                                icon: Icons.credit_card_rounded,
                                keyboardType: TextInputType.number,
                              ),
                              SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildPaymentField(
                                      controller: cardExpiryController,
                                      hint: 'MM/YY',
                                      icon: Icons.calendar_today_rounded,
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: _buildPaymentField(
                                      controller: cardCvvController,
                                      hint: 'CVV',
                                      icon: Icons.lock_rounded,
                                      obscureText: true,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 12),
                              _buildPaymentField(
                                controller: cardNameController,
                                hint: 'Name on Card',
                                icon: Icons.person_outline_rounded,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // UPI Option
                Container(
                  margin: EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selectedPaymentMethod == 'upi' ? primaryBlue : Colors.grey[200]!,
                      width: selectedPaymentMethod == 'upi' ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(Icons.phone_android_rounded, color: primaryBlue),
                        title: Text('UPI'),
                        trailing: Radio(
                          value: 'upi',
                          groupValue: selectedPaymentMethod,
                          onChanged: (value) {
                            setState(() {
                              selectedPaymentMethod = value.toString();
                            });
                          },
                          activeColor: primaryBlue,
                        ),
                        onTap: () {
                          setState(() {
                            selectedPaymentMethod = 'upi';
                          });
                        },
                      ),
                      if (selectedPaymentMethod == 'upi') ...[
                        Padding(
                          padding: EdgeInsets.all(16),
                          child: _buildPaymentField(
                            controller: upiIdController,
                            hint: 'Enter UPI ID (e.g., name@okhdfcbank)',
                            icon: Icons.payment_rounded,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Secure Payment Note
                Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 16, color: Colors.green),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your payment information is secure and encrypted',
                          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Pay Button
        Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: Offset(0, -5),
              ),
            ],
          ),
          child: Container(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: isBooking ? null : _bookAppointment,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: isBooking
                  ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
                  : Text(
                'Pay ₹${selectedDoctor!['fees']} & Confirm Booking',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        style: TextStyle(color: darkText),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
          prefixIcon: Icon(icon, color: primaryBlue, size: 20),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }
}