import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:intl/intl.dart';

class PatientMedicalRecordsPage extends StatefulWidget {
  @override
  _PatientMedicalRecordsPageState createState() => _PatientMedicalRecordsPageState();
}

class _PatientMedicalRecordsPageState extends State<PatientMedicalRecordsPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  final FirebaseStorage _storage = FirebaseStorage.instance;

  bool isLoading = false;
  bool isUploading = false;
  String? userId;

  // Controllers
  final TextEditingController titleController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();
  final TextEditingController doctorNameController = TextEditingController();
  final TextEditingController hospitalNameController = TextEditingController();
  final TextEditingController dateController = TextEditingController();

  // Selected file
  FilePickerResult? selectedFile;
  PlatformFile? pickedFile;
  String? selectedFileName;
  String? selectedFileType;
  String? selectedFileSize;

  // Selected record type
  String selectedRecordType = 'Prescription';
  final List<String> recordTypes = [
    'Prescription',
    'Lab Report',
    'X-Ray',
    'MRI Scan',
    'CT Scan',
    'Discharge Summary',
    'Vaccination Record',
    'Insurance Document',
    'Medical Certificate',
    'Other'
  ];

  // List of uploaded records
  List<Map<String, dynamic>> medicalRecords = [];

  final Color primaryBlue = Color(0xFF2A6EBB);
  final Color secondaryTeal = Color(0xFF4ECDC4);
  final Color backgroundColor = Color(0xFFF8FAFC);
  final Color darkText = Color(0xFF1A365D);

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
  }

  Future<void> _getCurrentUser() async {
    User? user = _auth.currentUser;
    if (user != null) {
      setState(() {
        userId = user.uid;
      });
      _fetchMedicalRecords();
    }
  }

  Future<void> _fetchMedicalRecords() async {
    if (userId == null) return;

    setState(() {
      isLoading = true;
    });

    try {
      DatabaseEvent event = await _database.child('patient_medical_records').child(userId!).once();
      DataSnapshot snapshot = event.snapshot;

      if (snapshot.value != null) {
        Map<dynamic, dynamic> records = snapshot.value as Map<dynamic, dynamic>;
        setState(() {
          medicalRecords = records.entries.map((entry) {
            return {
              'id': entry.key,
              ...Map<String, dynamic>.from(entry.value),
            };
          }).toList();

          // Sort by date (newest first)
          medicalRecords.sort((a, b) {
            DateTime dateA = DateTime.parse(a['uploadDate'] ?? '2000-01-01');
            DateTime dateB = DateTime.parse(b['uploadDate'] ?? '2000-01-01');
            return dateB.compareTo(dateA);
          });
        });
      }
    } catch (e) {
      print("Error fetching records: $e");
      _showSnackBar('Error loading records', Colors.red);
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'pdf', 'doc', 'docx', 'xls', 'xlsx', 'txt'],
        allowMultiple: false,
      );

      if (result != null) {
        setState(() {
          selectedFile = result;
          pickedFile = result.files.first;
          selectedFileName = pickedFile!.name;
          selectedFileType = pickedFile!.extension ?? 'unknown';
          selectedFileSize = _formatFileSize(pickedFile!.size);
        });
      }
    } catch (e) {
      _showSnackBar('Error picking file', Colors.red);
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _getFileIcon(String? extension) {
    if (extension == null) return '📄';
    extension = extension.toLowerCase();

    if (['jpg', 'jpeg', 'png', 'gif', 'bmp'].contains(extension)) {
      return '🖼️';
    } else if (extension == 'pdf') {
      return '📕';
    } else if (['doc', 'docx'].contains(extension)) {
      return '📘';
    } else if (['xls', 'xlsx'].contains(extension)) {
      return '📗';
    } else if (extension == 'txt') {
      return '📃';
    }
    return '📄';
  }

  Future<String?> _uploadFile(PlatformFile file, String recordId) async {
    try {
      // Create a unique filename
      String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      String safeFileName = file.name.replaceAll(RegExp(r'[^a-zA-Z0-9\.\-_]'), '_');
      String fileName = '${userId}_${recordId}_${timestamp}_${safeFileName}';

      Reference storageRef = _storage.ref().child('patient_records').child(userId!).child(fileName);

      UploadTask uploadTask;

      if (file.bytes != null) {
        // File is in memory (web)
        uploadTask = storageRef.putData(file.bytes!);
      } else if (file.path != null) {
        // File is from device storage
        uploadTask = storageRef.putFile(File(file.path!));
      } else {
        throw Exception('No file data available');
      }

      TaskSnapshot snapshot = await uploadTask;
      String downloadUrl = await snapshot.ref.getDownloadURL();

      return downloadUrl;
    } catch (e) {
      print("Error uploading file: $e");
      return null;
    }
  }

  Future<void> _submitRecord() async {
    if (titleController.text.isEmpty) {
      _showSnackBar('Please enter a title', Colors.orange);
      return;
    }

    if (pickedFile == null) {
      _showSnackBar('Please select a file', Colors.orange);
      return;
    }

    setState(() {
      isUploading = true;
    });

    try {
      String recordId = _database.child('patient_medical_records').child(userId!).push().key!;

      // Upload file first
      String? fileUrl = await _uploadFile(pickedFile!, recordId);

      if (fileUrl == null) {
        throw Exception('Failed to upload file');
      }

      // Create record data
      Map<String, dynamic> recordData = {
        'recordId': recordId,
        'title': titleController.text,
        'description': descriptionController.text,
        'recordType': selectedRecordType,
        'doctorName': doctorNameController.text,
        'hospitalName': hospitalNameController.text,
        'recordDate': dateController.text,
        'fileUrl': fileUrl,
        'fileName': selectedFileName,
        'fileType': selectedFileType,
        'fileSize': selectedFileSize,
        'fileIcon': _getFileIcon(selectedFileType),
        'uploadDate': DateTime.now().toIso8601String(),
        'patientId': userId,
      };

      // Save to database
      await _database.child('patient_medical_records').child(userId!).child(recordId).set(recordData);

      // Clear form
      _clearForm();

      // Refresh records
      await _fetchMedicalRecords();

      _showSnackBar('Record uploaded successfully', Colors.green);
    } catch (e) {
      print("Error submitting record: $e");
      _showSnackBar('Error uploading record', Colors.red);
    } finally {
      setState(() {
        isUploading = false;
      });
    }
  }

  void _clearForm() {
    titleController.clear();
    descriptionController.clear();
    doctorNameController.clear();
    hospitalNameController.clear();
    dateController.clear();
    setState(() {
      selectedFile = null;
      pickedFile = null;
      selectedFileName = null;
      selectedFileType = null;
      selectedFileSize = null;
      selectedRecordType = 'Prescription';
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

  Future<void> _selectDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryBlue,
              secondary: secondaryTeal,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        dateController.text = DateFormat('dd/MM/yyyy').format(picked);
      });
    }
  }

  Future<void> _viewFile(String fileUrl, String fileName) async {
    // You can implement file viewing here
    // For now, just show a snackbar
    _showSnackBar('Opening $fileName...', primaryBlue);
  }

  Future<void> _downloadFile(String fileUrl, String fileName) async {
    try {
      // You can implement file download here
      _showSnackBar('Downloading $fileName...', primaryBlue);
    } catch (e) {
      _showSnackBar('Error downloading file', Colors.red);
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
          : SingleChildScrollView(
        child: Column(
          children: [
            // Upload Section
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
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
                        padding: EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: primaryBlue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.upload_file_rounded,
                          color: primaryBlue,
                          size: 20,
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Upload New Record',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: darkText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),

                  // Record Type Dropdown
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedRecordType,
                        isExpanded: true,
                        icon: Icon(Icons.arrow_drop_down, color: primaryBlue),
                        items: recordTypes.map((type) {
                          return DropdownMenuItem(
                            value: type,
                            child: Text(type),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            selectedRecordType = value!;
                          });
                        },
                      ),
                    ),
                  ),
                  SizedBox(height: 12),

                  // Title
                  _buildTextField(
                    controller: titleController,
                    hint: 'Record Title *',
                    icon: Icons.title_rounded,
                  ),
                  SizedBox(height: 12),

                  // Description
                  _buildTextField(
                    controller: descriptionController,
                    hint: 'Description (Optional)',
                    icon: Icons.description_outlined,
                    maxLines: 2,
                  ),
                  SizedBox(height: 12),

                  // Doctor Name
                  _buildTextField(
                    controller: doctorNameController,
                    hint: 'Doctor Name',
                    icon: Icons.person_outline_rounded,
                  ),
                  SizedBox(height: 12),

                  // Hospital Name
                  _buildTextField(
                    controller: hospitalNameController,
                    hint: 'Hospital/Clinic Name',
                    icon: Icons.local_hospital_outlined,
                  ),
                  SizedBox(height: 12),

                  // Date
                  GestureDetector(
                    onTap: _selectDate,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today_rounded,
                              size: 20,
                              color: primaryBlue),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              dateController.text.isEmpty
                                  ? 'Select Date'
                                  : dateController.text,
                              style: TextStyle(
                                color: dateController.text.isEmpty
                                    ? Colors.grey[500]
                                    : darkText,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 12),

                  // File Picker
                  GestureDetector(
                    onTap: _pickFile,
                    child: Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: pickedFile != null
                              ? primaryBlue
                              : Colors.grey[300]!,
                          width: pickedFile != null ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: pickedFile != null
                                  ? Colors.green.withOpacity(0.1)
                                  : primaryBlue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              pickedFile != null
                                  ? _getFileIcon(selectedFileType)
                                  : '📁',
                              style: TextStyle(fontSize: 24),
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pickedFile != null
                                      ? selectedFileName!
                                      : 'Choose File',
                                  style: TextStyle(
                                    color: pickedFile != null
                                        ? darkText
                                        : Colors.grey[500],
                                    fontWeight: pickedFile != null
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (pickedFile != null) ...[
                                  SizedBox(height: 4),
                                  Text(
                                    '${selectedFileType?.toUpperCase()} • $selectedFileSize',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                ],
                                if (pickedFile == null)
                                  Text(
                                    'PDF, DOC, JPG, PNG (Max 10MB)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (pickedFile != null)
                            Icon(Icons.check_circle_rounded,
                                color: Colors.green,
                                size: 24),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 16),

                  // Upload Button
                  Container(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isUploading ? null : _submitRecord,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isUploading
                          ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          ),
                          SizedBox(width: 12),
                          Text('Uploading...'),
                        ],
                      )
                          : Text('Upload Record'),
                    ),
                  ),
                ],
              ),
            ),

            // Records List
            if (medicalRecords.isEmpty)
              Container(
                padding: EdgeInsets.all(32),
                child: Column(
                  children: [
                    Icon(
                      Icons.folder_open_rounded,
                      size: 80,
                      color: Colors.grey[300],
                    ),
                    SizedBox(height: 16),
                    Text(
                      'No medical records yet',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[500],
                      ),
                    ),
                    Text(
                      'Upload your first record above',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[400],
                      ),
                    ),
                  ],
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: NeverScrollableScrollPhysics(),
                padding: EdgeInsets.all(16),
                itemCount: medicalRecords.length,
                itemBuilder: (context, index) {
                  final record = medicalRecords[index];
                  return _buildRecordCard(record);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    int maxLines = 1,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        style: TextStyle(color: darkText),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.grey[500]),
          prefixIcon: Icon(icon, color: primaryBlue, size: 20),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: maxLines > 1 ? 16 : 14,
          ),
        ),
      ),
    );
  }

  Widget _buildRecordCard(Map<String, dynamic> record) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _getRecordTypeColor(record['recordType']).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  record['fileIcon'] ?? '📄',
                  style: TextStyle(fontSize: 20),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record['title'] ?? 'Untitled',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: darkText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      record['recordType'] ?? 'Other',
                      style: TextStyle(
                        fontSize: 12,
                        color: _getRecordTypeColor(record['recordType']),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: primaryBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _formatDate(record['uploadDate']),
                  style: TextStyle(
                    fontSize: 10,
                    color: primaryBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          if (record['description']?.isNotEmpty ?? false) ...[
            SizedBox(height: 8),
            Text(
              record['description'],
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[600],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],

          if (record['doctorName']?.isNotEmpty ?? false) ...[
            SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.person_outline_rounded, size: 14, color: Colors.grey[500]),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Dr. ${record['doctorName']}',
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

          if (record['hospitalName']?.isNotEmpty ?? false) ...[
            SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.local_hospital_outlined, size: 14, color: Colors.grey[500]),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    record['hospitalName'],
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

          if (record['recordDate']?.isNotEmpty ?? false) ...[
            SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.calendar_today_rounded, size: 14, color: Colors.grey[500]),
                SizedBox(width: 4),
                Text(
                  'Record Date: ${record['recordDate']}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ],

          if (record['fileSize']?.isNotEmpty ?? false) ...[
            SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.data_usage_rounded, size: 14, color: Colors.grey[500]),
                SizedBox(width: 4),
                Text(
                  record['fileSize'],
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ],

          SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () => _viewFile(record['fileUrl'], record['fileName']),
                icon: Icon(Icons.visibility_rounded, size: 18),
                label: Text('View'),
                style: TextButton.styleFrom(
                  foregroundColor: primaryBlue,
                ),
              ),
              SizedBox(width: 8),
              TextButton.icon(
                onPressed: () => _downloadFile(record['fileUrl'], record['fileName']),
                icon: Icon(Icons.download_rounded, size: 18),
                label: Text('Download'),
                style: TextButton.styleFrom(
                  foregroundColor: secondaryTeal,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getRecordTypeColor(String? type) {
    switch (type) {
      case 'Prescription':
        return Colors.blue;
      case 'Lab Report':
        return Colors.purple;
      case 'X-Ray':
      case 'MRI Scan':
      case 'CT Scan':
        return Colors.orange;
      case 'Discharge Summary':
        return Colors.teal;
      case 'Vaccination Record':
        return Colors.green;
      case 'Insurance Document':
        return Colors.brown;
      case 'Medical Certificate':
        return Colors.indigo;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return '';
    try {
      DateTime date = DateTime.parse(dateString);
      return DateFormat('dd/MM/yy').format(date);
    } catch (e) {
      return dateString;
    }
  }
}