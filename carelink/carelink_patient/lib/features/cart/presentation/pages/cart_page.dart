import 'package:flutter/material.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../labs/presentation/widgets/lab_ui.dart';
import '../../data/lab_cart_service.dart';
import 'lab_cart_page.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});
  @override
  State<CartPage> createState()=>_CartPageState();
}
class _CartPageState extends State<CartPage> {
  @override
  void initState(){super.initState();LabCartService.refreshBadge();}
  @override
  Widget build(BuildContext context)=>Scaffold(backgroundColor:pageBackground,
    appBar:AppBar(backgroundColor:pageBackground,foregroundColor:navy,scrolledUnderElevation:0,
      title:const Text('Your Cart',style:TextStyle(fontWeight:FontWeight.bold))),
    body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Choose your cart',style:TextStyle(color:navy,fontSize:24,fontWeight:FontWeight.bold)),
      const SizedBox(height:6),const Text('Lab tests and medicine orders are kept separately.',style:TextStyle(color:muted)),
      const SizedBox(height:20),
      LabPanel(child:ValueListenableBuilder<int>(valueListenable:LabCartService.count,builder:(context,count,child)=>ListTile(contentPadding:EdgeInsets.zero,
        leading:const CircleAvatar(backgroundColor:mint,foregroundColor:green,child:Icon(Icons.biotech_outlined)),
        title:const Text('Lab Cart',style:TextStyle(color:navy,fontWeight:FontWeight.bold)),
        subtitle:Text(count==1?'1 selected test':'$count selected tests'),trailing:const Icon(Icons.arrow_forward_ios,color:green,size:18),
        onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const LabCartPage()))))),
      const SizedBox(height:12),
      const LabPanel(child:ListTile(contentPadding:EdgeInsets.zero,enabled:false,
        leading:CircleAvatar(backgroundColor:mint,foregroundColor:muted,child:Icon(Icons.medication_outlined)),
        title:Text('Medicine Cart',style:TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('Coming soon'),trailing:Icon(Icons.lock_outline,size:18))),
    ])))));
}
