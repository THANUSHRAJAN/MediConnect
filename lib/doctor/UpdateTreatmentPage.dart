import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';

class DoctorCompletedTreatmentsPage extends StatefulWidget {
  @override
  _DoctorCompletedTreatmentsPageState createState() => _DoctorCompletedTreatmentsPageState();
}

class _DoctorCompletedTreatmentsPageState extends State<DoctorCompletedTreatmentsPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  bool isLoading = true;
  String? doctorId;
  String? doctorName;
  String? hospitalName;

  List<Map<String, dynamic>> completedTreatments = [];
  List<Map<String, dynamic>> filteredTreatments = [];

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  final Color primaryBlue = Color(0xFF2A6EBB);
  final Color secondaryTeal = Color(0xFF4ECDC4);
  final Color backgroundColor = Color(0xFFF8FAFC);
  final Color darkText = Color(0xFF1A365D);

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _getCurrentDoctor();
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.toLowerCase();
      _filterTreatments();
    });
  }

  void _filterTreatments() {
    if (_searchQuery.isEmpty) {
      filteredTreatments = List.from(completedTreatments);
    } else {
      filteredTreatments = completedTreatments.where((treatment) {
        final patientName = (treatment['patientName'] ?? '').toLowerCase();
        final patientId = (treatment['patientId'] ?? '').toLowerCase();
        final appointmentId = (treatment['appointmentId'] ?? '').toLowerCase();
        final slotDate = (treatment['slotDate'] ?? '').toLowerCase();

        return patientName.contains(_searchQuery) ||
            patientId.contains(_searchQuery) ||
            appointmentId.contains(_searchQuery) ||
            slotDate.contains(_searchQuery);
      }).toList();
    }
  }

  Future<void> _getCurrentDoctor() async {
    User? user = _auth.currentUser;
    if (user != null) {
      setState(() {
        doctorId = user.uid;
      });

      await _fetchDoctorDetails();
      await _fetchCompletedTreatments();
    }
  }

  Future<void> _fetchDoctorDetails() async {
    try {
      DatabaseEvent event = await _database.child('doctor').child(doctorId!).once();
      DataSnapshot snapshot = event.snapshot;

      if (snapshot.value != null) {
        Map<dynamic, dynamic> doctorData = snapshot.value as Map<dynamic, dynamic>;
        setState(() {
          doctorName = doctorData['name'] ?? 'Doctor';
          hospitalName = doctorData['hospitalName'] ?? 'Hospital';
        });
      }
    } catch (e) {
      print("Error fetching doctor details: $e");
    }
  }

  Future<void> _fetchCompletedTreatments() async {
    setState(() {
      isLoading = true;
    });

    try {
      DatabaseEvent event = await _database.child('appointments').once();
      DataSnapshot snapshot = event.snapshot;

      if (snapshot.value != null) {
        Map<dynamic, dynamic> appointmentsMap = snapshot.value as Map<dynamic, dynamic>;

        List<Map<String, dynamic>> treatments = [];

        for (var entry in appointmentsMap.entries) {
          Map<String, dynamic> appointment = Map<String, dynamic>.from(entry.value);

          // Check if appointment belongs to this doctor and is completed
          if (appointment['doctorId'] == doctorId && appointment['status'] == 'completed') {
            appointment['appointmentId'] = entry.key;

            // Fetch patient details
            String? patientId = appointment['patientId'];
            if (patientId != null) {
              DatabaseEvent patientEvent = await _database.child('patient').child(patientId).once();
              if (patientEvent.snapshot.value != null) {
                Map<String, dynamic> patientData = Map<String, dynamic>.from(patientEvent.snapshot.value as Map);
                appointment['patientName'] = patientData['name'] ?? 'Unknown';
                appointment['patientEmail'] = patientData['email'] ?? '';
                appointment['patientMobile'] = patientData['mobile'] ?? '';
              }
            }

            // Check if prescription already exists
            DatabaseEvent prescriptionEvent = await _database
                .child('patient_prescriptions')
                .child(patientId ?? '')
                .orderByChild('appointmentId')
                .equalTo(entry.key)
                .once();

            if (prescriptionEvent.snapshot.value != null) {
              Map<dynamic, dynamic> prescriptions = prescriptionEvent.snapshot.value as Map<dynamic, dynamic>;
              appointment['hasPrescription'] = true;
              appointment['prescriptionId'] = prescriptions.keys.first;

              // Get the prescription data
              var prescriptionData = prescriptions.values.first as Map;
              appointment['prescriptionData'] = prescriptionData;
            } else {
              appointment['hasPrescription'] = false;
            }

            treatments.add(appointment);
          }
        }

        // Sort by date (most recent first)
        treatments.sort((a, b) {
          DateTime dateA = DateTime.parse(a['bookingTime'] ?? a['slotDate'] ?? '2000-01-01');
          DateTime dateB = DateTime.parse(b['bookingTime'] ?? b['slotDate'] ?? '2000-01-01');
          return dateB.compareTo(dateA);
        });

        setState(() {
          completedTreatments = treatments;
          filteredTreatments = List.from(treatments);
        });
      }
    } catch (e) {
      print("Error fetching completed treatments: $e");
      _showSnackBar('Error loading treatments', Colors.red);
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  // Fixed _addPrescription method
  Future<void> _addPrescription(Map<String, dynamic> treatment) async {
    _showPrescriptionFormDialog(treatment);
  }

  // COMPLETELY FIXED _showPrescriptionFormDialog method
  Future<void> _showPrescriptionFormDialog(Map<String, dynamic> treatment) async {
    final TextEditingController diagnosisController = TextEditingController();
    final TextEditingController medicinesController = TextEditingController();
    final TextEditingController dosageController = TextEditingController();
    final TextEditingController durationController = TextEditingController();
    final TextEditingController instructionsController = TextEditingController();
    final TextEditingController followUpDateController = TextEditingController();

    bool isSaving = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: primaryBlue.withOpacity(0.05),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.medical_services_rounded, color: primaryBlue, size: 40),
                          SizedBox(height: 8),
                          Text(
                            'Add Prescription',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: darkText,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Patient: ${treatment['patientName']}',
                            style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),

                    Divider(height: 1, thickness: 1),

                    // Scrollable Content
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Diagnosis
                            TextField(
                              controller: diagnosisController,
                              maxLines: 2,
                              decoration: InputDecoration(
                                labelText: 'Diagnosis *',
                                hintText: 'Enter diagnosis',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                prefixIcon: Icon(Icons.local_hospital_rounded, color: primaryBlue),
                              ),
                            ),
                            SizedBox(height: 16),

                            // Medicines
                            TextField(
                              controller: medicinesController,
                              maxLines: 3,
                              decoration: InputDecoration(
                                labelText: 'Medicines Prescribed *',
                                hintText: 'List medicines with dosage',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                prefixIcon: Icon(Icons.medication_rounded, color: primaryBlue),
                              ),
                            ),
                            SizedBox(height: 16),

                            // Dosage
                            TextField(
                              controller: dosageController,
                              decoration: InputDecoration(
                                labelText: 'Dosage Instructions',
                                hintText: 'e.g., 1 tablet twice daily',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                prefixIcon: Icon(Icons.science_rounded, color: primaryBlue),
                              ),
                            ),
                            SizedBox(height: 16),

                            // Duration
                            TextField(
                              controller: durationController,
                              decoration: InputDecoration(
                                labelText: 'Duration',
                                hintText: 'e.g., 5 days, 1 week',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                prefixIcon: Icon(Icons.timer_rounded, color: primaryBlue),
                              ),
                            ),
                            SizedBox(height: 16),

                            // Additional Instructions
                            TextField(
                              controller: instructionsController,
                              maxLines: 2,
                              decoration: InputDecoration(
                                labelText: 'Additional Instructions',
                                hintText: 'e.g., Take after food, avoid alcohol',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                prefixIcon: Icon(Icons.note_alt_rounded, color: primaryBlue),
                              ),
                            ),
                            SizedBox(height: 16),

                            // Follow-up Date
                            TextField(
                              controller: followUpDateController,
                              readOnly: true,
                              onTap: () async {
                                DateTime? pickedDate = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime.now().add(Duration(days: 7)),
                                  firstDate: DateTime.now(),
                                  lastDate: DateTime.now().add(Duration(days: 365)),
                                );
                                if (pickedDate != null) {
                                  setState(() {
                                    followUpDateController.text = DateFormat('dd/MM/yyyy').format(pickedDate);
                                  });
                                }
                              },
                              decoration: InputDecoration(
                                labelText: 'Follow-up Date (Optional)',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                prefixIcon: Icon(Icons.calendar_today_rounded, color: primaryBlue),
                                suffixIcon: Icon(Icons.arrow_drop_down_rounded),
                              ),
                            ),

                            if (isSaving)
                              Padding(
                                padding: EdgeInsets.only(top: 16),
                                child: LinearProgressIndicator(
                                  valueColor: AlwaysStoppedAnimation<Color>(primaryBlue),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    Divider(height: 1, thickness: 1),

                    // Footer with buttons
                    Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(24),
                          bottomRight: Radius.circular(24),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: isSaving ? null : () => Navigator.pop(context),
                            child: Text('Cancel'),
                          ),
                          SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: isSaving ? null : () async {
                              // Validate required fields
                              if (diagnosisController.text.isEmpty) {
                                _showSnackBar('Please enter diagnosis', Colors.red);
                                return;
                              }
                              if (medicinesController.text.isEmpty) {
                                _showSnackBar('Please enter medicines', Colors.red);
                                return;
                              }

                              setState(() => isSaving = true);

                              await _savePrescription(
                                treatment: treatment,
                                diagnosis: diagnosisController.text,
                                medicines: medicinesController.text,
                                dosage: dosageController.text,
                                duration: durationController.text,
                                instructions: instructionsController.text,
                                followUpDate: followUpDateController.text,
                                context: context,
                              );

                              setState(() => isSaving = false);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryBlue,
                              foregroundColor: Colors.white,
                            ),
                            child: Text(isSaving ? 'Saving...' : 'Save Prescription'),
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
      },
    );
  }

  Future<void> _savePrescription({
    required Map<String, dynamic> treatment,
    required String diagnosis,
    required String medicines,
    required String dosage,
    required String duration,
    required String instructions,
    required String followUpDate,
    required BuildContext context,
  }) async {
    try {
      String patientId = treatment['patientId'];
      String appointmentId = treatment['appointmentId'];
      String prescriptionId = _database.child('patient_prescriptions').child(patientId).push().key!;

      // Create prescription data
      Map<String, dynamic> prescriptionData = {
        'patientId': patientId,
        'patientName': treatment['patientName'] ?? 'Unknown',
        'appointmentId': appointmentId,
        'doctorId': doctorId,
        'doctorName': doctorName ?? 'Doctor',
        'hospitalName': hospitalName ?? 'Hospital',
        'diagnosis': diagnosis,
        'medicines': medicines,
        'dosage': dosage,
        'duration': duration,
        'instructions': instructions,
        'followUpDate': followUpDate,
        'prescriptionDate': DateFormat('dd/MM/yyyy').format(DateTime.now()),
        'prescriptionTime': DateFormat('hh:mm a').format(DateTime.now()),
        'timestamp': DateTime.now().toIso8601String(),
        'prescriptionId': prescriptionId,
      };

      // Save to patient_prescriptions node
      await _database
          .child('patient_prescriptions')
          .child(patientId)
          .child(prescriptionId)
          .set(prescriptionData);

      // Also save to doctor_prescriptions for easy access
      await _database
          .child('doctor_prescriptions')
          .child(doctorId!)
          .child(prescriptionId)
          .set({
        ...prescriptionData,
        'patientId': patientId,
      });

      // Update appointment to mark prescription added
      await _database
          .child('appointments')
          .child(appointmentId)
          .child('prescriptionAdded')
          .set(true);
      await _database
          .child('appointments')
          .child(appointmentId)
          .child('prescriptionId')
          .set(prescriptionId);

      Navigator.pop(context); // Close dialog
      _showSnackBar('Prescription added successfully!', Colors.green);

      // Refresh the list
      await _fetchCompletedTreatments();
    } catch (e) {
      print("Error saving prescription: $e");
      _showSnackBar('Error saving prescription', Colors.red);
    }
  }

  // FIXED _viewPrescriptionDetails method
  Future<void> _viewPrescriptionDetails(Map<String, dynamic> treatment) async {
    try {
      String patientId = treatment['patientId'];
      String prescriptionId = treatment['prescriptionId'];

      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(primaryBlue),
            ),
          );
        },
      );

      // Fetch prescription data from database
      DatabaseEvent event = await _database
          .child('patient_prescriptions')
          .child(patientId)
          .child(prescriptionId)
          .once();

      Navigator.pop(context); // Close loading dialog

      if (event.snapshot.value != null) {
        Map<String, dynamic> prescription = Map<String, dynamic>.from(event.snapshot.value as Map);

        // Show prescription details dialog - FIXED VERSION
        await showDialog(
          context: context,
          builder: (BuildContext context) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.85,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: primaryBlue.withOpacity(0.05),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: primaryBlue.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.assignment_rounded, color: primaryBlue, size: 32),
                          ),
                          SizedBox(height: 12),
                          Text(
                            prescription['hospitalName'] ?? 'Medical Prescription',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: darkText,
                            ),
                          ),
                          Text(
                            'Dr. ${prescription['doctorName'] ?? 'Doctor'}',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),

                    Divider(height: 1, thickness: 1),

                    // Scrollable Content
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Patient and Date Info
                            Container(
                              padding: EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Patient Name',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                        SizedBox(height: 2),
                                        Text(
                                          prescription['patientName'] ?? 'Unknown',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: darkText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          'Date',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                        SizedBox(height: 2),
                                        Text(
                                          prescription['prescriptionDate'] ?? '',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: darkText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 16),

                            // Diagnosis Section
                            _buildPrescriptionSection(
                              icon: Icons.local_hospital_rounded,
                              title: 'Diagnosis',
                              content: prescription['diagnosis'] ?? 'N/A',
                            ),
                            SizedBox(height: 12),

                            // Medicines Section
                            _buildPrescriptionSection(
                              icon: Icons.medication_rounded,
                              title: 'Medicines Prescribed',
                              content: prescription['medicines'] ?? 'N/A',
                            ),

                            // Dosage Section (if available)
                            if (prescription['dosage'] != null && prescription['dosage'].toString().isNotEmpty) ...[
                              SizedBox(height: 12),
                              _buildPrescriptionSection(
                                icon: Icons.science_rounded,
                                title: 'Dosage Instructions',
                                content: prescription['dosage'],
                              ),
                            ],

                            // Duration Section (if available)
                            if (prescription['duration'] != null && prescription['duration'].toString().isNotEmpty) ...[
                              SizedBox(height: 12),
                              _buildPrescriptionSection(
                                icon: Icons.timer_rounded,
                                title: 'Duration',
                                content: prescription['duration'],
                              ),
                            ],

                            // Instructions Section (if available)
                            if (prescription['instructions'] != null && prescription['instructions'].toString().isNotEmpty) ...[
                              SizedBox(height: 12),
                              _buildPrescriptionSection(
                                icon: Icons.note_alt_rounded,
                                title: 'Additional Instructions',
                                content: prescription['instructions'],
                              ),
                            ],

                            // Follow-up Section (if available)
                            if (prescription['followUpDate'] != null && prescription['followUpDate'].toString().isNotEmpty) ...[
                              SizedBox(height: 12),
                              Container(
                                padding: EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.blue.withOpacity(0.3)),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.calendar_month_rounded, color: Colors.blue, size: 20),
                                    SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Follow-up Date',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.blue[700],
                                          ),
                                        ),
                                        Text(
                                          prescription['followUpDate'],
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.blue[900],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            SizedBox(height: 16),

                            // Doctor's Signature
                            Container(
                              padding: EdgeInsets.only(top: 8),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Doctor\'s Signature',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Dr. ${prescription['doctorName'] ?? ''}',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: darkText,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Time',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        prescription['prescriptionTime'] ?? '',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: darkText,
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
                    ),

                    Divider(height: 1, thickness: 1),

                    // Close button
                    Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(24),
                          bottomRight: Radius.circular(24),
                        ),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryBlue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text('Close'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      } else {
        _showSnackBar('Prescription not found', Colors.red);
      }
    } catch (e) {
      print("Error viewing prescription: $e");
      Navigator.pop(context); // Close loading dialog if open
      _showSnackBar('Error loading prescription', Colors.red);
    }
  }

// Helper method to build prescription sections
  Widget _buildPrescriptionSection({
    required IconData icon,
    required String title,
    required String content,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12),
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
              Icon(icon, size: 16, color: primaryBlue),
              SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: darkText,
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              content,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[800],
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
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

  String _formatDate(String dateStr) {
    try {
      if (dateStr.contains('T')) {
        DateTime date = DateTime.parse(dateStr);
        return DateFormat('dd MMM yyyy').format(date);
      }
      return dateStr;
    } catch (e) {
      return dateStr;
    }
  }

  String _formatTime(String? timeStr) {
    if (timeStr == null) return '';
    return timeStr;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Completed Treatments',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 20,
              ),
            ),
            if (doctorName != null)
              Text(
                'Dr. $doctorName',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 12,
                ),
              ),
          ],
        ),
        backgroundColor: primaryBlue,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _fetchCompletedTreatments,
          ),
        ],
      ),
      body: isLoading
          ? Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(primaryBlue),
        ),
      )
          : Column(
        children: [
          // Search Bar
          Container(
            color: Colors.white,
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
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
                  hintText: 'Search by patient name, ID...',
                  hintStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
                  prefixIcon: Icon(Icons.search_rounded, color: primaryBlue, size: 22),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                    icon: Icon(Icons.clear_rounded, color: Colors.grey[500], size: 20),
                    onPressed: () => _searchController.clear(),
                  )
                      : null,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 14),
                ),
                style: TextStyle(color: darkText, fontSize: 15),
              ),
            ),
          ),

          if (_searchQuery.isNotEmpty)
            Container(
              color: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Text(
                    'Found ${filteredTreatments.length} treatment${filteredTreatments.length != 1 ? 's' : ''}',
                    style: TextStyle(
                      fontSize: 13,
                      color: primaryBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

          // Stats Summary
          Container(
            color: Colors.white,
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Total Treatments',
                    completedTreatments.length.toString(),
                    Icons.medical_services_rounded,
                    primaryBlue,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'With Prescription',
                    completedTreatments.where((t) => t['hasPrescription'] == true).length.toString(),
                    Icons.assignment_rounded,
                    Colors.green,
                  ),
                ),
              ],
            ),
          ),

          // Treatments List
          Expanded(
            child: filteredTreatments.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _searchQuery.isNotEmpty ? Icons.search_off_rounded : Icons.medical_services_rounded,
                    size: 80,
                    color: Colors.grey[300],
                  ),
                  SizedBox(height: 16),
                  Text(
                    _searchQuery.isNotEmpty
                        ? 'No matching treatments found'
                        : 'No completed treatments',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: darkText,
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Try different search terms',
                        style: TextStyle(color: Colors.grey[500]),
                      ),
                    ),
                ],
              ),
            )
                : ListView.builder(
              padding: EdgeInsets.all(16),
              itemCount: filteredTreatments.length,
              itemBuilder: (context, index) {
                final treatment = filteredTreatments[index];
                return _buildTreatmentCard(treatment);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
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

  Widget _buildTreatmentCard(Map<String, dynamic> treatment) {
    bool hasPrescription = treatment['hasPrescription'] ?? false;
    String patientName = treatment['patientName'] ?? 'Unknown Patient';
    String patientId = treatment['patientId'] ?? '';
    String appointmentId = treatment['appointmentId'] ?? '';
    String slotDate = treatment['slotDate'] ?? '';
    String slotTime = '${treatment['slotStart'] ?? ''} - ${treatment['slotEnd'] ?? ''}';
    String fees = treatment['fees'] ?? '0';

    return Container(
      margin: EdgeInsets.only(bottom: 16),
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
        children: [
          // Header with patient info
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [primaryBlue.withOpacity(0.05), secondaryTeal.withOpacity(0.05)],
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
                    color: primaryBlue,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Text(
                      patientName.isNotEmpty ? patientName[0].toUpperCase() : 'P',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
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
                        patientName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: darkText,
                        ),
                      ),
                      SizedBox(height: 4),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'COMPLETED',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.green,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasPrescription)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_rounded, color: Colors.green, size: 16),
                        SizedBox(width: 4),
                        Text(
                          'Prescribed',
                          style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // Details
          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.calendar_today_rounded, size: 16, color: primaryBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _formatDate(slotDate),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: darkText,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.access_time_rounded, size: 16, color: primaryBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        slotTime,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: darkText,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.person_rounded, size: 16, color: primaryBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Patient ID: ${patientId.substring(0, 8)}...',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  ],
                ),
                Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Consultation Fee',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          '₹$fees',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: primaryBlue,
                          ),
                        ),
                      ],
                    ),
                    if (treatment['paymentMethod'] != null)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              treatment['paymentMethod'] == 'card'
                                  ? Icons.credit_card_rounded
                                  : Icons.phone_android_rounded,
                              size: 14,
                              color: Colors.blue,
                            ),
                            SizedBox(width: 4),
                            Text(
                              treatment['paymentMethod']?.toUpperCase() ?? '',
                              style: TextStyle(
                                color: Colors.blue,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: hasPrescription
                          ? OutlinedButton.icon(
                        onPressed: () {
                          _viewPrescriptionDetails(treatment);
                        },
                        icon: Icon(Icons.visibility_rounded, size: 18),
                        label: Text('View Prescription'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryBlue,
                          side: BorderSide(color: primaryBlue),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 12),
                        ),
                      )
                          : ElevatedButton.icon(
                        onPressed: () => _addPrescription(treatment),
                        icon: Icon(Icons.add_rounded, size: 18),
                        label: Text('Add Prescription'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryBlue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Footer
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.confirmation_number_rounded, size: 14, color: Colors.grey[400]),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Appointment ID: ${appointmentId.substring(0, 8)}...',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[500],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}