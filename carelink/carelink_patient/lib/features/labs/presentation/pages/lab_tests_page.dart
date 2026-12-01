import 'package:flutter/material.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/patient_bottom_navigation.dart';
import '../../data/lab_api_service.dart';
import '../../domain/lab_models.dart';
import '../widgets/lab_ui.dart';
import 'lab_test_details_page.dart';
import 'lab_results_page.dart';

class LabTestsPage extends StatefulWidget {
  const LabTestsPage({super.key});
  @override
  State<LabTestsPage> createState() => _LabTestsPageState();
}

class _LabTestsPageState extends State<LabTestsPage> {
  late Future<LabCatalogue> future;
  String category='All Tests', query='';
  final searchController=TextEditingController();
  @override
  void dispose(){searchController.dispose();super.dispose();}
  @override
  void initState() { super.initState(); future=LabApiService.catalogue(); }
  void reload() => setState(() => future=LabApiService.catalogue());
  void results() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LabResultsPage()));
  void details(LabTest t) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LabTestDetailsPage(test:t)));
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: pageBackground,
    body: SafeArea(bottom:false,child: Center(child: ConstrainedBox(constraints:const BoxConstraints(maxWidth:980),
      child: CustomScrollView(slivers:[SliverPadding(padding:const EdgeInsets.all(16),sliver:SliverList(delegate:SliverChildListDelegate([
        Row(children:[Expanded(child: Align(alignment:Alignment.centerLeft,child:Image.asset('assets/images/carelink_logo.png',width:150,height:45,fit:BoxFit.contain,errorBuilder:(_,error,stack)=>const Text('CareLink',style:TextStyle(color:green,fontSize:24,fontWeight:FontWeight.bold))))),
          IconButton(onPressed:results,tooltip:'My tests and reports',icon:const Icon(Icons.assignment_outlined,color:navy))]),
        const SizedBox(height:14),
        Row(children:[const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Lab Tests',style:TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:30)),SizedBox(height:5),Text('Book diagnostic tests and choose your preferred diagnostic center.',style:TextStyle(color:muted,height:1.4))])),
          const SizedBox(width:12),Container(width:84,height:84,decoration:BoxDecoration(color:mint,borderRadius:BorderRadius.circular(22)),child:const Icon(Icons.biotech_outlined,color:green,size:54))]),
        const SizedBox(height:14),
        const Text('Prototype catalogue: sample prices and appointment availability, not live center schedules.',style:TextStyle(color:muted,fontSize:12)),
        const SizedBox(height:12),
        TextField(controller:searchController,onChanged:(v)=>setState(()=>query=v.trim().toLowerCase()),decoration:InputDecoration(hintText:'Search tests or diagnostic centers',prefixIcon:const Icon(Icons.search,color:navy),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:cardBorder)))),
        const SizedBox(height:12),
        FutureBuilder<LabCatalogue>(future:future,builder:(context,snap){
          if(snap.connectionState!=ConnectionState.done) return const Center(child:Padding(padding:EdgeInsets.all(30),child:CircularProgressIndicator()));
          if(snap.hasError) return LabError(message:snap.error.toString(),retry:reload);
          final catalogue=snap.data!;
          final categories=['All Tests',...catalogue.tests.map((t)=>t.category).toSet()];
          final tests=catalogue.tests.where((t)=>(category=='All Tests'||t.category==category)&&('${t.name} ${t.sampleType} ${t.category}'.toLowerCase().contains(query))).toList();
          final centers=catalogue.centers.where((c)=>'${c.name} ${c.address}'.toLowerCase().contains(query)).toList();
          return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[for(final c in categories) Padding(padding:const EdgeInsets.only(right:7),child:ChoiceChip(label:Text(c),selected:category==c,onSelected:(_)=>setState(()=>category=c),selectedColor:mint,avatar:Icon(labIcon(c),color:green,size:18)))])),
            LabHeading('Available Tests',Icons.science_outlined,action:TextButton(onPressed:()=>setState((){category='All Tests';query='';searchController.clear();}),child:const Text('All tests'))),
            if(tests.isEmpty) const LabPanel(child:Text('No matching tests.')),
            for(final t in tests) Padding(padding:const EdgeInsets.only(bottom:8),child:LabPanel(child:Row(children:[CircleAvatar(backgroundColor:mint,foregroundColor:green,child:Icon(labIcon(t.category))),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t.name,style:const TextStyle(color:navy,fontWeight:FontWeight.bold)),Text(t.sampleType,style:const TextStyle(color:muted,fontSize:12)),Text('From ${labMoney(t.minFee)}',style:const TextStyle(color:green,fontWeight:FontWeight.bold))])),const SizedBox(width:8),FilledButton(onPressed:()=>details(t),style:FilledButton.styleFrom(backgroundColor:green,padding:const EdgeInsets.symmetric(horizontal:12,vertical:8)),child:const Text('Book Test'))]))),
            const LabHeading('Available Diagnostic Centers',Icons.local_hospital_outlined),
            if(centers.isEmpty) const LabPanel(child:Text('No matching centers.')),
            for(final c in centers) Padding(padding:const EdgeInsets.only(bottom:8),child:LabPanel(child:Row(children:[const CircleAvatar(backgroundColor:mint,foregroundColor:green,child:Icon(Icons.local_hospital_outlined)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(c.name,style:const TextStyle(color:navy,fontWeight:FontWeight.bold)),Text(c.address,style:const TextStyle(color:muted,fontSize:12))])),TextButton.icon(onPressed:()=>openCenterMap(context,c),icon:const Icon(Icons.location_on_outlined,size:17),label:const Text('Map'))]))),
            const SizedBox(height:10),SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:results,icon:const Icon(Icons.assignment_outlined),label:const Text('My Lab Bookings & Test Results'))),
          ]);
        }),
      ]))) ]),
    ))),bottomNavigationBar:SafeArea(top:false,child:PatientBottomNavigation(selectedTab:'Labs',onUnavailableFeature:(name)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$name is not available.'))))));
}
