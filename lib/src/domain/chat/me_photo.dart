part of 'me.dart';

// Аватар текущего пользователя: {set} me desc.public.photo
mixin MePhotoMixin on MeBase {
  // Задать фото профиля по id загруженного файла ([fileId] == null - сбросить; сервер трактует null и '' как очистку)
  Future<CtrlMessage> setPhoto(String? fileId) {
    return setMeta(SetParams(desc: ChatInfo(public: {'photo': fileId})));
  }
}
