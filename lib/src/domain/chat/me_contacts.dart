part of 'me.dart';

mixin MeContactsMixin on MeBase {
  @override
  void dropLocalState() {
    _contacts.clear();
    super.dropLocalState();
  }

  List<Dialog> get dialogs {
    return _contacts.values.toList();
  }

  void setMsgReadRecv(String contactName, String what, int seq, DateTime? ts) {
    var cont = _contacts[contactName];
    int? oldVal;
    var doUpdate = false;

    if (cont != null) {
      this.seq = seq;
      cont.seq = cont.seq ?? 0;
      cont.read = cont.read ?? 0;
      cont.recv = cont.recv ?? 0;
      switch (what) {
        case 'recv':
          oldVal = cont.recv;
          cont.recv = max(cont.recv ?? 0, seq);
          doUpdate = (oldVal != cont.recv);
          break;
        case 'read':
          oldVal = cont.read;
          cont.read = max(cont.read ?? 0, seq);
          doUpdate = (oldVal != cont.read);
          break;
        case 'msg':
          oldVal = cont.seq;
          cont.seq = max(cont.seq ?? 0, seq);
          if (cont.touched == null ||
              (ts != null && cont.touched!.isBefore(ts))) {
            cont.touched = ts;
          }
          doUpdate = (oldVal != cont.seq);
          break;
      }

      if ((cont.recv ?? 0) < (cont.read ?? 0)) {
        cont.recv = cont.read;
        doUpdate = true;
      }

      if ((cont.seq ?? 0) < (cont.recv ?? 0)) {
        cont.seq = cont.recv;
        if (cont.touched == null ||
            (ts != null && cont.touched!.isBefore(ts))) {
          cont.touched = ts;
        }
        doUpdate = true;
      }

      cont.unread = (cont.seq ?? 0) - (cont.read ?? 0);

      if (doUpdate && (cont.acs == null || !cont.acs!.isMuted(null))) {
        onContactUpdate.add(ContactUpdateEvent(what, cont));
      }
    }
  }

  int getMsgReadRecv(String contactName, String what) {
    var cont = _contacts[contactName];
    if (cont != null) {
      switch (what) {
        case 'recv':
          return cont.recv ?? 0;
        case 'read':
          return cont.read ?? 0;
        case 'msg':
          return cont.seq ?? 0;
      }
    }
    return 0;
  }

  Dialog? getDialog(String topicName) {
    return _contacts[topicName];
  }

  AccessMode? getDialogAccessMode(String? topicName) {
    if (topicName != null && topicName.isNotEmpty) {
      var cont = _contacts[topicName];
      return cont?.acs;
    }

    return null;
  }

  bool? isDialogArchived(String topicName) {
    var cont = _contacts[topicName];
    return cont != null
        ? ((cont.private && cont.private.arch) ? true : false)
        : null;
  }
}
