import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'dart:async';

class ManagePatientsPage extends StatefulWidget {
  @override
  _ManagePatientsPageState createState() => _ManagePatientsPageState();
}

class _ManagePatientsPageState extends State<ManagePatientsPage> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  List<Map<String, dynamic>> _patientsList = [];
  Map<String, List<Map<String, dynamic>>> _patientAppointments = {};
  bool _isLoading = true;
  bool _isSearching = false;
  String _searchQuery = '';
  String? _selectedFilter = 'all'; // all, active, pending, completed

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final Color primaryColor = Color(0xFF667EEA);
  final Color secondaryColor = Color(0xFF2A6EBB);
  final Color successColor = Color(0xFF4ECDC4);
  final Color warningColor = Color(0xFFFFA726);
  final Color errorColor = Color(0xFFEF5350);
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
    _fetchPatientsData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _fetchPatientsData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Fetch all patients
      DatabaseEvent patientsEvent = await _database.child('patient').once();

      if (patientsEvent.snapshot.value != null) {
        Map<String, dynamic> patientsMap = Map<String, dynamic>.from(patientsEvent.snapshot.value as Map);
        List<Map<String, dynamic>> patients = [];

        patientsMap.forEach((key, value) {
          Map<String, dynamic> patientData = Map<String, dynamic>.from(value as Map);
          patientData['pkey'] = key; // Store the patient key
          patients.add(patientData);
        });

        // Fetch appointments for each patient
        Map<String, List<Map<String, dynamic>>> appointmentsMap = {};

        for (var patient in patients) {
          String patientId = patient['pkey'];
          DatabaseEvent appointmentsEvent = await _database.child('patient_appointments').child(patientId).once();

          if (appointmentsEvent.snapshot.value != null) {
            Map<String, dynamic> patientAppointments = Map<String, dynamic>.from(appointmentsEvent.snapshot.value as Map);
            List<Map<String, dynamic>> appointments = [];

            patientAppointments.forEach((appointmentKey, appointmentValue) {
              Map<String, dynamic> appointmentData = Map<String, dynamic>.from(appointmentValue as Map);
              appointmentData['appointmentKey'] = appointmentKey;
              appointments.add(appointmentData);
            });

            // Sort appointments by date (most recent first)
            appointments.sort((a, b) {
              DateTime dateA = DateTime.parse(a['bookingTime'] ?? a['slotDate'] ?? '2000-01-01');
              DateTime dateB = DateTime.parse(b['bookingTime'] ?? b['slotDate'] ?? '2000-01-01');
              return dateB.compareTo(dateA);
            });

            appointmentsMap[patientId] = appointments;
          } else {
            appointmentsMap[patientId] = [];
          }
        }

        setState(() {
          _patientsList = patients;
          _patientAppointments = appointmentsMap;
          _isLoading = false;
        });
      } else {
        setState(() {
          _patientsList = [];
          _patientAppointments = {};
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching patients data: $e');
      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading patients: $e'),
          backgroundColor: errorColor,
        ),
      );
    }
  }

  List<Map<String, dynamic>> get _filteredPatients {
    List<Map<String, dynamic>> filtered = _patientsList.where((patient) {
      // Apply search filter
      bool matchesSearch = _searchQuery.isEmpty ||
          patient['name']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
          patient['email']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
          patient['mobile']?.contains(_searchQuery) == true ||
          patient['location']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true;

      if (!matchesSearch) return false;

      // Apply status filter
      if (_selectedFilter == 'all') return true;
      if (_selectedFilter == 'pending') {
        return patient['status']?.toLowerCase() == 'pending' ||
            patient['status']?.toLowerCase() == 'request';
      }
      if (_selectedFilter == 'active') {
        return patient['status']?.toLowerCase() == 'active' ||
            patient['status']?.toLowerCase() == 'approved';
      }

      return true;
    }).toList();

    // Sort by name
    filtered.sort((a, b) => (a['name'] ?? '').compareTo(b['name'] ?? ''));

    return filtered;
  }

  int _getPatientAppointmentCount(String patientId) {
    return _patientAppointments[patientId]?.length ?? 0;
  }

  int _getPatientCompletedAppointments(String patientId) {
    return _patientAppointments[patientId]?.where((apt) =>
    apt['status']?.toLowerCase() == 'completed'
    ).length ?? 0;
  }

  Future<void> _showPatientDetails(Map<String, dynamic> patient) async {
    String patientId = patient['pkey'];
    List<Map<String, dynamic>> appointments = _patientAppointments[patientId] ?? [];

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Container(
            width: double.maxFinite,
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primaryColor, secondaryColor],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            patient['name']?[0]?.toUpperCase() ?? 'P',
                            style: TextStyle(
                              color: primaryColor,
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
                              patient['name'] ?? 'Unknown',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              patient['email'] ?? 'No email',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _getStatusColor(patient['status']).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withOpacity(0.3)),
                        ),
                        child: Text(
                          patient['status']?.toString().toUpperCase() ?? 'UNKNOWN',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Patient Information Section
                        Text(
                          'Patient Information',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A365D),
                          ),
                        ),
                        SizedBox(height: 12),
                        _buildInfoCard(
                          icon: Icons.phone,
                          label: 'Mobile Number',
                          value: patient['mobile'] ?? 'Not provided',
                        ),
                        _buildInfoCard(
                          icon: Icons.location_on,
                          label: 'Location',
                          value: patient['location'] ?? 'Not provided',
                        ),
                        _buildInfoCard(
                          icon: Icons.calendar_today,
                          label: 'Registered On',
                          value: patient['createdAt'] != null
                              ? _formatDate(patient['createdAt'])
                              : 'Unknown',
                        ),
                        _buildInfoCard(
                          icon: Icons.key,
                          label: 'Patient ID',
                          value: patient['pkey'] ?? 'N/A',
                        ),

                        SizedBox(height: 24),

                        // Statistics Section
                        Text(
                          'Appointment Statistics',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A365D),
                          ),
                        ),
                        SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                title: 'Total',
                                value: appointments.length.toString(),
                                icon: Icons.calendar_month,
                                color: primaryColor,
                              ),
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: _buildStatCard(
                                title: 'Completed',
                                value: _getPatientCompletedAppointments(patientId).toString(),
                                icon: Icons.check_circle,
                                color: successColor,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                title: 'Pending',
                                value: appointments.where((apt) =>
                                apt['status']?.toLowerCase() == 'pending' ||
                                    apt['status']?.toLowerCase() == 'request'
                                ).length.toString(),
                                icon: Icons.pending,
                                color: warningColor,
                              ),
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: _buildStatCard(
                                title: 'Upcoming',
                                value: appointments.where((apt) {
                                  if (apt['status']?.toLowerCase() != 'completed' &&
                                      apt['status']?.toLowerCase() != 'cancelled') {
                                    try {
                                      DateTime slotDate = DateTime.parse(apt['slotDate'] ?? '2000-01-01');
                                      return slotDate.isAfter(DateTime.now());
                                    } catch (e) {
                                      return false;
                                    }
                                  }
                                  return false;
                                }).length.toString(),
                                icon: Icons.upcoming,
                                color: secondaryColor,
                              ),
                            ),
                          ],
                        ),

                        SizedBox(height: 24),

                        // Appointments History Section
                        Text(
                          'Appointment History',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A365D),
                          ),
                        ),
                        SizedBox(height: 12),

                        if (appointments.isEmpty)
                          Center(
                            child: Padding(
                              padding: EdgeInsets.all(32),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.calendar_today,
                                    size: 48,
                                    color: Colors.grey[400],
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'No appointments found',
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          ListView.builder(
                            shrinkWrap: true,
                            physics: NeverScrollableScrollPhysics(),
                            itemCount: appointments.length,
                            itemBuilder: (context, index) {
                              return _buildAppointmentCard(appointments[index]);
                            },
                          ),
                      ],
                    ),
                  ),
                ),

                // Footer
                Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: Colors.grey[200]!)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text('Close'),
                      ),
                      SizedBox(width: 12),
                      if (patient['pkey'] != null)
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _confirmDeletePatient(patient['pkey'], patient['name']);
                          },
                          icon: Icon(Icons.delete, size: 18),
                          label: Text('Delete Patient'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: errorColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoCard({required IconData icon, required String label, required String value}) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: primaryColor),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A365D),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({required String title, required String value, required IconData icon, required Color color}) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withOpacity(0.1), color.withOpacity(0.05)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              SizedBox(width: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppointmentCard(Map<String, dynamic> appointment) {
    Color statusColor = _getStatusColor(appointment['status']);
    IconData statusIcon = _getStatusIcon(appointment['status']);

    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 12, color: statusColor),
                    SizedBox(width: 4),
                    Text(
                      appointment['status']?.toString().toUpperCase() ?? 'UNKNOWN',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: appointment['paymentStatus']?.toLowerCase() == 'completed'
                      ? successColor.withOpacity(0.1)
                      : warningColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      appointment['paymentStatus']?.toLowerCase() == 'completed'
                          ? Icons.payment
                          : Icons.pending,
                      size: 10,
                      color: appointment['paymentStatus']?.toLowerCase() == 'completed'
                          ? successColor
                          : warningColor,
                    ),
                    SizedBox(width: 4),
                    Text(
                      appointment['paymentStatus']?.toString().toUpperCase() ?? 'PENDING',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: appointment['paymentStatus']?.toLowerCase() == 'completed'
                            ? successColor
                            : warningColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Doctor',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[500],
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      appointment['doctorName'] ?? 'Unknown',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A365D),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Specialist',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[500],
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      appointment['doctorSpecialist'] ?? 'General',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[700],
                      ),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hospital',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[500],
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      appointment['hospitalName'] ?? 'Unknown',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[700],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fees',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[500],
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '₹${appointment['fees'] ?? '0'}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Divider(height: 1, color: Colors.grey[200]),
          SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.calendar_today, size: 14, color: Colors.grey[500]),
              SizedBox(width: 4),
              Text(
                appointment['slotDate'] ?? 'Unknown date',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[700],
                ),
              ),
              SizedBox(width: 12),
              Icon(Icons.access_time, size: 14, color: Colors.grey[500]),
              SizedBox(width: 4),
              Text(
                '${appointment['slotStart'] ?? ''} - ${appointment['slotEnd'] ?? ''}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[700],
                ),
              ),
            ],
          ),
          if (appointment['bookingTime'] != null) ...[
            SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.event, size: 14, color: Colors.grey[500]),
                SizedBox(width: 4),
                Text(
                  'Booked: ${_formatDate(appointment['bookingTime'])}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Color _getStatusColor(String? status) {
    if (status == null) return Colors.grey;
    switch (status.toLowerCase()) {
      case 'completed':
        return successColor;
      case 'pending':
      case 'request':
        return warningColor;
      case 'cancelled':
        return errorColor;
      case 'approved':
      case 'active':
        return successColor;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String? status) {
    if (status == null) return Icons.help;
    switch (status.toLowerCase()) {
      case 'completed':
        return Icons.check_circle;
      case 'pending':
      case 'request':
        return Icons.pending;
      case 'cancelled':
        return Icons.cancel;
      case 'approved':
      case 'active':
        return Icons.check_circle;
      default:
        return Icons.help;
    }
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'Unknown';
    try {
      DateTime date = DateTime.parse(dateStr);
      return DateFormat('dd MMM yyyy, hh:mm a').format(date);
    } catch (e) {
      return dateStr;
    }
  }

  Future<void> _confirmDeletePatient(String patientId, String patientName) async {
    final bool? confirm = await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Icon(Icons.warning, color: warningColor, size: 40),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Delete Patient',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Are you sure you want to delete $patientName?',
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),
              Text(
                'This will also delete all their appointments!',
                style: TextStyle(
                  color: errorColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: errorColor,
                foregroundColor: Colors.white,
              ),
              child: Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      await _deletePatient(patientId);
    }
  }

  Future<void> _deletePatient(String patientId) async {
    try {
      // Delete patient's appointments first
      await _database.child('patient_appointments').child(patientId).remove();

      // Delete patient
      await _database.child('patient').child(patientId).remove();

      // Refresh data
      await _fetchPatientsData();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Patient deleted successfully'),
          backgroundColor: successColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting patient: $e'),
          backgroundColor: errorColor,
        ),
      );
    }
  }

  Future<void> _updatePatientStatus(String patientId, String newStatus) async {
    try {
      await _database.child('patient').child(patientId).update({
        'status': newStatus,
      });

      await _fetchPatientsData();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Patient status updated to $newStatus'),
          backgroundColor: successColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating status: $e'),
          backgroundColor: errorColor,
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
          'Manage Patients',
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
            onPressed: _fetchPatientsData,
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
                  hintText: 'Search by name, email, mobile or location',
                  prefixIcon: Icon(Icons.search, color: primaryColor),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: backgroundColor,
                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                    icon: Icon(Icons.clear, size: 18),
                    onPressed: () {
                      setState(() {
                        _searchQuery = '';
                      });
                    },
                  )
                      : null,
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
              ),
            ),

          // Filter Chips
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('All', 'all'),
                  SizedBox(width: 8),
                  _buildFilterChip('Active', 'active'),
                  SizedBox(width: 8),
                  _buildFilterChip('Pending', 'pending'),
                  SizedBox(width: 8),
                  _buildFilterChip('Completed', 'completed'),
                ],
              ),
            ),
          ),

          // Stats Summary
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _buildSummaryCard(
                    title: 'Total Patients',
                    value: _patientsList.length.toString(),
                    icon: Icons.people,
                    color: primaryColor,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildSummaryCard(
                    title: 'Active',
                    value: _patientsList.where((p) =>
                    p['status']?.toLowerCase() == 'active' ||
                        p['status']?.toLowerCase() == 'approved'
                    ).length.toString(),
                    icon: Icons.check_circle,
                    color: successColor,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 12),

          Container(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _buildSummaryCard(
                    title: 'Pending',
                    value: _patientsList.where((p) =>
                    p['status']?.toLowerCase() == 'pending' ||
                        p['status']?.toLowerCase() == 'request'
                    ).length.toString(),
                    icon: Icons.pending,
                    color: warningColor,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildSummaryCard(
                    title: 'Total Appts',
                    value: _patientAppointments.values
                        .fold(0, (sum, list) => sum + list.length)
                        .toString(),
                    icon: Icons.calendar_month,
                    color: secondaryColor,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 16),

          // Patients List
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: primaryColor))
                : _filteredPatients.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.people_outline,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  SizedBox(height: 16),
                  Text(
                    'No patients found',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[600],
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: TextButton(
                        onPressed: () {
                          setState(() {
                            _searchQuery = '';
                          });
                        },
                        child: Text('Clear Search'),
                      ),
                    ),
                ],
              ),
            )
                : FadeTransition(
              opacity: _fadeAnimation,
              child: ListView.builder(
                padding: EdgeInsets.all(16),
                itemCount: _filteredPatients.length,
                itemBuilder: (context, index) {
                  final patient = _filteredPatients[index];
                  return _buildPatientCard(patient);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    return FilterChip(
      label: Text(label),
      selected: _selectedFilter == value,
      onSelected: (selected) {
        setState(() {
          _selectedFilter = value;
        });
      },
      selectedColor: primaryColor.withOpacity(0.2),
      checkmarkColor: primaryColor,
      backgroundColor: Colors.white,
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPatientCard(Map<String, dynamic> patient) {
    String patientId = patient['pkey'];
    int appointmentCount = _getPatientAppointmentCount(patientId);
    Color statusColor = _getStatusColor(patient['status']);

    return GestureDetector(
      onTap: () => _showPatientDetails(patient),
      child: Container(
        margin: EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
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
                      patient['name']?[0]?.toUpperCase() ?? 'P',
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
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              patient['name'] ?? 'Unknown',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1A365D),
                              ),
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: statusColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  patient['status']?.toString().toUpperCase() ?? 'UNKNOWN',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.email_outlined, size: 12, color: Colors.grey[500]),
                          SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              patient['email'] ?? 'No email',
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
                          Icon(Icons.phone_outlined, size: 12, color: Colors.grey[500]),
                          SizedBox(width: 4),
                          Text(
                            patient['mobile'] ?? 'No mobile',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                          SizedBox(width: 12),
                          Icon(Icons.location_on_outlined, size: 12, color: Colors.grey[500]),
                          SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              patient['location'] ?? 'Unknown',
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
              ],
            ),
            SizedBox(height: 12),
            Divider(height: 1, color: Colors.grey[200]),
            SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildPatientStat(
                  icon: Icons.calendar_today,
                  value: appointmentCount.toString(),
                  label: 'Appointments',
                  color: primaryColor,
                ),
                Container(
                  width: 1,
                  height: 20,
                  color: Colors.grey[200],
                ),
                _buildPatientStat(
                  icon: Icons.check_circle,
                  value: _getPatientCompletedAppointments(patientId).toString(),
                  label: 'Completed',
                  color: successColor,
                ),
                Container(
                  width: 1,
                  height: 20,
                  color: Colors.grey[200],
                ),
                _buildPatientStat(
                  icon: Icons.pending,
                  value: (appointmentCount - _getPatientCompletedAppointments(patientId)).toString(),
                  label: 'Pending',
                  color: warningColor,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPatientStat({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: color),
              SizedBox(width: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }
}