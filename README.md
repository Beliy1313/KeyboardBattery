# KeyboardBattery

![macOS](https://img.shields.io/badge/macOS-13%2B-000000?logo=apple)
![Swift](https://img.shields.io/badge/Swift-AppKit%20%2B%20IOKit-F05138?logo=swift&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-green)

Минималистичный индикатор заряда **Apple Magic Keyboard** и **Apple Magic Trackpad** в строке меню macOS.

<p align="center">
  <img src="assets/screenshot.png" alt="KeyboardBattery menu bar indicator" width="440">
</p>

## Возможности

- Показывает заряд клавиатуры и трекпада одновременно прямо в строке меню с иконками SF Symbols и моноширинными цифрами.
- Читает уровень заряда напрямую из `IOKit` (`AppleDeviceManagementHIDEventService` и `AppleBluetoothHIDKeyboard`) без запуска сторонних CLI-утилит.
- Цветовая индикация низкого заряда (`≤ 25%` — оранжевый, `≤ 15%` — красный).
- Автообновление раз в 60 секунд + мгновенное обновление после выхода Mac из сна (`didWakeNotification`).
- Встроенный переключатель автозапуска (`~/Library/LaunchAgents/local.keyboard-battery.plist`).

## Сборка и установка

Требуется Xcode Command Line Tools (`swiftc`) и macOS 13+.

```bash
git clone https://github.com/Beliy1313/KeyboardBattery.git
cd KeyboardBattery
./build.sh
cp -R "build/Keyboard Battery.app" "/Applications/Keyboard Battery.app"
open "/Applications/Keyboard Battery.app"
```

## Структура

- `Sources/main.swift` — чтение батареи через `IOKit`, иконка в `NSStatusBar` и управление автозапуском.
- `Info.plist` — конфигурация фонового агента (`LSUIElement = true`).
- `build.sh` — сборка и ad-hoc подпись `.app`-бандла.
