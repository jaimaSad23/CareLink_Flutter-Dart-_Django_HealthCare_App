import 'package:flutter/material.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../payments/domain/payment_details.dart';
import '../../../payments/presentation/pages/payment_page.dart';
import '../../data/lab_api_service.dart';
import '../../domain/lab_models.dart';
import '../widgets/lab_ui.dart';
import 'lab_booking_success_page.dart';

class LabTestDetailsPage extends StatefulWidget {
  const LabTestDetailsPage({super.key,required this.test});
  final LabTest test;
  @override
  State<LabTestDetailsPage> createState() => _LabTestDetailsPageState();
}

class _LabTestDetailsPageState extends State<LabTestDetailsPage> {
  late Future<List<LabOffering>> offeringFuture;
  Future<List<LabSlot>>? slotsFuture;
  LabOffering? offering;
  LabSlot? selectedSlot;
  DateTime? day;
  String method='center';
  final address=TextEditingController();
  bool checkoutOpen=false;
  @override
  void initState(){super.initState();offeringFuture=LabApiService.offerings(widget.test.id);}
  @override
  void dispose(){address.dispose();super.dispose();}
  void choose(LabOffering o){setState((){offering=o;selectedSlot=null;day=null;method='center';slotsFuture=LabApiService.slots(o.id);});}
  void reload(){setState((){offeringFuture=LabApiService.offerings(widget.test.id);offering=null;slotsFuture=null;selectedSlot=null;day=null;method='center';});}
  double get amount => offering==null?widget.test.minFee:offering!.fee+(method=='home'?offering!.homeFee:0);
  DateTime dateKey(LabSlot s)=>DateTime.utc(s.dhaka.year,s.dhaka.month,s.dhaka.day);
  Future<void> book() async {
    final o=offering; final slot=selectedSlot;
    if(o==null||slot==null||checkoutOpen)return;
    if(method=='home'&&address.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter a collection address.')));return;}
    final selectedMethod=method, selectedAddress=method=='home'?address.text.trim():'';
    final fee=amount;
    setState(()=>checkoutOpen=true);
    final receipt=await Navigator.of(context).push<LabBooking>(MaterialPageRoute(builder:(_)=>PaymentPage<LabBooking>(
      details:PaymentDetails(title:widget.test.name,subtitle:'${o.center.name}\n${labWhen(context,slot.startsAt)}\n${selectedMethod=='home'?'Home collection':'Visit diagnostic center'}${selectedMethod=='home'?'\n$selectedAddress':''}',amount:fee,amountLabel:'Lab Test Fee${selectedMethod=='home'?' + Collection':''}',payLaterTitle:'Pay at Collection',payLaterSubtitle:'Pay at the diagnostic center or at sample collection'),
      onConfirm:(p)=>LabApiService.book(slotId:slot.id,method:selectedMethod,address:selectedAddress,payment:p),
    )));
    if(!mounted)return;
    setState(()=>checkoutOpen=false);
    if(receipt!=null){
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder:(_)=>LabBookingSuccessPage(booking:receipt)));
    }else{
      // A lost response may still have committed. Refresh available slots before retrying.
      choose(o);
    }
  }
  @override
  Widget build(BuildContext context){
    final t=widget.test;
    return Scaffold(backgroundColor:pageBackground,appBar:AppBar(backgroundColor:pageBackground,foregroundColor:navy,title:const Text('Test Details',style:TextStyle(fontWeight:FontWeight.bold)),scrolledUnderElevation:0),
      body:SafeArea(bottom:false,child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:700),child:ListView(padding:const EdgeInsets.fromLTRB(16,6,16,24),children:[
        LabPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Container(width:74,height:74,decoration:BoxDecoration(color:mint,borderRadius:BorderRadius.circular(16)),child:Icon(labIcon(t.category),color:green,size:42)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t.name,style:const TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:21)),Text(t.sampleType,style:const TextStyle(color:muted)),Text(labMoney(amount),style:const TextStyle(color:green,fontWeight:FontWeight.bold,fontSize:24))]))]),const SizedBox(height:10),Wrap(spacing:6,runSpacing:6,children:[if(t.reportHours!=null)Chip(avatar:const Icon(Icons.schedule,size:17,color:green),label:Text('Estimated report: ${t.reportHours}h'))else const Chip(label:Text('Report timing: ask center')),if(offering?.center.isSample??true)const Chip(label:Text('Sample catalogue'))]),if(t.description.isNotEmpty)Text(t.description,style:const TextStyle(color:muted,height:1.4))])),
        const LabHeading('Choose Diagnostic Center',Icons.local_hospital_outlined),
        FutureBuilder<List<LabOffering>>(future:offeringFuture,builder:(context,snap){
          if(snap.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
          if(snap.hasError)return LabError(message:snap.error.toString(),retry:reload);
          final options=snap.data!;
          if(options.isEmpty)return const LabPanel(child:Text('No centers currently offer this test.'));
          return Column(children:[for(final o in options)Padding(padding:const EdgeInsets.only(bottom:8),child:LabPanel(child:Row(children:[
            Expanded(child:InkWell(onTap:()=>choose(o),child:Row(children:[Icon(offering?.id==o.id?Icons.radio_button_checked:Icons.radio_button_unchecked,color:offering?.id==o.id?green:muted),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(o.center.name,style:const TextStyle(color:navy,fontWeight:FontWeight.bold)),Text(o.center.address,style:const TextStyle(color:muted,fontSize:12)),Text(labMoney(o.fee),style:const TextStyle(color:green,fontWeight:FontWeight.w600))]))]))),IconButton(onPressed:()=>openCenterMap(context,o.center),tooltip:'See Map',icon:const Icon(Icons.location_on_outlined,color:green))])))]);
        }),
        const LabHeading('Available Slot',Icons.calendar_month_outlined),
        if(offering==null)const LabPanel(child:Text('Select a diagnostic center first.'))else FutureBuilder<List<LabSlot>>(future:slotsFuture,builder:(context,snap){
          if(snap.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
          if(snap.hasError)return LabError(message:snap.error.toString(),retry:()=>choose(offering!));
          final slots=snap.data!;
          if(slots.isEmpty)return const LabPanel(child:Text('No future slots available for this center.'));
          final days=slots.map(dateKey).toSet().toList();
          return LabPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Select date (Bangladesh time)',style:TextStyle(color:muted)),const SizedBox(height:6),Wrap(spacing:6,runSpacing:6,children:[for(final d in days)ChoiceChip(label:Text(MaterialLocalizations.of(context).formatMediumDate(d)),selected:day==d,selectedColor:mint,onSelected:(_)=>setState((){day=d;selectedSlot=null;}))]),const SizedBox(height:12),const Text('Select time',style:TextStyle(color:muted)),const SizedBox(height:6),if(day==null)const Text('Choose a date to see times.')else Wrap(spacing:6,runSpacing:6,children:[for(final s in slots.where((s)=>dateKey(s)==day))ChoiceChip(label:Text(labTime(context,s.startsAt)),selected:selectedSlot?.id==s.id,selectedColor:mint,onSelected:(_)=>setState(()=>selectedSlot=s))]) ]));
        }),
        const LabHeading('Collection Method',Icons.home_work_outlined),
        LabPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          ListTile(contentPadding:EdgeInsets.zero,leading:Icon(method=='center'?Icons.radio_button_checked:Icons.radio_button_unchecked,color:green),title:const Text('Visit Diagnostic Center',style:TextStyle(color:navy,fontWeight:FontWeight.w600)),subtitle:const Text('Go to the selected center for sample collection.'),onTap:()=>setState(()=>method='center')),
          const Divider(height:1),
          ListTile(contentPadding:EdgeInsets.zero,leading:Icon(method=='home'?Icons.radio_button_checked:Icons.radio_button_unchecked,color:offering?.homeCollection==true?green:muted),title:const Text('Home Sample Collection',style:TextStyle(color:navy,fontWeight:FontWeight.w600)),subtitle:Text(offering?.homeCollection==true?'Collection fee: ${labMoney(offering!.homeFee)}':'Not available for this offering.'),enabled:offering?.homeCollection==true,onTap:offering?.homeCollection==true?()=>setState(()=>method='home'):null),
          if(method=='home')TextField(controller:address,maxLength:300,maxLines:2,decoration:const InputDecoration(labelText:'Collection address',hintText:'Use a sample address in this project')),
        ])),
        const LabHeading('Preparation',Icons.description_outlined),
        LabPanel(child:Text(t.preparation.isEmpty?'Confirm preparation with your diagnostic center.':t.preparation,style:const TextStyle(color:navy,height:1.4))),
      ])))),
      bottomNavigationBar:SafeArea(top:false,child:Container(color:Colors.white,padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(labMoney(amount),style:const TextStyle(color:green,fontSize:22,fontWeight:FontWeight.bold)),Text(offering==null?'Starting fee':'Total fee',style:const TextStyle(color:muted))])),Expanded(child:FilledButton.icon(onPressed:selectedSlot==null||checkoutOpen?null:book,icon:const Icon(Icons.arrow_forward),label:const Text('Book Test'),style:FilledButton.styleFrom(backgroundColor:green,minimumSize:const Size(0,52))))]))));
  }
}
