# Immich iOS 12

Нативный клиент Immich для iPhone 5s на iOS 12. Написан на Objective-C (UIKit),
оформлен в стиле iOS 12.

English: a native Immich client for iOS 12, built for the iPhone 5s
(Objective-C, UIKit, arm64).

## Возможности

- Вход по адресу сервера, e-mail и паролю (Bearer-токен, `POST /api/auth/login`).
- Лента по месяцам на новом API (`/api/timeline/buckets`, `/api/timeline/bucket`).
- Просмотр: листание свайпами, пинч-зум, двойной тап, видео через AVPlayer.
- Тёмная тема.
- Поиск: умный поиск, Люди (с переименованием), Места, Недавно добавленные.
- Библиотека: Избранное, Корзина, Архив, Личная папка (Locked, с PIN), Альбомы.
- Действия с фото: добавить в альбом, в личную папку, в архив, в избранное, удалить;
  для удалённых — восстановить и удалить навсегда.
- Загрузка и синхронизация: ручной выбор фото, автозагрузка, прогресс, категории
  «на устройстве / на устройстве и в облаке / только в облаке».

## Требования

- iPhone 5s (arm64) с iOS 12 и джейлбрейком; для установки неподписанных приложений
  нужен AppSync Unified.
- Сервер Immich (проверялось на версии 3.4.2).
- Для сборки: Linux или macOS с clang, ld64.lld, git, curl.

## Почему libwebp

Сервер отдаёт миниатюры (`size=thumbnail`) в формате WebP (контейнер VP8X).
ImageIO в iOS 12 не умеет WebP, поэтому в приложение встроен декодер libwebp.
Превью (`size=preview`) отдаётся в JPEG.

## Сборка

```
scripts/fetch_sdk.sh
scripts/build_libwebp.sh
./build.sh
```

`build.sh` использует переменные `IOS_SDK`, `LIBWEBP_DIR`, `LIBWEBP_SRC`
(по умолчанию — каталоги внутри `third_party/`). Результат — `Immich.ipa`
(без подписи, ad-hoc).

## Установка

- Распаковать `Immich.app` из IPA в `/Applications` на устройстве, выставить
  владельца `root:wheel`, затем `uicache`.
- Либо установить IPA через Filza или любой установщик с поддержкой AppSync.

## Структура

- `ImmichAPI.*` — сетевой слой (API Immich 3.x).
- `PhotosViewController` — лента.
- `PhotoViewerViewController` — просмотр.
- `PhotoInfoViewController` — информация и действия с фото.
- `ExploreViewController` — поиск (люди, места, недавно добавленные).
- `LibraryViewController` — избранное, корзина, архив, личная папка, альбомы.
- `SyncViewController`, `ImmichUploader` — загрузка и синхронизация.
- `Theme` — светлая и тёмная тема.
- `Icons` — иконки, нарисованные кодом.
- `ImageLoader` — загрузка и декодирование изображений (libwebp).
- `LockedHelper` — разблокировка личной папки по PIN.

## Ограничения

- Только iOS 12+ и arm64 (iPhone 5s).
- Проверялось с сервером Immich 3.4.2; на других версиях API может отличаться.
- Приложение не подписано, требуется джейлбрейк.

## Лицензия

MIT, см. `LICENSE`. libwebp распространяется под лицензией BSD-3-Clause.
