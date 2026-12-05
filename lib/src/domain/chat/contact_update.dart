import 'package:voosu_sdk/src/domain/chat/dialog.dart';

class ContactUpdateEvent {
  final Dialog contact;
  final String what;

  ContactUpdateEvent(this.what, this.contact);
}
