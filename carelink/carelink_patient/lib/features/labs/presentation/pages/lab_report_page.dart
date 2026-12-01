import 'package:flutter/material.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../data/lab_api_service.dart';
import '../../domain/lab_models.dart';
import '../widgets/lab_ui.dart';

class LabReportPage extends StatefulWidget{
  const LabReportPage({super.key,required this.booking});
  final LabBooking booking;
  @override
  State<LabReportPage> createState()=>_LabReportPageState();
}
class _LabReportPageState extends State<LabReportPage>{
  late Future<LabReport> future;
  @override
  void initState(){super.initState();future=LabApiService.report(widget.booking.id);}
  @override
  Widget build(BuildContext context)=>Scaffold(backgroundColor:pageBackground,appBar:AppBar(backgroundColor:pageBackground,foregroundColor:navy,title:const Text('Detailed Report')),body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
    LabPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(widget.booking.testName,style:const TextStyle(color:navy,fontSize:20,fontWeight:FontWeight.bold)),Text(widget.booking.centerName),Text(labWhen(context,widget.booking.startsAt))])),const SizedBox(height:12),
    FutureBuilder<LabReport>(future:future,builder:(context,snap){if(snap.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());if(snap.hasError)return LabError(message:snap.error.toString(),retry:()=>setState(()=>future=LabApiService.report(widget.booking.id)));final r=snap.data!;return LabPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Report from diagnostic center',style:TextStyle(color:navy,fontWeight:FontWeight.bold)),const SizedBox(height:8),Text(r.filename),const SizedBox(height:8),Text(r.summary.isEmpty?'No separate summary supplied. Refer to the PDF.':r.summary,style:const TextStyle(color:navy,height:1.4)),const SizedBox(height:10),FilledButton.icon(onPressed:()=>openLabLink(context,LabApiService.reportDownload(widget.booking.id)),icon:const Icon(Icons.download),label:const Text('Download PDF'),style:FilledButton.styleFrom(backgroundColor:green))]));}),
  ])));
}
