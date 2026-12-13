part of 'me.dart';

// Аватар текущего пользователя: {set} me desc.public.photo
mixin MePhotoMixin on MeBase {
  // Задать фото профиля по id загруженного файла ([fileId] == null - сбросить)
  @override
  Future<CtrlMessage> setPhoto(String? fileId) {
    final photo = (fileId == null || fileId.isEmpty) ? DEL_CHAR : fileId;
    return setMeta(SetParams(desc: ChatInfo(public: {'photo': photo})));
  }
}
