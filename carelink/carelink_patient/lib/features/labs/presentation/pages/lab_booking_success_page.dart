import 'package:flutter/material.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import '../widgets/lab_ui.dart';
import 'lab_results_page.dart';

class LabBookingSuccessPage extends StatelessWidget {
  const LabBookingSuccessPage({super.key,required this.booking});
  final LabBooking booking;
  @override
  Widget build(BuildContext context)=>Scaffold(backgroundColor:pageBackground,
    appBar:AppBar(backgroundColor:pageBackground,foregroundColor:navy,title:const Text('Lab Booking')),
    body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),child:ListView(padding:const EdgeInsets.all(20),children:[
      const Icon(Icons.check_circle_outline,color:green,size:72),const SizedBox(height:12),
      const Text('Booking Request Submitted',textAlign:TextAlign.center,style:TextStyle(color:navy,fontSize:24,fontWeight:FontWeight.bold)),const SizedBox(height:8),
      Text(booking.isSample?'Your sample booking is recorded in CareLink. No real diagnostic center has been contacted.':'Your booking is awaiting diagnostic center approval.',textAlign:TextAlign.center,style:const TextStyle(color:muted)),const SizedBox(height:20),
      LabPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Booking #${booking.id}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),const SizedBox(height:8),Text(booking.testName,style:const TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:19)),Text(booking.centerName),Text(labWhen(context,booking.startsAt)),Text(booking.collectionMethod=='home'?'Home collection: ${booking.address}':'Visit diagnostic center'),const Divider(),Text('Status: ${booking.statusLabel}',style:const TextStyle(color:navy,fontWeight:FontWeight.bold)),Text('Total: ${labMoney(booking.fee)}'),Text(booking.paymentStatus=='test_recorded'?'Test checkout recorded — no funds collected.':'Payment due; no funds collected.') ])),
      const SizedBox(height:18),FilledButton(onPressed:()=>Navigator.of(context).pushReplacement(MaterialPageRoute(builder:(_)=>const LabResultsPage())),style:FilledButton.styleFrom(backgroundColor:green),child:const Text('My Lab Bookings & Test Results')),
    ])))));
}
