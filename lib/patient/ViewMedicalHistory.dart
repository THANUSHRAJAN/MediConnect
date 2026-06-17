import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';

class MyMedicalRecordsPage extends StatefulWidget {
  @override
  _MyMedicalRecordsPageState createState() => _MyMedicalRecordsPageState();
}

class _MyMedicalRecordsPageState extends State<MyMedicalRecordsPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  bool isLoading = false;
  String? userId;

  // List of prescriptions
  List<Map<String, dynamic>> prescriptions = [];
  List<Map<String, dynamic>> filteredPrescriptions = [];

  // Search controller
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  final Color primaryBlue = Color(0xFF2A6EBB);
  final Color secondaryTeal = Color(0xFF4ECDC4);
  final Color backgroundColor = Color(0xFFF8FAFC);
  final Color darkText = Color(0xFF1A365D);

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
    _searchController.addListener(_onSearchChanged);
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
      _filterPrescriptions();
    });
  }

  void _filterPrescriptions() {
    if (_searchQuery.isEmpty) {
      filteredPrescriptions = List.from(prescriptions);
    } else {
      filteredPrescriptions = prescriptions.where((prescription) {
        final diagnosis = (prescription['diagnosis'] ?? '').toLowerCase();
        final medicines = (prescription['medicines'] ?? '').toLowerCase();
        final doctorName = (prescription['doctorName'] ?? '').toLowerCase();
        final hospitalName = (prescription['hospitalName'] ?? '').toLowerCase();
        final prescriptionDate = (prescription['prescriptionDate'] ?? '').toLowerCase();

        return diagnosis.contains(_searchQuery) ||
            medicines.contains(_searchQuery) ||
            doctorName.contains(_searchQuery) ||
            hospitalName.contains(_searchQuery) ||
            prescriptionDate.contains(_searchQuery);
      }).toList();
    }
  }

  Future<void> _getCurrentUser() async {
    User? user = _auth.currentUser;
    if (user != null) {
      setState(() {
        userId = user.uid;
      });
      _fetchPrescriptions();
    }
  }

  Future<void> _fetchPrescriptions() async {
    if (userId == null) return;

    setState(() {
      isLoading = true;
    });

    try {
      // Fetch from patient_prescriptions node
      DatabaseEvent event = await _database.child('patient_prescriptions').child(userId!).once();
      DataSnapshot snapshot = event.snapshot;

      if (snapshot.value != null) {
        Map<dynamic, dynamic> records = snapshot.value as Map<dynamic, dynamic>;
        setState(() {
          prescriptions = records.entries.map((entry) {
            return {
              'id': entry.key,
              ...Map<String, dynamic>.from(entry.value),
            };
          }).toList();

          // Sort by date (newest first)
          prescriptions.sort((a, b) {
            DateTime dateA = DateTime.parse(a['timestamp'] ?? a['prescriptionDate'] ?? '2000-01-01');
            DateTime dateB = DateTime.parse(b['timestamp'] ?? b['prescriptionDate'] ?? '2000-01-01');
            return dateB.compareTo(dateA);
          });

          // Initialize filtered prescriptions
          filteredPrescriptions = List.from(prescriptions);
        });
      } else {
        setState(() {
          prescriptions = [];
          filteredPrescriptions = [];
        });
      }
    } catch (e) {
      print("Error fetching prescriptions: $e");
      _showSnackBar('Error loading prescriptions', Colors.red);
    } finally {
      setState(() {
        isLoading = false;
      });
    }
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

  Future<void> _viewPrescriptionDetails(Map<String, dynamic> prescription) async {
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
                        _buildDetailSection(
                          icon: Icons.local_hospital_rounded,
                          title: 'Diagnosis',
                          content: prescription['diagnosis'] ?? 'N/A',
                        ),
                        SizedBox(height: 12),

                        // Medicines Section
                        _buildDetailSection(
                          icon: Icons.medication_rounded,
                          title: 'Medicines Prescribed',
                          content: prescription['medicines'] ?? 'N/A',
                        ),

                        // Dosage Section (if available)
                        if (prescription['dosage'] != null && prescription['dosage'].toString().isNotEmpty) ...[
                          SizedBox(height: 12),
                          _buildDetailSection(
                            icon: Icons.science_rounded,
                            title: 'Dosage Instructions',
                            content: prescription['dosage'],
                          ),
                        ],

                        // Duration Section (if available)
                        if (prescription['duration'] != null && prescription['duration'].toString().isNotEmpty) ...[
                          SizedBox(height: 12),
                          _buildDetailSection(
                            icon: Icons.timer_rounded,
                            title: 'Duration',
                            content: prescription['duration'],
                          ),
                        ],

                        // Instructions Section (if available)
                        if (prescription['instructions'] != null && prescription['instructions'].toString().isNotEmpty) ...[
                          SizedBox(height: 12),
                          _buildDetailSection(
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

                        // Doctor's Signature and Time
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
  }

  Widget _buildDetailSection({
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

  String _formatDate(String? dateString) {
    if (dateString == null) return '';
    try {
      // Try to parse if it's a full ISO date
      if (dateString.contains('T')) {
        DateTime date = DateTime.parse(dateString);
        return DateFormat('dd MMM yyyy').format(date);
      }
      return dateString;
    } catch (e) {
      return dateString;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'My Prescriptions',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 20,
          ),
        ),
        backgroundColor: primaryBlue,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _fetchPrescriptions,
          ),
        ],
      ),
      body: Column(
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
                  hintText: 'Search by diagnosis, medicine, doctor...',
                  hintStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
                  prefixIcon: Icon(Icons.search_rounded, color: primaryBlue, size: 22),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                    icon: Icon(Icons.clear_rounded, color: Colors.grey[500], size: 20),
                    onPressed: () {
                      _searchController.clear();
                    },
                  )
                      : null,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 14),
                ),
                style: TextStyle(color: darkText, fontSize: 15),
              ),
            ),
          ),

          // Results count when searching
          if (_searchQuery.isNotEmpty && !isLoading)
            Container(
              color: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Text(
                    'Found ${filteredPrescriptions.length} prescription${filteredPrescriptions.length != 1 ? 's' : ''}',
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
          if (!isLoading && prescriptions.isNotEmpty)
            Container(
              color: Colors.white,
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      'Total Prescriptions',
                      prescriptions.length.toString(),
                      Icons.assignment_rounded,
                      primaryBlue,
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      'This Month',
                      prescriptions.where((p) {
                        if (p['prescriptionDate'] == null) return false;
                        try {
                          DateTime date = DateFormat('dd/MM/yyyy').parse(p['prescriptionDate']);
                          return date.month == DateTime.now().month &&
                              date.year == DateTime.now().year;
                        } catch (e) {
                          return false;
                        }
                      }).length.toString(),
                      Icons.calendar_month_rounded,
                      Colors.green,
                    ),
                  ),
                ],
              ),
            ),

          // Prescriptions List
          Expanded(
            child: isLoading
                ? Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(primaryBlue),
              ),
            )
                : filteredPrescriptions.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _searchQuery.isNotEmpty ? Icons.search_off_rounded : Icons.assignment_rounded,
                    size: 100,
                    color: Colors.grey[300],
                  ),
                  SizedBox(height: 20),
                  Text(
                    _searchQuery.isNotEmpty ? 'No matching prescriptions' : 'No prescriptions yet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: darkText,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    _searchQuery.isNotEmpty
                        ? 'Try different search terms'
                        : 'Your prescriptions from doctors will appear here',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            )
                : ListView.builder(
              padding: EdgeInsets.all(16),
              itemCount: filteredPrescriptions.length,
              itemBuilder: (context, index) {
                final prescription = filteredPrescriptions[index];
                return _buildPrescriptionCard(prescription);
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

  Widget _buildPrescriptionCard(Map<String, dynamic> prescription) {
    // Check if prescription matches search query for highlighting
    final bool matchesSearch = _searchQuery.isNotEmpty && (
        (prescription['diagnosis'] ?? '').toLowerCase().contains(_searchQuery) ||
            (prescription['medicines'] ?? '').toLowerCase().contains(_searchQuery) ||
            (prescription['doctorName'] ?? '').toLowerCase().contains(_searchQuery) ||
            (prescription['hospitalName'] ?? '').toLowerCase().contains(_searchQuery)
    );

    return GestureDetector(
      onTap: () => _viewPrescriptionDetails(prescription),
      child: Container(
        margin: EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: matchesSearch ? Border.all(color: primaryBlue, width: 2) : null,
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
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: primaryBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.assignment_rounded,
                    color: primaryBlue,
                    size: 24,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prescription['diagnosis'] ?? 'Prescription',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: darkText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                              'Prescription',
                              style: TextStyle(
                                fontSize: 10,
                                color: primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            prescription['prescriptionDate'] ?? '',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey[500],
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
                    color: primaryBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.visibility_rounded,
                    size: 20,
                    color: primaryBlue,
                  ),
                ),
              ],
            ),

            SizedBox(height: 12),

            // Medicines preview
            Container(
              padding: EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                prescription['medicines'] ?? 'No medicines specified',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[700],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            SizedBox(height: 12),

            // Details Row
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                if (prescription['doctorName']?.isNotEmpty ?? false)
                  _buildInfoChip(
                    icon: Icons.person_outline_rounded,
                    text: 'Dr. ${prescription['doctorName']}',
                    highlight: _searchQuery.isNotEmpty &&
                        (prescription['doctorName'] ?? '').toLowerCase().contains(_searchQuery),
                  ),
                if (prescription['hospitalName']?.isNotEmpty ?? false)
                  _buildInfoChip(
                    icon: Icons.local_hospital_outlined,
                    text: prescription['hospitalName'],
                    highlight: _searchQuery.isNotEmpty &&
                        (prescription['hospitalName'] ?? '').toLowerCase().contains(_searchQuery),
                  ),
                if (prescription['followUpDate']?.isNotEmpty ?? false)
                  _buildInfoChip(
                    icon: Icons.calendar_month_rounded,
                    text: 'Follow-up: ${prescription['followUpDate']}',
                    color: Colors.orange,
                  ),
              ],
            ),

            if (prescription['instructions']?.isNotEmpty ?? false) ...[
              SizedBox(height: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.note_alt_rounded,
                      size: 14,
                      color: Colors.grey[500],
                    ),
                    SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        prescription['instructions'],
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey[600],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip({
    required IconData icon,
    required String text,
    bool highlight = false,
    Color color = Colors.blue,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlight ? primaryBlue.withOpacity(0.1) : Colors.grey[100],
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: highlight ? primaryBlue : color,
          ),
          SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              color: highlight ? primaryBlue : Colors.grey[600],
              fontWeight: highlight ? FontWeight.w600 : FontWeight.normal,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}