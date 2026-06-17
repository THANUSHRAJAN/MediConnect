import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:firebase_database/firebase_database.dart';

class PatientVideoCallPage extends StatefulWidget {

  final Map<String,dynamic> appointment;
  final String doctorId;
  final String doctorName;
  final Map<String,dynamic> patientDetails;

  const PatientVideoCallPage({
    Key? key,
    required this.appointment,
    required this.doctorId,
    required this.doctorName,
    required this.patientDetails,
  }) : super(key:key);

  @override
  State<PatientVideoCallPage> createState() => _PatientVideoCallPageState();
}

class _PatientVideoCallPageState extends State<PatientVideoCallPage>{

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  RTCPeerConnection? peerConnection;
  MediaStream? localStream;

  final db = FirebaseDatabase.instance.ref();

  String callId = "";

  bool micOn = true;
  bool videoOn = true;

  @override
  void initState(){
    super.initState();
    initialize();
  }

  Future<void> initialize() async{

    await localRenderer.initialize();
    await remoteRenderer.initialize();

    generateCallId();
  }

  void generateCallId(){

    String patientId = widget.appointment['patientId'];

    callId =
    "${widget.appointment['appointmentId']}_${widget.doctorId}_$patientId";

    startCall();
  }

  Future<RTCPeerConnection> createPeer() async{

    final config = {
      "iceServers":[
        {"urls":"stun:stun.l.google.com:19302"}
      ]
    };

    final pc = await createPeerConnection(config);

    pc.onTrack = (event){
      if(event.streams.isNotEmpty){
        remoteRenderer.srcObject = event.streams[0];
        setState(() {});
      }
    };

    pc.onIceCandidate = (candidate){

      if(candidate.candidate != null){

        db.child("calls/$callId/callerCandidates")
            .push()
            .set(candidate.toMap());
      }
    };

    return pc;
  }

  Future<void> openCamera() async{

    localStream = await navigator.mediaDevices.getUserMedia({
      "video":true,
      "audio":true
    });

    localRenderer.srcObject = localStream;

    for(var track in localStream!.getTracks()){
      peerConnection?.addTrack(track, localStream!);
    }
  }

  Future<void> startCall() async{

    peerConnection = await createPeer();

    await openCamera();

    /// CREATE OFFER
    RTCSessionDescription offer =
    await peerConnection!.createOffer();

    await peerConnection!.setLocalDescription(offer);

    await db.child("calls/$callId").set({
      "doctorId": widget.doctorId,
      "patientId": widget.appointment['patientId'],
      "status":"calling"
    });

    await db.child("calls/$callId/offer").set({
      "sdp":offer.sdp,
      "type":offer.type
    });

    /// LISTEN ANSWER
    db.child("calls/$callId/answer")
        .onValue
        .listen((event) async{

      if(!event.snapshot.exists) return;

      final answer =
      Map<String,dynamic>.from(event.snapshot.value as Map);

      await peerConnection!.setRemoteDescription(
          RTCSessionDescription(
              answer['sdp'],
              answer['type']
          )
      );
    });

    /// LISTEN ICE
    db.child("calls/$callId/calleeCandidates")
        .onChildAdded
        .listen((event){

      final data =
      Map<String,dynamic>.from(event.snapshot.value as Map);

      peerConnection?.addCandidate(
          RTCIceCandidate(
            data['candidate'],
            data['sdpMid'],
            data['sdpMLineIndex'],
          )
      );
    });
  }

  void toggleMic(){

    micOn = !micOn;

    localStream?.getAudioTracks().forEach((track){
      track.enabled = micOn;
    });

    setState(() {});
  }

  void toggleVideo(){

    videoOn = !videoOn;

    localStream?.getVideoTracks().forEach((track){
      track.enabled = videoOn;
    });

    setState(() {});
  }

  Future<void> endCall() async{

    await db.child("calls/$callId").remove();

    localStream?.getTracks().forEach((track){
      track.stop();
    });

    peerConnection?.close();

    if(!mounted) return;

    Navigator.pop(context);
  }

  @override
  void dispose(){

    localRenderer.dispose();
    remoteRenderer.dispose();

    localStream?.dispose();
    peerConnection?.close();

    super.dispose();
  }

  @override
  Widget build(BuildContext context){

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
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                ),

                Positioned(
                  right:20,
                  bottom:20,
                  width:120,
                  height:160,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white),
                    ),
                    child: RTCVideoView(
                      localRenderer,
                      mirror:true,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height:10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [

              IconButton(
                icon: Icon(
                    micOn ? Icons.mic : Icons.mic_off,
                    color: Colors.white
                ),
                onPressed: toggleMic,
              ),

              IconButton(
                icon: Icon(
                    videoOn ? Icons.videocam : Icons.videocam_off,
                    color: Colors.white
                ),
                onPressed: toggleVideo,
              ),

              IconButton(
                icon: const Icon(
                    Icons.call_end,
                    color: Colors.red
                ),
                onPressed: endCall,
              ),
            ],
          ),

          const SizedBox(height:20)
        ],
      ),
    );
  }
}