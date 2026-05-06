import 'dart:io';
import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';

class ApodViewerScreen extends StatefulWidget {
  final String imagePath;

  const ApodViewerScreen({
    required this.imagePath,
    super.key,
  });

  @override
  State<ApodViewerScreen> createState() => _ApodViewerScreenState();
}

class _ApodViewerScreenState extends State<ApodViewerScreen> {
  late PhotoViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PhotoViewController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0F1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0F1A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Astronomy Picture of the Day',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        centerTitle: true,
      ),
      body: PhotoView(
        controller: _controller,
        imageProvider: FileImage(File(widget.imagePath)),
        minScale: PhotoViewComputedScale.contained * 0.8,
        maxScale: PhotoViewComputedScale.covered * 3,
        initialScale: PhotoViewComputedScale.contained,
        basePosition: Alignment.center,
        loadingBuilder: (context, event) => Center(
          child: CircularProgressIndicator(
            value: event == null ? null : event.cumulativeBytesLoaded / (event.expectedTotalBytes ?? 1),
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      ),
    );
  }
}
