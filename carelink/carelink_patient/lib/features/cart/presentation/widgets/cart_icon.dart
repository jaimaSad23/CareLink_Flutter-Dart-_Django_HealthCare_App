import 'package:flutter/material.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../data/lab_cart_service.dart';
import '../pages/cart_page.dart';

/// The same cart entry point is used by every patient header.
class CartIcon extends StatefulWidget {
  const CartIcon({super.key, this.size=26, this.width=40});
  final double size, width;
  @override
  State<CartIcon> createState()=>_CartIconState();
}
class _CartIconState extends State<CartIcon> {
  @override
  void initState(){super.initState(); LabCartService.refreshBadge();}
  @override
  Widget build(BuildContext context)=>SizedBox(width:widget.width,height:40,child:IconButton(
    tooltip:'Cart',padding:EdgeInsets.zero,constraints:const BoxConstraints(),
    onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const CartPage())),
    icon:ValueListenableBuilder<int>(valueListenable:LabCartService.count,builder:(context,count,child)=>Stack(clipBehavior:Clip.none,children:[
      Icon(Icons.shopping_cart_outlined,color:navy,size:widget.size),
      if(count>0) Positioned(right:-1,top:-1,child:Container(width:8,height:8,decoration:const BoxDecoration(color:Colors.red,shape:BoxShape.circle))),
    ])),
  ));
}
