import 'package:flutter/material.dart';
import '../services/room_service.dart';

class CreateRoomDialog extends StatefulWidget {
  const CreateRoomDialog({super.key});

  @override
  State<CreateRoomDialog> createState() => _CreateRoomDialogState();
}

class _CreateRoomDialogState extends State<CreateRoomDialog> {
  final TextEditingController _roomNameController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Create New Room"),
      content: TextField(
        controller: _roomNameController,
        decoration: const InputDecoration(hintText: "Enter room name..."),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          onPressed: () async {
            if (_roomNameController.text.trim().isNotEmpty) {
              await RoomService().createRoom(_roomNameController.text.trim());
              Navigator.pop(context);
            }
          },
          child: const Text("Create"),
        ),
      ],
    );
  }
}