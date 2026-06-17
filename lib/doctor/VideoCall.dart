import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:firebase_database/firebase_database.dart';

class DoctorVideoCallPage extends StatefulWidget {
  final Map<String, dynamic> appointment;
  final String doctorId;
  final String doctorName;
  final Map<String, dynamic> patientDetails;

  const DoctorVideoCallPage({
    Key? key,
    required this.appointment,
    required this.doctorId,
    required this.doctorName,
    required this.patientDetails,
  }) : super(key: key);

  @override
  State<DoctorVideoCallPage> createState() => _DoctorVideoCallPageState();
}

class _DoctorVideoCallPageState extends State<DoctorVideoCallPage> {

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  RTCPeerConnection? peerConnection;
  MediaStream? localStream;

  final DatabaseReference db = FirebaseDatabase.instance.ref();

  bool micOn = true;
  bool videoOn = true;

  String callId = "";

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    await localRenderer.initialize();
    await remoteRenderer.initialize();
    createCallId();
  }

  /// Create callId using appointment
  void createCallId() {

    String patientId = widget.appointment['patientId'] ?? "";

    callId =
    "${widget.appointment['appointmentId']}_${widget.doctorId}_$patientId";

    startCall();
  }

  /// Create peer connection
  Future<RTCPeerConnection> createPeerConnectionInstance() async {

    Map<String, dynamic> config = {
      "iceServers": [
        {"urls": "stun:stun.l.google.com:19302"}
      ]
    };

    final pc = await createPeerConnection(config);

    /// Remote video stream
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        remoteRenderer.srcObject = event.streams[0];
        setState(() {});
      }
    };

    /// Send ICE to Firebase
    pc.onIceCandidate = (candidate) {
      if (candidate.candidate != null) {
        db.child("calls/$callId/calleeCandidates")
            .push()
            .set(candidate.toMap());
      }
    };

    return pc;
  }

  /// Open camera
  Future<void> openCamera() async {

    final mediaConstraints = {
      "audio": true,
      "video": {
        "facingMode": "user"
      }
    };

    localStream =
    await navigator.mediaDevices.getUserMedia(mediaConstraints);

    localRenderer.srcObject = localStream;

    for (var track in localStream!.getTracks()) {
      peerConnection?.addTrack(track, localStream!);
    }
  }

  /// Start doctor side call
  Future<void> startCall() async {

    peerConnection = await createPeerConnectionInstance();

    await openCamera();

    /// Store call session
    await db.child("calls/$callId").update({
      "doctorId": widget.doctorId,
      "patientId": widget.appointment['patientId'],
      "status": "ongoing"
    });

    /// Wait for patient OFFER
    db.child("calls/$callId/offer").onValue.listen((event) async {

      if (!event.snapshot.exists) return;

      final offer = Map<String, dynamic>.from(event.snapshot.value as Map);

      await peerConnection!.setRemoteDescription(
        RTCSessionDescription(
          offer['sdp'],
          offer['type'],
        ),
      );

      /// Create answer
      final answer = await peerConnection!.createAnswer();

      await peerConnection!.setLocalDescription(answer);

      await db.child("calls/$callId/answer").set({
        "sdp": answer.sdp,
        "type": answer.type
      });
    });

    /// Listen caller ICE
    db.child("calls/$callId/callerCandidates")
        .onChildAdded
        .listen((event) {

      if (event.snapshot.value == null) return;

      final data = Map<String, dynamic>.from(event.snapshot.value as Map);

      peerConnection?.addCandidate(
        RTCIceCandidate(
          data['candidate'],
          data['sdpMid'],
          data['sdpMLineIndex'],
        ),
      );
    });
  }

  /// Toggle mic
  void toggleMic() {

    micOn = !micOn;

    localStream?.getAudioTracks().forEach((track) {
      track.enabled = micOn;
    });

    setState(() {});
  }

  /// Toggle video
  void toggleVideo() {

    videoOn = !videoOn;

    localStream?.getVideoTracks().forEach((track) {
      track.enabled = videoOn;
    });

    setState(() {});
  }

  /// End call
  Future<void> endCall() async {

    await db.child("calls/$callId").remove();

    localStream?.getTracks().forEach((track) {
      track.stop();
    });

    peerConnection?.close();

    if (!mounted) return;

    Navigator.pop(context);
  }

  @override
  void dispose() {

    localRenderer.dispose();
    remoteRenderer.dispose();

    localStream?.dispose();
    peerConnection?.close();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: Colors.black,

      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(widget.doctorName),
      ),

      body: Column(
        children: [

          Expanded(
            child: Stack(
              children: [

                Positioned.fill(
                  child: RTCVideoView(
                    remoteRenderer,
                    objectFit:
                    RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                ),

                Positioned(
                  right: 20,
                  bottom: 20,
                  width: 120,
                  height: 160,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white),
                    ),
                    child: RTCVideoView(
                      localRenderer,
                      mirror: true,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [

              /// MIC
              IconButton(
                icon: Icon(
                  micOn ? Icons.mic : Icons.mic_off,
                  color: Colors.white,
                ),
                onPressed: toggleMic,
              ),

              /// VIDEO
              IconButton(
                icon: Icon(
                  videoOn ? Icons.videocam : Icons.videocam_off,
                  color: Colors.white,
                ),
                onPressed: toggleVideo,
              ),

              /// END CALL
              IconButton(
                icon: const Icon(Icons.call_end, color: Colors.red),
                onPressed: endCall,
              ),
            ],
          ),

          const SizedBox(height: 20)
        ],
      ),
    );
  }
}