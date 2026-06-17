import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'dart:async';

class ManageDoctorsPage extends StatefulWidget {
  @override
  _ManageDoctorsPageState createState() => _ManageDoctorsPageState();
}

class _ManageDoctorsPageState extends State<ManageDoctorsPage> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  String? _hospitalId;
  String? _hospitalName;
  Map<String, dynamic>? _hospitalData;
  List<Map<String, dynamic>> _doctorsList = [];
  bool _isLoading = true;
  bool _isSearching = false;
  String _searchQuery = '';

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  // Controllers for add/edit doctor
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _qualificationsController = TextEditingController();
  final TextEditingController _specialistController = TextEditingController();
  final TextEditingController _experienceController = TextEditingController();
  final TextEditingController _registrationNoController = TextEditingController();
  final TextEditingController _feesController = TextEditingController();
  final TextEditingController _languagesController = TextEditingController();
  final TextEditingController _aboutController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _availController = TextEditingController();

  // Working days selection
  List<String> _selectedWorkingDays = [];
  final List<String> _weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  // Time slots
  List<Map<String, dynamic>> _timeSlots = [];

  final Color primaryColor = Color(0xFF667EEA);
  final Color secondaryColor = Color(0xFF2A6EBB);
  final Color accentColor = Color(0xFF4ECDC4);
  final Color backgroundColor = Color(0xFFF8FAFC);

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _animationController.forward();
    _getCurrentHospital();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _contactController.dispose();
    _qualificationsController.dispose();
    _specialistController.dispose();
    _experienceController.dispose();
    _registrationNoController.dispose();
    _feesController.dispose();
    _languagesController.dispose();
    _aboutController.dispose();
    _locationController.dispose();
    _availController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentHospital() async {
    User? user = _auth.currentUser;
    if (user != null) {
      _hospitalId = user.uid;
      await _fetchHospitalData();
      await _fetchDoctorsList();
    }
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _fetchHospitalData() async {
    if (_hospitalId == null) return;

    try {
      DatabaseEvent event = await _database.child('hospitals').child(_hospitalId!).once();
      if (event.snapshot.value != null) {
        _hospitalData = Map<String, dynamic>.from(event.snapshot.value as Map);
        _hospitalName = _hospitalData?['hospitalName'];
      }
    } catch (e) {
      print('Error fetching hospital data: $e');
    }
  }

  Future<void> _fetchDoctorsList() async {
    try {
      DatabaseEvent event = await _database.child('doctorinfo').once();

      if (event.snapshot.value != null) {
        Map<String, dynamic> doctorsMap = Map<String, dynamic>.from(event.snapshot.value as Map);
        List<Map<String, dynamic>> allDoctors = [];

        doctorsMap.forEach((key, value) {
          Map<String, dynamic> doctorData = Map<String, dynamic>.from(value as Map);
          doctorData['ukey'] = key;
          allDoctors.add(doctorData);
        });

        setState(() {
          _doctorsList = allDoctors;
        });
      }
    } catch (e) {
      print('Error fetching doctors: $e');
    }
  }

  List<Map<String, dynamic>> get _filteredDoctors {
    if (_searchQuery.isEmpty) return _doctorsList;
    return _doctorsList.where((doctor) {
      return doctor['name']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
          doctor['specialist']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
          doctor['email']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
          doctor['hospital']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true;
    }).toList();
  }

  void _clearControllers() {
    _nameController.clear();
    _emailController.clear();
    _contactController.clear();
    _qualificationsController.clear();
    _specialistController.clear();
    _experienceController.clear();
    _registrationNoController.clear();
    _feesController.clear();
    _languagesController.clear();
    _aboutController.clear();
    _locationController.clear();
    _availController.clear();
    _selectedWorkingDays = [];
    _timeSlots = [];
  }

  Future<void> _showAddDoctorDialog() async {
    _clearControllers();

    return showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.person_add, color: primaryColor),
              SizedBox(width: 12),
              Text(
                'Add New Doctor',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A365D),
                ),
              ),
            ],
          ),
          content: Container(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDialogTextField(
                    controller: _nameController,
                    label: 'Full Name',
                    icon: Icons.person_outline,
                  ),
                  SizedBox(height: 12),
                  _buildDialogTextField(
                    controller: _emailController,
                    label: 'Email',
                    icon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  SizedBox(height: 12),
                  _buildDialogTextField(
                    controller: _contactController,
                    label: 'Contact Number',
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                  ),
                  SizedBox(height: 12),
                  _buildDialogTextField(
                    controller: _qualificationsController,
                    label: 'Qualifications (e.g., MBBS, MD)',
                    icon: Icons.school_outlined,
                  ),
                  SizedBox(height: 12),
                  _buildDialogTextField(
                    controller: _specialistController,
                    label: 'Specialization',
                    icon: Icons.medical_services_outlined,
                  ),
                  SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildDialogTextField(
                          controller: _experienceController,
                          label: 'Experience (years)',
                          icon: Icons.timeline_outlined,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: _buildDialogTextField(
                          controller: _feesController,
                          label: 'Consultation Fees',
                          icon: Icons.attach_money,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  _buildDialogTextField(
                    controller: _registrationNoController,
                    label: 'Registration Number',
                    icon: Icons.badge_outlined,
                  ),
                  SizedBox(height: 12),
                  _buildDialogTextField(
                    controller: _languagesController,
                    label: 'Languages (comma separated)',
                    icon: Icons.language,
                  ),
                  SizedBox(height: 12),
                  _buildDialogTextField(
                    controller: _locationController,
                    label: 'Location/City',
                    icon: Icons.location_on_outlined,
                  ),
                  SizedBox(height: 12),
                  _buildDialogTextField(
                    controller: _aboutController,
                    label: 'About/Bio',
                    icon: Icons.info_outline,
                    maxLines: 3,
                  ),
                  SizedBox(height: 12),
                  _buildDialogTextField(
                    controller: _availController,
                    label: 'Availability Info',
                    icon: Icons.access_time,
                  ),
                  SizedBox(height: 16),

                  // Working Days Selection
                  Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Working Days',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1A365D),
                          ),
                        ),
                        SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: _weekDays.map((day) {
                            return FilterChip(
                              label: Text(day),
                              selected: _selectedWorkingDays.contains(day),
                              onSelected: (selected) {
                                setState(() {
                                  if (selected) {
                                    _selectedWorkingDays.add(day);
                                  } else {
                                    _selectedWorkingDays.remove(day);
                                  }
                                });
                              },
                              selectedColor: primaryColor.withOpacity(0.2),
                              checkmarkColor: primaryColor,
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 16),

                  // Time Slots Section
                  Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Time Slots',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1A365D),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _addTimeSlot,
                              icon: Icon(Icons.add, size: 18),
                              label: Text('Add Slot'),
                              style: TextButton.styleFrom(
                                foregroundColor: primaryColor,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8),
                        if (_timeSlots.isEmpty)
                          Center(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'No time slots added',
                                style: TextStyle(color: Colors.grey[500]),
                              ),
                            ),
                          )
                        else
                          ListView.builder(
                            shrinkWrap: true,
                            physics: NeverScrollableScrollPhysics(),
                            itemCount: _timeSlots.length,
                            itemBuilder: (context, index) {
                              return _buildTimeSlotItem(index);
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: _saveDoctor,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text('Add Doctor'),
            ),
          ],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          contentPadding: EdgeInsets.all(20),
        );
      },
    );
  }

  Widget _buildDialogTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        hintText: label,
        hintStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor, width: 2),
        ),
        prefixIcon: Icon(icon, color: primaryColor, size: 20),
        contentPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      ),
    );
  }

  void _addTimeSlot() {
    showDialog(
      context: context,
      builder: (context) {
        TimeOfDay? selectedStartTime;
        TimeOfDay? selectedEndTime;
        int duration = 30;

        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text('Add Time Slot'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text('Start Time'),
                    subtitle: Text(selectedStartTime?.format(context) ?? 'Select time'),
                    trailing: Icon(Icons.access_time),
                    onTap: () async {
                      final time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.now(),
                      );
                      if (time != null) {
                        setState(() => selectedStartTime = time);
                      }
                    },
                  ),
                  ListTile(
                    title: Text('End Time'),
                    subtitle: Text(selectedEndTime?.format(context) ?? 'Select time'),
                    trailing: Icon(Icons.access_time),
                    onTap: () async {
                      final time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.now(),
                      );
                      if (time != null) {
                        setState(() => selectedEndTime = time);
                      }
                    },
                  ),
                  DropdownButtonFormField<int>(
                    value: duration,
                    decoration: InputDecoration(labelText: 'Duration (minutes)'),
                    items: [15, 30, 45, 60].map((value) {
                      return DropdownMenuItem(
                        value: value,
                        child: Text('$value min'),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => duration = value);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (selectedStartTime != null && selectedEndTime != null) {
                      setState(() {
                        _timeSlots.add({
                          'id': DateTime.now().millisecondsSinceEpoch.toString(),
                          'startHour': selectedStartTime!.hour,
                          'startMinute': selectedStartTime!.minute,
                          'endHour': selectedEndTime!.hour,
                          'endMinute': selectedEndTime!.minute,
                          'duration': duration,
                        });
                      });
                      Navigator.pop(context);
                    }
                  },
                  child: Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildTimeSlotItem(int index) {
    final slot = _timeSlots[index];
    final startTime = TimeOfDay(hour: slot['startHour'], minute: slot['startMinute']);
    final endTime = TimeOfDay(hour: slot['endHour'], minute: slot['endMinute']);

    return Container(
      margin: EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Icon(Icons.access_time, size: 18, color: primaryColor),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              '${startTime.format(context)} - ${endTime.format(context)} (${slot['duration']} min)',
              style: TextStyle(fontSize: 13),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, size: 16, color: Colors.red),
            onPressed: () {
              setState(() {
                _timeSlots.removeAt(index);
              });
            },
          ),
        ],
      ),
    );
  }

  Future<void> _saveDoctor() async {
    if (_nameController.text.isEmpty || _emailController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please fill required fields'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      DatabaseReference newDoctorRef = _database.child('doctorinfo').push();

      Map<String, dynamic> doctorData = {
        'name': _nameController.text,
        'email': _emailController.text,
        'contact': _contactController.text,
        'qualifications': _qualificationsController.text,
        'specialist': _specialistController.text,
        'experience': _experienceController.text,
        'fees': _feesController.text,
        'registrationNo': _registrationNoController.text,
        'languages': _languagesController.text,
        'about': _aboutController.text,
        'location': _locationController.text,
        'avail': _availController.text,
        'hospital': _hospitalName,
        'workingDays': _selectedWorkingDays,
        'timeSlots': _timeSlots,
        'ukey': newDoctorRef.key,
        'lastUpdated': DateTime.now().toString(),
      };

      await newDoctorRef.set(doctorData);

      Navigator.pop(context);
      await _fetchDoctorsList();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Doctor added successfully'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error adding doctor: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showDoctorDetails(Map<String, dynamic> doctor) async {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryColor, secondaryColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    doctor['name']?[0] ?? 'D',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      doctor['name'] ?? 'Unknown',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: Color(0xFF1A365D),
                      ),
                    ),
                    Text(
                      doctor['specialist'] ?? 'General',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: Container(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDetailRow(Icons.email_outlined, 'Email', doctor['email']),
                  _buildDetailRow(Icons.phone_outlined, 'Contact', doctor['contact']),
                  _buildDetailRow(Icons.school_outlined, 'Qualifications', doctor['qualifications']),
                  _buildDetailRow(Icons.medical_services_outlined, 'Specialization', doctor['specialist']),
                  _buildDetailRow(Icons.timeline_outlined, 'Experience', doctor['experience'] != null ? '${doctor['experience']} years' : null),
                  _buildDetailRow(Icons.badge_outlined, 'Registration No', doctor['registrationNo']),
                  _buildDetailRow(Icons.attach_money, 'Consultation Fees', doctor['fees'] != null ? '₹${doctor['fees']}' : null),
                  _buildDetailRow(Icons.language, 'Languages', doctor['languages']),
                  _buildDetailRow(Icons.location_on_outlined, 'Location', doctor['location']),
                  _buildDetailRow(Icons.local_hospital, 'Hospital', doctor['hospital']),

                  if (doctor['workingDays'] != null && (doctor['workingDays'] as List).isNotEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 30,
                            child: Icon(Icons.calendar_today, size: 18, color: primaryColor),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Working Days',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[700],
                                    fontSize: 13,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Wrap(
                                  spacing: 4,
                                  children: (doctor['workingDays'] as List).map((day) {
                                    return Container(
                                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: primaryColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        day.toString(),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: primaryColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (doctor['timeSlots'] != null && (doctor['timeSlots'] as List).isNotEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 30,
                            child: Icon(Icons.access_time, size: 18, color: primaryColor),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Time Slots',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[700],
                                    fontSize: 13,
                                  ),
                                ),
                                SizedBox(height: 4),
                                ...(doctor['timeSlots'] as List).map((slot) {
                                  final startTime = TimeOfDay(
                                    hour: slot['startHour'] ?? 9,
                                    minute: slot['startMinute'] ?? 0,
                                  );
                                  final endTime = TimeOfDay(
                                    hour: slot['endHour'] ?? 17,
                                    minute: slot['endMinute'] ?? 0,
                                  );
                                  return Container(
                                    margin: EdgeInsets.only(bottom: 4),
                                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.grey[50],
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.schedule, size: 12, color: secondaryColor),
                                        SizedBox(width: 4),
                                        Text(
                                          '${startTime.format(context)} - ${endTime.format(context)} (${slot['duration']} min)',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (doctor['about'] != null && doctor['about'].toString().isNotEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 30,
                            child: Icon(Icons.info_outline, size: 18, color: primaryColor),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'About',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[700],
                                    fontSize: 13,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  doctor['about'],
                                  style: TextStyle(fontSize: 13, color: Colors.grey[800]),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (doctor['avail'] != null && doctor['avail'].toString().isNotEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 30,
                            child: Icon(Icons.access_time, size: 18, color: primaryColor),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Availability',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[700],
                                    fontSize: 13,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  doctor['avail'],
                                  style: TextStyle(fontSize: 13, color: Colors.grey[800]),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close'),
            ),
            if (doctor['ukey'] != null)
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _confirmDeleteDoctor(doctor['ukey'], doctor['name']);
                },
                icon: Icon(Icons.delete, size: 18),
                label: Text('Delete'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
          ],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String? value) {
    if (value == null || value.isEmpty) return SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            child: Icon(icon, size: 18, color: primaryColor),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(fontSize: 14, color: Colors.grey[800]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteDoctor(String doctorId, String doctorName) async {
    final bool? confirm = await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Icon(Icons.warning, color: Colors.orange, size: 40),
          content: Text(
            'Are you sure you want to delete Dr. $doctorName?',
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      await _deleteDoctor(doctorId);
    }
  }

  Future<void> _deleteDoctor(String doctorId) async {
    try {
      await _database.child('doctorinfo').child(doctorId).remove();
      await _fetchDoctorsList();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Doctor deleted successfully'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting doctor: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'Manage Doctors',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: primaryColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.search),
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) _searchQuery = '';
              });
            },
          ),
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: _fetchDoctorsList,
          ),

        ],
      ),
      body: Column(
        children: [
          if (_isSearching)
            Container(
              padding: EdgeInsets.all(16),
              color: Colors.white,
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search by name, specialization, hospital or email',
                  prefixIcon: Icon(Icons.search, color: primaryColor),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: backgroundColor,
                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
              ),
            ),

          Container(
            padding: EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'All Doctors',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A365D),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_filteredDoctors.length} doctors',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: primaryColor))
                : _filteredDoctors.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.medical_services_outlined,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  SizedBox(height: 16),
                  Text(
                    'No doctors found',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[600],
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Tap + to add a new doctor',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            )
                : FadeTransition(
              opacity: _fadeAnimation,
              child: ListView.builder(
                padding: EdgeInsets.all(16),
                itemCount: _filteredDoctors.length,
                itemBuilder: (context, index) {
                  final doctor = _filteredDoctors[index];
                  return _buildDoctorCard(doctor);
                },
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddDoctorDialog,
        backgroundColor: primaryColor,
        child: Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildDoctorCard(Map<String, dynamic> doctor) {
    return GestureDetector(
      onTap: () => _showDoctorDetails(doctor),
      child: Container(
        margin: EdgeInsets.only(bottom: 16),
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [primaryColor, secondaryColor],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  doctor['name']?[0]?.toUpperCase() ?? 'D',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctor['name'] ?? 'Unknown',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A365D),
                    ),
                  ),
                  SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          doctor['specialist'] ?? 'General',
                          style: TextStyle(
                            fontSize: 11,
                            color: primaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      if (doctor['hospital'] != null)
                        Expanded(
                          child: Text(
                            doctor['hospital'],
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[600],
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.school_outlined, size: 14, color: Colors.grey[500]),
                      SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          doctor['qualifications'] ?? 'N/A',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.attach_money, size: 14, color: Colors.grey[500]),
                      SizedBox(width: 4),
                      Text(
                        '₹${doctor['fees'] ?? '0'}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                      SizedBox(width: 12),
                      Icon(Icons.email_outlined, size: 14, color: Colors.grey[500]),
                      SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          doctor['email'] ?? '',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              children: [
                IconButton(
                  icon: Icon(Icons.delete_outline, color: Colors.red, size: 20),
                  onPressed: () => _confirmDeleteDoctor(doctor['ukey'], doctor['name']),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 14,
                  color: primaryColor,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}