# John Pork Звонит

Пранк-приложение звонка от Джона Порка на Flutter.

## Возможности

- Аудио- и видеорежим звонка.
- Русская озвучка через `flutter_tts`.
- Страшный режим с визуальными эффектами и повторными вызовами.
- Таймер звонка, субтитры и вибрация на поддерживаемых устройствах.
- Запись микрофона и отправка готового файла через системное меню Share.

## Поддерживаемые целевые платформы

- Windows
- Web (браузер)

Камера, микрофон, синтез речи и экспорт зависят от браузера, ОС, разрешений и поддержки соответствующего Flutter-плагина. Сборка приложения сама по себе не гарантирует доступность каждого устройства.

### Windows camera

Для Windows используется отдельный пакет `camera_windows`. Его реализация находится в разработке. Предпросмотр камеры и выбор устройства доступны через API пакета, но управление ориентацией устройства, пауза/возобновление видеозаписи, настройки экспозиции/фокуса/вспышки и потоковая передача кадров пока ограничены или не реализованы.

## Требования

- Flutter stable 3.50.2 или совместимая версия.
- Для Windows-сборки: Visual Studio с workload **Desktop development with C++**.
- Для Web: актуальный Chrome или другой поддерживаемый браузер.

## Запуск

```bash
flutter pub get
flutter run -d chrome
```

Для Windows:

```bash
flutter run -d windows
```

## Проверка

```bash
flutter analyze
flutter test
```

## Сборка

Web:

```bash
flutter build web --release
```

Windows:

```bash
flutter build windows --release
```

## Структура логики

- `lib/main.dart` — экран и текущая оркестрация звонка.
- `lib/features/calls/domain/call_models.dart` — состояния и типы звонка.
- `lib/features/calls/data/call_phrases.dart` — фразы персонажа.
- `assets/` — изображения аудио- и видеорежима.

### Web recording

В браузере запись выполняется в WAV через Web Audio API. Готовая запись возвращается как Blob URL, а не как путь к локальному файлу; при отправке `share_plus` использует Web Share API или предлагает скачивание.

## Примечание о разрешениях

При записи требуется разрешение на микрофон. В браузере Web API записи и камеры доступны только в защищённом контексте (обычно HTTPS или localhost) и при разрешении пользователя.


### Web recording storage

Web recordings are browser-managed WAV Blob URLs, not filesystem paths. The
application validates the Blob contents before making a recording available.
A previous Blob URL is revoked when it is replaced or the screen is disposed.
An in-progress share keeps its URL alive until the share/download operation
finishes. Native recordings remain ordinary temporary files.
