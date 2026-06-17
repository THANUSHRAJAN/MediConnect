import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'dart:async';

class ManagePrescriptionsPage extends StatefulWidget {
  @override
  _ManagePrescriptionsPageState createState() => _ManagePrescriptionsPageState();
}

class _ManagePrescriptionsPageState extends State<ManagePrescriptionsPage> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  List<Map<String, dynamic>> _prescriptionsList = [];
  Map<String, Map<String, dynamic>> _patientsMap = {};
  Map<String, Map<String, dynamic>> _doctorsMap = {};
  Map<String, List<Map<String, dynamic>>> _patientPrescriptions = {};

  bool _isLoading = true;
  bool _isSearching = false;
  String _searchQuery = '';
  String? _selectedFilter = 'all';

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
    _fetchAllData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _fetchAllData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      await Future.wait([
        _fetchPatients(),
        _fetchDoctors(),
        _fetchPrescriptions(),
      ]);

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      print('Error fetching data: $e');
      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading data: $e'),
          backgroundColor: errorColor,
        ),
      );
    }
  }

  Future<void> _fetchPatients() async {
    try {
      DatabaseEvent event = await _database.child('patient').once();
      if (event.snapshot.value != null) {
        Map<String, dynamic> patientsMap = Map<String, dynamic>.from(event.snapshot.value as Map);
        Map<String, Map<String, dynamic>> patients = {};

        patientsMap.forEach((key, value) {
          Map<String, dynamic> patientData = Map<String, dynamic>.from(value as Map);
          patientData['pkey'] = key;
          patients[key] = patientData;
        });

        _patientsMap = patients;
      }
    } catch (e) {
      print('Error fetching patients: $e');
    }
  }

  Future<void> _fetchDoctors() async {
    try {
      DatabaseEvent event = await _database.child('doctorinfo').once();
      if (event.snapshot.value != null) {
        Map<String, dynamic> doctorsMap = Map<String, dynamic>.from(event.snapshot.value as Map);
        Map<String, Map<String, dynamic>> doctors = {};

        doctorsMap.forEach((key, value) {
          Map<String, dynamic> doctorData = Map<String, dynamic>.from(value as Map);
          doctorData['ukey'] = key;
          doctors[key] = doctorData;
        });

        _doctorsMap = doctors;
      }
    } catch (e) {
      print('Error fetching doctors: $e');
    }
  }

  Future<void> _fetchPrescriptions() async {
    try {
      DatabaseEvent event = await _database.child('patient_prescriptions').once();

      if (event.snapshot.value != null) {
        Map<String, dynamic> prescriptionsByPatient = Map<String, dynamic>.from(event.snapshot.value as Map);
        List<Map<String, dynamic>> allPrescriptions = [];
        Map<String, List<Map<String, dynamic>>> patientPrescriptions = {};

        prescriptionsByPatient.forEach((patientId, patientPrescriptionsData) {
          if (patientPrescriptionsData is Map) {
            Map<String, dynamic> patientPrescriptionsMap = Map<String, dynamic>.from(patientPrescriptionsData);
            List<Map<String, dynamic>> patientPrescriptionsList = [];

            patientPrescriptionsMap.forEach((prescriptionId, prescriptionData) {
              Map<String, dynamic> prescription = Map<String, dynamic>.from(prescriptionData as Map);
              prescription['prescriptionKey'] = prescriptionId;
              prescription['patientId'] = patientId;


              if (_patientsMap.containsKey(patientId)) {
                prescription['patientDetails'] = _patientsMap[patientId];
              }
              if (prescription['doctorId'] != null && _doctorsMap.containsKey(prescription['doctorId'])) {
                prescription['doctorDetails'] = _doctorsMap[prescription['doctorId']];
              }

              allPrescriptions.add(prescription);
              patientPrescriptionsList.add(prescription);
            });


            patientPrescriptionsList.sort((a, b) {
              DateTime dateA = _parsePrescriptionDateTime(a);
              DateTime dateB = _parsePrescriptionDateTime(b);
              return dateB.compareTo(dateA);
            });

            patientPrescriptions[patientId] = patientPrescriptionsList;
          }
        });


        allPrescriptions.sort((a, b) {
          DateTime dateA = _parsePrescriptionDateTime(a);
          DateTime dateB = _parsePrescriptionDateTime(b);
          return dateB.compareTo(dateA);
        });

        setState(() {
          _prescriptionsList = allPrescriptions;
          _patientPrescriptions = patientPrescriptions;
        });
      } else {
        setState(() {
          _prescriptionsList = [];
          _patientPrescriptions = {};
        });
      }
    } catch (e) {
      print('Error fetching prescriptions: $e');
    }
  }

  DateTime _parsePrescriptionDateTime(Map<String, dynamic> prescription) {
    try {
      if (prescription['timestamp'] != null) {
        return DateTime.parse(prescription['timestamp']);
      }

      String dateStr = prescription['prescriptionDate'] ?? '01/01/2000';
      String timeStr = prescription['prescriptionTime'] ?? '12:00 AM';

      List<String> dateParts = dateStr.split('/');
      if (dateParts.length == 3) {
        int day = int.parse(dateParts[0]);
        int month = int.parse(dateParts[1]);
        int year = int.parse(dateParts[2]);

        // Parse time
        TimeOfDay time = _parseTimeString(timeStr);

        return DateTime(year, month, day, time.hour, time.minute);
      }
    } catch (e) {
      print('Error parsing date: $e');
    }
    return DateTime(2000);
  }

  TimeOfDay _parseTimeString(String timeStr) {
    try {
      return TimeOfDay.fromDateTime(DateFormat.jm().parse(timeStr));
    } catch (e) {
      return TimeOfDay.now();
    }
  }

  List<Map<String, dynamic>> get _filteredPrescriptions {
    List<Map<String, dynamic>> filtered = _prescriptionsList.where((prescription) {
      if (_searchQuery.isEmpty) return true;

      String query = _searchQuery.toLowerCase();
      return (prescription['patientName']?.toLowerCase().contains(query) == true) ||
          (prescription['doctorName']?.toLowerCase().contains(query) == true) ||
          (prescription['hospitalName']?.toLowerCase().contains(query) == true) ||
          (prescription['diagnosis']?.toLowerCase().contains(query) == true) ||
          (prescription['medicines']?.toLowerCase().contains(query) == true) ||
          (prescription['prescriptionId']?.toLowerCase().contains(query) == true);
    }).toList();

    // Apply filter
    if (_selectedFilter == 'recent') {
      // Last 7 days
      DateTime weekAgo = DateTime.now().subtract(Duration(days: 7));
      filtered = filtered.where((p) {
        DateTime presDate = _parsePrescriptionDateTime(p);
        return presDate.isAfter(weekAgo);
      }).toList();
    }

    return filtered;
  }

  List<Map<String, dynamic>> get _groupedByPatient {
    Map<String, List<Map<String, dynamic>>> grouped = {};

    for (var prescription in _filteredPrescriptions) {
      String patientId = prescription['patientId'] ?? 'unknown';
      if (!grouped.containsKey(patientId)) {
        grouped[patientId] = [];
      }
      grouped[patientId]!.add(prescription);
    }

    // Convert to list and sort by patient name
    List<Map<String, dynamic>> result = [];
    grouped.forEach((patientId, prescriptions) {
      String patientName = _patientsMap[patientId]?['name'] ??
          prescriptions.first['patientName'] ??
          'Unknown Patient';

      result.add({
        'patientId': patientId,
        'patientName': patientName,
        'prescriptions': prescriptions,
        'count': prescriptions.length,
        'lastPrescription': prescriptions.first,
      });
    });

    result.sort((a, b) => a['patientName'].compareTo(b['patientName']));
    return result;
  }

  Future<void> _showPrescriptionDetails(Map<String, dynamic> prescription) async {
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
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Icon(
                            Icons.description,
                            color: primaryColor,
                            size: 24,
                          ),
                        ),
                      ),
                      SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Prescription Details',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'ID: ${prescription['prescriptionId'] ?? 'N/A'}',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Prescription',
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
                        // Patient & Doctor Info
                        Container(
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[200]!),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildInfoChip(
                                      icon: Icons.person,
                                      label: 'Patient',
                                      value: prescription['patientName'] ?? 'Unknown',
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: _buildInfoChip(
                                      icon: Icons.medical_services,
                                      label: 'Doctor',
                                      value: prescription['doctorName'] ?? 'Unknown',
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildInfoChip(
                                      icon: Icons.local_hospital,
                                      label: 'Hospital',
                                      value: prescription['hospitalName'] ?? 'Unknown',
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: _buildInfoChip(
                                      icon: Icons.calendar_today,
                                      label: 'Date',
                                      value: '${prescription['prescriptionDate'] ?? ''} ${prescription['prescriptionTime'] ?? ''}',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: 20),

                        // Diagnosis
                        _buildSection(
                          title: 'Diagnosis',
                          icon: Icons.medical_information,
                          content: prescription['diagnosis'] ?? 'No diagnosis provided',
                        ),

                        SizedBox(height: 16),

                        // Medicines
                        _buildSection(
                          title: 'Medicines',
                          icon: Icons.medication,
                          content: prescription['medicines'] ?? 'No medicines prescribed',
                        ),

                        SizedBox(height: 16),

                        // Dosage & Duration
                        Container(
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[200]!),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildDetailRow(
                                      icon: Icons.science,
                                      label: 'Dosage',
                                      value: prescription['dosage'] ?? 'Not specified',
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: _buildDetailRow(
                                      icon: Icons.timelapse,
                                      label: 'Duration',
                                      value: prescription['duration'] ?? 'Not specified',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: 16),

                        // Instructions
                        if (prescription['instructions'] != null && prescription['instructions'].toString().isNotEmpty)
                          _buildSection(
                            title: 'Instructions',
                            icon: Icons.info,
                            content: prescription['instructions'],
                          ),

                        SizedBox(height: 16),

                        // Follow-up
                        if (prescription['followUpDate'] != null && prescription['followUpDate'].toString().isNotEmpty)
                          Container(
                            padding: EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: successColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: successColor.withOpacity(0.3)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.calendar_month, color: successColor),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Follow-up Date',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      Text(
                                        prescription['followUpDate'],
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: successColor,
                                        ),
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
                      if (prescription['prescriptionKey'] != null && prescription['patientId'] != null)
                        Row(
                          children: [
                            SizedBox(width: 12),
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _confirmDeletePrescription(
                                  prescription['patientId'],
                                  prescription['prescriptionKey'],
                                  prescription['patientName'],
                                );
                              },
                              icon: Icon(Icons.delete, size: 18),
                              label: Text('Delete'),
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

  Widget _buildInfoChip({required IconData icon, required String label, required String value}) {
    return Container(
      padding: EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: primaryColor),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey[500],
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A365D),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow({required IconData icon, required String label, required String value}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: primaryColor),
        SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey[500],
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A365D),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSection({required String title, required IconData icon, required String content}) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: primaryColor),
              SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A365D),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          Text(
            content,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[800],
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeletePrescription(String patientId, String prescriptionId, String patientName) async {
    final bool? confirm = await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Icon(Icons.warning, color: warningColor, size: 40),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Delete Prescription',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Are you sure you want to delete this prescription for $patientName?',
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),
              Text(
                'This action cannot be undone!',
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
      await _deletePrescription(patientId, prescriptionId);
    }
  }

  Future<void> _deletePrescription(String patientId, String prescriptionId) async {
    try {
      await _database.child('patient_prescriptions').child(patientId).child(prescriptionId).remove();
      await _fetchPrescriptions();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Prescription deleted successfully'),
          backgroundColor: successColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting prescription: $e'),
          backgroundColor: errorColor,
        ),
      );
    }
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'Unknown';
    return dateStr;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'Manage Prescriptions',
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
            onPressed: _fetchAllData,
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
                  hintText: 'Search by patient, doctor, hospital, or medicine',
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
                  _buildFilterChip('Recent (7 days)', 'recent'),
                  SizedBox(width: 8),
                  _buildFilterChip('By Patient', 'byPatient'),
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
                    title: 'Total Prescriptions',
                    value: _prescriptionsList.length.toString(),
                    icon: Icons.description,
                    color: primaryColor,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildSummaryCard(
                    title: 'Total Patients',
                    value: _patientPrescriptions.length.toString(),
                    icon: Icons.people,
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
                    title: 'Recent (7 days)',
                    value: _prescriptionsList.where((p) {
                      DateTime presDate = _parsePrescriptionDateTime(p);
                      return presDate.isAfter(DateTime.now().subtract(Duration(days: 7)));
                    }).length.toString(),
                    icon: Icons.new_releases,
                    color: warningColor,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildSummaryCard(
                    title: 'With Follow-up',
                    value: _prescriptionsList.where((p) =>
                    p['followUpDate'] != null && p['followUpDate'].toString().isNotEmpty
                    ).length.toString(),
                    icon: Icons.calendar_month,
                    color: secondaryColor,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 16),

          // Prescriptions List
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: primaryColor))
                : _filteredPrescriptions.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.description_outlined,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  SizedBox(height: 16),
                  Text(
                    'No prescriptions found',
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
              child: _selectedFilter == 'byPatient'
                  ? ListView.builder(
                padding: EdgeInsets.all(16),
                itemCount: _groupedByPatient.length,
                itemBuilder: (context, index) {
                  return _buildPatientGroupCard(_groupedByPatient[index]);
                },
              )
                  : ListView.builder(
                padding: EdgeInsets.all(16),
                itemCount: _filteredPrescriptions.length,
                itemBuilder: (context, index) {
                  return _buildPrescriptionCard(_filteredPrescriptions[index]);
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

  Widget _buildPrescriptionCard(Map<String, dynamic> prescription) {
    Color statusColor = prescription['followUpDate'] != null && prescription['followUpDate'].toString().isNotEmpty
        ? successColor
        : Colors.grey;

    return GestureDetector(
      onTap: () => _showPrescriptionDetails(prescription),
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
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.description,
                      color: Colors.white,
                      size: 24,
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
                              'Prescription',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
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
                                  prescription['followUpDate'] != null ? 'Follow-up' : 'No Follow-up',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: statusColor,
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
                          Icon(Icons.person, size: 12, color: Colors.grey[500]),
                          SizedBox(width: 4),
                          Text(
                            'Patient: ${prescription['patientName'] ?? 'Unknown'}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.medical_services, size: 12, color: Colors.grey[500]),
                          SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Dr. ${prescription['doctorName'] ?? 'Unknown'}',
                              style: TextStyle(
                                fontSize: 11,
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
              children: [
                Expanded(
                  child: _buildPrescriptionInfo(
                    icon: Icons.medication,
                    label: 'Medicines',
                    value: prescription['medicines'] ?? 'Not specified',
                  ),
                ),
              ],
            ),
            SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildPrescriptionInfo(
                    icon: Icons.calendar_today,
                    label: 'Date',
                    value: '${prescription['prescriptionDate'] ?? ''} ${prescription['prescriptionTime'] ?? ''}',
                  ),
                ),
                if (prescription['followUpDate'] != null && prescription['followUpDate'].toString().isNotEmpty) ...[
                  SizedBox(width: 12),
                  Expanded(
                    child: _buildPrescriptionInfo(
                      icon: Icons.calendar_month,
                      label: 'Follow-up',
                      value: prescription['followUpDate'],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPatientGroupCard(Map<String, dynamic> group) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.person, size: 16, color: primaryColor),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    group['patientName'],
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A365D),
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${group['count']}',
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
          SizedBox(height: 8),
          ...group['prescriptions'].take(2).map<Widget>((prescription) {
            return Padding(
              padding: EdgeInsets.only(left: 40, bottom: 8),
              child: _buildPrescriptionCard(prescription),
            );
          }).toList(),
          if (group['count'] > 2)
            Padding(
              padding: EdgeInsets.only(left: 40),
              child: TextButton(
                onPressed: () {
                  // Show all prescriptions for this patient
                  _showPatientPrescriptions(group['patientId'], group['patientName']);
                },
                child: Text('+ ${group['count'] - 2} more'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPrescriptionInfo({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 12, color: Colors.grey[500]),
        SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 9,
                  color: Colors.grey[500],
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[800],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showPatientPrescriptions(String patientId, String patientName) {
    List<Map<String, dynamic>> prescriptions = _patientPrescriptions[patientId] ?? [];

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Container(
            width: double.maxFinite,
            height: MediaQuery.of(context).size.height * 0.7,
            child: Column(
              children: [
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
                      Icon(Icons.person, color: Colors.white),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '$patientName - All Prescriptions',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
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
                  child: ListView.builder(
                    padding: EdgeInsets.all(16),
                    itemCount: prescriptions.length,
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: _buildPrescriptionCard(prescriptions[index]),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}