part of 'me.dart';

mixin MeCredentialsMixin on MeBase {
  @override
  void dropLocalState() {
    _credentials = [];
    super.dropLocalState();
  }

  Future<CtrlMessage> deleteCredential(String method, String value) async {
    if (!isOpen) {
      return Future.error(
        Exception("Нельзя удалить credential в неактивном чате 'me'"),
      );
    }

    var response = await voosuService.deleteCredential(method, value);
    var ctrl = ProtocolResponse.asCtrl(response);

    var index = _credentials.indexWhere((el) {
      return el.meth == method && el.val == value;
    });

    if (index > -1) {
      _credentials.removeAt(index);
    }

    onCredsUpdated.add(_credentials);
    return ctrl;
  }

  List<Credential> getCredentials() {
    return _credentials;
  }
}
