import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';

class HospitalDoctorsPage extends StatefulWidget {
  @override
  _HospitalDoctorsPageState createState() => _HospitalDoctorsPageState();
}

class _HospitalDoctorsPageState extends State<HospitalDoctorsPage> with TickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  late TabController _tabController;
  late AnimationController _animationController;

  String? _hospitalId;
  String? _hospitalName;
  Map<String, dynamic>? _hospitalData;
  List<Map<String, dynamic>> _doctorsList = [];
  Map<String, List<Map<String, dynamic>>> _doctorAppointments = {};

  bool _isLoading = true;
  int _selectedTabIndex = 0; // 0: Doctors, 1: Appointments

  late Animation<double> _fadeAnimation;

  final Color primaryColor = Color(0xFF667EEA);
  final Color secondaryColor = Color(0xFF2A6EBB);
  final Color accentColor = Color(0xFF4ECDC4);
  final Color backgroundColor = Color(0xFFF8FAFC);

  @override
  void initState() {
    super.initState();

    // Initialize TabController
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {
          _selectedTabIndex = _tabController.index;
        });
      }
    });

    // Initialize AnimationController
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
    _tabController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentHospital() async {
    User? user = _auth.currentUser;
    if (user != null) {
      _hospitalId = user.uid;
      await _fetchHospitalData();
      await _fetchDoctorsAndAppointments();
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

  Future<void> _fetchDoctorsAndAppointments() async {
    if (_hospitalName == null) return;

    try {
      // Fetch doctors
      DatabaseEvent doctorsEvent = await _database.child('doctorinfo').once();

      if (doctorsEvent.snapshot.value != null) {
        Map<String, dynamic> doctorsMap = Map<String, dynamic>.from(doctorsEvent.snapshot.value as Map);
        List<Map<String, dynamic>> filteredDoctors = [];

        doctorsMap.forEach((key, value) {
          Map<String, dynamic> doctorData = Map<String, dynamic>.from(value as Map);
          if (doctorData['hospital'] == _hospitalName) {
            doctorData['ukey'] = key;
            filteredDoctors.add(doctorData);
          }
        });

        setState(() {
          _doctorsList = filteredDoctors;
        });

        // Fetch appointments for each doctor
        await _fetchAllAppointments();
      }
    } catch (e) {
      print('Error fetching doctors: $e');
    }
  }

  Future<void> _fetchAllAppointments() async {
    try {
      DatabaseEvent appointmentsEvent = await _database.child('patient_appointments').once();

      if (appointmentsEvent.snapshot.value != null) {
        Map<String, dynamic> appointmentsMap = Map<String, dynamic>.from(appointmentsEvent.snapshot.value as Map);
        Map<String, List<Map<String, dynamic>>> appointmentsByDoctor = {};

        appointmentsMap.forEach((patientId, patientAppointments) {
          if (patientAppointments is Map) {
            patientAppointments.forEach((appointmentId, appointmentData) {
              Map<String, dynamic> appointment = Map<String, dynamic>.from(appointmentData as Map);

              // Only include appointments for doctors in this hospital
              String? doctorId = appointment['doctorId'];
              if (doctorId != null && _doctorsList.any((doctor) => doctor['ukey'] == doctorId)) {
                appointment['appointmentKey'] = appointmentId;
                appointment['patientKey'] = patientId;

                if (!appointmentsByDoctor.containsKey(doctorId)) {
                  appointmentsByDoctor[doctorId!] = [];
                }
                appointmentsByDoctor[doctorId!]!.add(appointment);
              }
            });
          }
        });

        // Sort appointments by date (newest first)
        appointmentsByDoctor.forEach((doctorId, appointments) {
          appointments.sort((a, b) {
            DateTime dateA = DateTime.parse(a['bookingTime'] ?? a['slotDate'] ?? '2000-01-01');
            DateTime dateB = DateTime.parse(b['bookingTime'] ?? b['slotDate'] ?? '2000-01-01');
            return dateB.compareTo(dateA);
          });
        });

        setState(() {
          _doctorAppointments = appointmentsByDoctor;
        });
      }
    } catch (e) {
      print('Error fetching appointments: $e');
    }
  }

  String _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return 'completed';
      case 'pending':
        return 'pending';
      case 'cancelled':
        return 'cancelled';
      case 'confirmed':
        return 'confirmed';
      default:
        return 'pending';
    }
  }

  Color _getStatusBackgroundColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'cancelled':
        return Colors.red;
      case 'confirmed':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'Hospital Management',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        automaticallyImplyLeading: false,
        backgroundColor: primaryColor,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              icon: Icon(Icons.medical_services),
              text: 'Doctors',
            ),
            Tab(
              icon: Icon(Icons.calendar_month),
              text: 'Appointments',
            ),
          ],
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white.withOpacity(0.7),
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: primaryColor))
          : IndexedStack(
        index: _selectedTabIndex,
        children: [
          _buildDoctorsTab(),
          _buildAppointmentsTab(),
        ],
      ),
    );
  }

  // DOCTORS TAB
  Widget _buildDoctorsTab() {
    return Column(
      children: [
        if (_hospitalName != null)
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.local_hospital, color: primaryColor, size: 20),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _hospitalName!,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1A365D),
                            ),
                          ),
                          Text(
                            '${_doctorsList.length} Doctors • ${_getTotalAppointments()} Appointments',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

        Expanded(
          child: _doctorsList.isEmpty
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
              ],
            ),
          )
              : FadeTransition(
            opacity: _fadeAnimation,
            child: ListView.builder(
              padding: EdgeInsets.all(16),
              itemCount: _doctorsList.length,
              itemBuilder: (context, index) {
                final doctor = _doctorsList[index];
                return _buildDoctorCard(doctor);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDoctorCard(Map<String, dynamic> doctor) {
    String doctorId = doctor['ukey'] ?? '';
    List<Map<String, dynamic>> doctorAppointments = _doctorAppointments[doctorId] ?? [];
    int todayAppointments = doctorAppointments.where((apt) {
      String today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      return apt['slotDate'] == today;
    }).length;

    int pendingAppointments = doctorAppointments.where((apt) {
      return apt['status']?.toString().toLowerCase() == 'pending';
    }).length;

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
        child: Column(
          children: [
            Row(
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
                      doctor['name']?[0] ?? 'D',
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
                      Text(
                        doctor['specialist'] ?? 'General',
                        style: TextStyle(
                          fontSize: 13,
                          color: primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 4),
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${doctorAppointments.length}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: primaryColor,
                        ),
                      ),
                      Text(
                        'Total',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            SizedBox(height: 12),

            // Stats Row
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Text(
                          todayAppointments.toString(),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.green,
                          ),
                        ),
                        Text(
                          'Today',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.green[700],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Text(
                          pendingAppointments.toString(),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.orange,
                          ),
                        ),
                        Text(
                          'Pending',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.orange[700],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Text(
                          doctor['fees'] ?? '0',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: primaryColor,
                          ),
                        ),
                        Text(
                          'Fees',
                          style: TextStyle(
                            fontSize: 11,
                            color: primaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showDoctorDetails(Map<String, dynamic> doctor) {
    String doctorId = doctor['ukey'] ?? '';
    List<Map<String, dynamic>> doctorAppointments = _doctorAppointments[doctorId] ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.8,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: Colors.white,
                      child: Text(
                        doctor['name']?[0] ?? 'D',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: primaryColor,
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
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            doctor['specialist'] ?? 'General',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: DefaultTabController(
                  length: 2,
                  child: Column(
                    children: [
                      TabBar(
                        tabs: [
                          Tab(text: 'Details'),
                          Tab(text: 'Appointments (${doctorAppointments.length})'),
                        ],
                        labelColor: primaryColor,
                        unselectedLabelColor: Colors.grey,
                        indicatorColor: primaryColor,
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _buildDoctorDetailsTab(doctor),
                            _buildDoctorAppointmentsTab(doctorAppointments),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDoctorDetailsTab(Map<String, dynamic> doctor) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInfoSection('Personal Information', [
            _buildInfoRow(Icons.person, 'Name', doctor['name']),
            _buildInfoRow(Icons.email, 'Email', doctor['email']),
            _buildInfoRow(Icons.phone, 'Contact', doctor['contact']),
          ]),

          SizedBox(height: 16),

          _buildInfoSection('Professional Details', [
            _buildInfoRow(Icons.school, 'Qualifications', doctor['qualifications']),
            _buildInfoRow(Icons.medical_services, 'Specialization', doctor['specialist']),
            _buildInfoRow(Icons.timeline, 'Experience', '${doctor['experience']} years'),
            _buildInfoRow(Icons.badge, 'Registration No', doctor['registrationNo']),
            _buildInfoRow(Icons.attach_money, 'Consultation Fees', '₹${doctor['fees']}'),
          ]),

          SizedBox(height: 16),

          _buildInfoSection('Additional Information', [
            _buildInfoRow(Icons.language, 'Languages', doctor['languages']),
            _buildInfoRow(Icons.location_on, 'Location', doctor['location']),
          ]),

          if (doctor['workingDays'] != null)
            Padding(
              padding: EdgeInsets.only(top: 16),
              child: _buildInfoSection('Working Days', [
                Wrap(
                  spacing: 8,
                  children: (doctor['workingDays'] as List).map((day) {
                    return Container(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        day.toString(),
                        style: TextStyle(
                          color: primaryColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ]),
            ),

          if (doctor['timeSlots'] != null)
            Padding(
              padding: EdgeInsets.only(top: 16),
              child: _buildInfoSection('Time Slots', [
                ...(doctor['timeSlots'] as List).map((slot) {
                  return Container(
                    margin: EdgeInsets.only(bottom: 8),
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.access_time, size: 16, color: primaryColor),
                        SizedBox(width: 8),
                        Text(
                          '${slot['startFormatted'] ?? '${slot['startHour']}:${slot['startMinute']}'} - '
                              '${slot['endFormatted'] ?? '${slot['endHour']}:${slot['endMinute']}'}',
                          style: TextStyle(fontSize: 13),
                        ),
                        Spacer(),
                        Text(
                          '${slot['duration']} min',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ]),
            ),

          if (doctor['about'] != null && doctor['about'].toString().isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: 16),
              child: _buildInfoSection('About', [
                Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    doctor['about'],
                    style: TextStyle(fontSize: 14, color: Colors.grey[800]),
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1A365D),
          ),
        ),
        SizedBox(height: 12),
        ...children,
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String? value) {
    if (value == null || value.isEmpty) return SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            child: Icon(icon, size: 16, color: Colors.grey[600]),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[500],
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF1A365D),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDoctorAppointmentsTab(List<Map<String, dynamic>> appointments) {
    if (appointments.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.calendar_today, size: 50, color: Colors.grey[400]),
            SizedBox(height: 16),
            Text(
              'No appointments found',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(16),
      itemCount: appointments.length,
      itemBuilder: (context, index) {
        final appointment = appointments[index];
        return _buildAppointmentCard(appointment);
      },
    );
  }

  // APPOINTMENTS TAB
  Widget _buildAppointmentsTab() {
    List<Map<String, dynamic>> allAppointments = [];
    _doctorAppointments.forEach((doctorId, appointments) {
      allAppointments.addAll(appointments);
    });

    // Sort all appointments by date (newest first)
    allAppointments.sort((a, b) {
      DateTime dateA = DateTime.parse(a['bookingTime'] ?? a['slotDate'] ?? '2000-01-01');
      DateTime dateB = DateTime.parse(b['bookingTime'] ?? b['slotDate'] ?? '2000-01-01');
      return dateB.compareTo(dateA);
    });

    return Column(
      children: [
        // Summary Cards
        Container(
          padding: EdgeInsets.all(16),
          color: Colors.white,
          child: Row(
            children: [
              _buildSummaryCard(
                'Total',
                allAppointments.length.toString(),
                Icons.calendar_month,
                primaryColor,
              ),
              SizedBox(width: 12),
              _buildSummaryCard(
                'Today',
                allAppointments.where((a) {
                  String today = DateFormat('yyyy-MM-dd').format(DateTime.now());
                  return a['slotDate'] == today;
                }).length.toString(),
                Icons.today,
                Colors.green,
              ),
              SizedBox(width: 12),
              _buildSummaryCard(
                'Pending',
                allAppointments.where((a) {
                  return a['status']?.toString().toLowerCase() == 'pending';
                }).length.toString(),
                Icons.pending,
                Colors.orange,
              ),
            ],
          ),
        ),

        Expanded(
          child: allAppointments.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.calendar_month, size: 80, color: Colors.grey[400]),
                SizedBox(height: 16),
                Text(
                  'No appointments found',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          )
              : ListView.builder(
            padding: EdgeInsets.all(16),
            itemCount: allAppointments.length,
            itemBuilder: (context, index) {
              return _buildAppointmentCard(allAppointments[index]);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppointmentCard(Map<String, dynamic> appointment) {
    String status = appointment['status'] ?? 'pending';
    Color statusColor = _getStatusBackgroundColor(status);

    // Find doctor details
    Map<String, dynamic>? doctor = _doctorsList.firstWhere(
          (d) => d['ukey'] == appointment['doctorId'],
      orElse: () => {},
    );

    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    appointment['patientId']?[0]?.toUpperCase() ?? 'P',
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Patient ID: ${appointment['patientId']?.substring(0, 8)}...',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      doctor['name'] ?? appointment['doctorName'] ?? 'Unknown Doctor',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),

          SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.calendar_today, size: 14, color: Colors.grey[500]),
                    SizedBox(width: 4),
                    Text(
                      appointment['slotDate'] ?? 'No date',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.access_time, size: 14, color: Colors.grey[500]),
                    SizedBox(width: 4),
                    Text(
                      '${appointment['slotStart'] ?? ''}',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),

          SizedBox(height: 8),

          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.attach_money, size: 14, color: Colors.grey[500]),
                    SizedBox(width: 4),
                    Text(
                      '₹${appointment['fees'] ?? '0'}',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.payment, size: 14, color: Colors.grey[500]),
                    SizedBox(width: 4),
                    Text(
                      appointment['paymentMethod'] ?? 'N/A',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (appointment['bookingTime'] != null)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Booked: ${DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.parse(appointment['bookingTime']))}',
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey[500],
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
        ],
      ),
    );
  }

  int _getTotalAppointments() {
    int total = 0;
    _doctorAppointments.forEach((key, value) {
      total += value.length;
    });
    return total;
  }
}