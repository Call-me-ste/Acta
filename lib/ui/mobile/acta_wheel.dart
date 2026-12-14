import 'package:flutter/material.dart';

class ActaWheel extends StatelessWidget {
  const ActaWheel({
    super.key,
    required this.label,
    required this.controller,
    required this.height,
    required this.style,
    required this.count,
    required this.text,
    required this.onChange,
    this.looping = false,
  });

  final String label;
  final FixedExtentScrollController controller;
  final double height;
  final TextStyle style;
  final int count;
  final String Function(int) text;
  final ValueChanged<int> onChange;
  final bool looping;

  @override
  Widget build(BuildContext context) {
    Widget row(BuildContext context, int index) =>
        Center(child: Text(text(index), style: style, maxLines: 1));
    return Semantics(
      label: label,
      child: ListWheelScrollView.useDelegate(
        controller: controller,
        physics: const FixedExtentScrollPhysics(),
        itemExtent: height,
        diameterRatio: 2,
        onSelectedItemChanged: onChange,
        childDelegate: looping
            ? ListWheelChildLoopingListDelegate(
                children: List.generate(count, (index) => row(context, index)),
              )
            : ListWheelChildBuilderDelegate(builder: row, childCount: count),
      ),
    );
  }
}
