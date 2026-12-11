
# John Pork Звонит - Flutter

Пранк-приложение звонка от Джона Порка на Flutter с русским голосом.

## Фичи
- 📞 Аудио звонок + 📹 Видео FaceTime режим
- 🔊 Озвучка на русском (flutter_tts, ru-RU, pitch 0.7)
- 😱 Страшный режим с глитчами
- Пасхалка если 3 раза отклонить
- Вибрация, таймер, субтитры

## Запуск

```bash
flutter pub get
flutter run -d chrome  # для веба
flutter run            # для телефона
```

## Сборка APK
```bash
flutter build apk --release
```

## Где что менять
- Фразы: lib/main.dart -> phrasesAudio / phrasesVideo
- Голос: initTts() -> setPitch / setSpeechRate
- Картинки: assets/ - замени на свои

Для реальной камеры в PiP подключи пакет camera и замени заглушку в _buildActiveVideo()
