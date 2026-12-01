import 'package:flutter/material.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import '../../data/lab_api_service.dart';
import '../widgets/lab_ui.dart';
import 'lab_report_page.dart';
import '../../../ai_assistant/presentation/pages/ai_assistant_page.dart';

class LabResultsPage extends StatefulWidget {
  const LabResultsPage({super.key});
  @override
  State<LabResultsPage> createState()=>_LabResultsPageState();
}
class _LabResultsPageState extends State<LabResultsPage>{
  late Future<List<LabBooking>> future;
  @override
  void initState(){super.initState();future=LabApiService.bookings();}
  Future<void> refresh() async {final f=LabApiService.bookings();setState(()=>future=f);try{await f;}catch(_){}}
  Widget card(LabBooking b)=>Padding(padding:const EdgeInsets.only(bottom:9),child:LabPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const CircleAvatar(backgroundColor:mint,foregroundColor:green,child:Icon(Icons.science_outlined)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(b.testName,style:const TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:16)),Text(b.centerName,style:const TextStyle(color:muted)),Text(labWhen(context,b.startsAt),style:const TextStyle(color:muted,fontSize:12))]))]),
    const SizedBox(height:10),Wrap(spacing:8,runSpacing:6,children:[Chip(label:Text(b.statusLabel),backgroundColor:b.status=='completed'?mint:const Color(0xFFFFF3DC)),Text(labMoney(b.fee),style:const TextStyle(color:green,fontWeight:FontWeight.w600)),if(b.isSample)const Text('Sample booking',style:TextStyle(color:muted,fontSize:12))]),
    if(b.paymentStatus!=null)Padding(padding:const EdgeInsets.only(bottom:8),child:Text(b.paymentStatus=='test_recorded'?'Test checkout recorded; no funds collected.':'Payment due.',style:const TextStyle(color:muted,fontSize:12))),
    if(b.hasReport)Wrap(spacing:8,runSpacing:6,children:[OutlinedButton.icon(onPressed:()=>openLabLink(context,LabApiService.reportDownload(b.id)),icon:const Icon(Icons.download),label:const Text('Download PDF')),FilledButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>LabReportPage(booking:b))),style:FilledButton.styleFrom(backgroundColor:green),icon:const Icon(Icons.visibility_outlined),label:const Text('View Report'))])else if(b.status=='processing')const Text('Sample collected. Report is being prepared.',style:TextStyle(color:muted))else if(b.status=='pending')const Text('Waiting for approval.',style:TextStyle(color:muted)),
  ])));
  @override
  Widget build(BuildContext context)=>Scaffold(backgroundColor:pageBackground,appBar:AppBar(backgroundColor:pageBackground,foregroundColor:navy,title:const Text('Test Results',style:TextStyle(fontWeight:FontWeight.bold)),actions:[IconButton(onPressed:refresh,tooltip:'Refresh',icon:const Icon(Icons.refresh))]),body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:700),child:RefreshIndicator(onRefresh:refresh,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:[
    const Text('Recent Test Summaries',style:TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:23)),const Text('Your bookings and reports',style:TextStyle(color:muted)),
    FutureBuilder<List<LabBooking>>(future:future,builder:(context,snap){
      if(snap.connectionState!=ConnectionState.done)return const Center(child:Padding(padding:EdgeInsets.all(30),child:CircularProgressIndicator()));
      if(snap.hasError)return LabError(message:snap.error.toString(),retry:refresh);
      final all=snap.data!;final completed=all.where((b)=>b.status=='completed').toList();final ongoing=all.where((b)=>['pending','confirmed','processing'].contains(b.status)).toList();final closed=all.where((b)=>['declined','cancelled'].contains(b.status)).toList();
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const LabHeading('Completed Tests',Icons.check_circle_outline),if(completed.isEmpty)const LabPanel(child:Text('No completed reports yet.')),for(final b in completed)card(b),const LabHeading('Bookings / In Progress',Icons.schedule),if(ongoing.isEmpty)const LabPanel(child:Text('No current lab bookings.')),for(final b in ongoing)card(b),if(closed.isNotEmpty)const LabHeading('Closed Bookings',Icons.event_busy_outlined),for(final b in closed)card(b)]);
    }),const SizedBox(height:12),LabPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('AI Insights & Recommendations',style:TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:17)),const SizedBox(height:6),const Text('Ask the AI Assistant about general test information. Do not share private medical records in this development app.',style:TextStyle(color:muted)),TextButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const AIAssistantPage())),icon:const Icon(Icons.smart_toy_outlined),label:const Text('Open AI Assistant'))])),
  ]))))));
}
