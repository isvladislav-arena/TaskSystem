# Патч FMX.Platform.Screen.Win (обход RSS-4146 / «мёртвая» форма в Delphi 13)

## Симптом

В приложении FireMonkey под Delphi 13 (проверено на 13.2) мышь в клиентской области окна
работает **только на мониторе №1** и **только когда окно стоит в левой нижней позиции**.
Не нажимаются кнопки, не вводится текст, курсор — стрелка; при этом рамка окна
(ресайз, сворачивание) работает, окно «живое», Tab не даёт фокуса.

## Причина

Баг компилятора/RTL Delphi 13 — `FMX.Platform.Screen.Win`, класс `TDpPxConverter`
(координатный конвертер PX↔DP для мультимониторности).

`RebuildTable` заполняет таблицу ячеек (`FTable`), а `DefineCellByDP` ищет ячейку,
содержащую точку. Проблема: `SetLength` для динамических массивов **не обнуляет** память,
если тип элемента — запись с конструктором (`TCell` содержит `TPointF`). В результате у
части ячеек `LocationDP`/`SizeDP` — мусор из кучи. Хит-тест клиентской области FMX-окна
использует именно это преобразование, поэтому координаты ломаются.

Дополнительно тем же способом не обнуляется локальный массив `CalculatedCells`
(флаги «ячейка посчитана»), из-за чего обхода ячеек пропускает часть мониторов.

Embarcadero: RSS-4146; в 13.2 закрыт RSS-4881, но у конфигурации с 3 мониторами баг
сохраняется.

## Что сделано

В проект добавлен файл `src/FMX.Platform.Screen.Win.pas` — копия юнита из вашей
установки 13.2 с исправлениями:

| # | Место | Исправление |
|---|-------|-------------|
| 1 | `SetTableSize` | явное обнуление всех ячеек (`Default(TCell)`) после `SetLength` |
| 2 | `RebuildTable` (лок. `SetSize`) | явное обнуление флагов `CalculatedCells` |
| 3 | `DefineCellByDP` | пропуск ячеек с `SizeDP <= 0`; если `LocationDP` не посчитан — досчитать от соседней ячейки (страховка) |
| 4 | `PXToDP` | тоже читает `LocationDP` и тоже был битым — теперь не берёт неинициализированную ячейку |
| 5 | `RebuildTable` | финальный проход `FillFromNeighbors`: досчитывает `LocationDP` для **всех** оставшихся ячеек |
| 6 | `RebuildTable` | защита от деления на нулевой масштаб |
| 7 | `TOrderedDictionary.SetValues`, `TWinMultiDisplay.GetDisplay`, `GetDesktopCenterRect` | защита от выхода за границы списка |

Важно: хит-тест клиентской области идёт по цепочке
`TCommonCustomForm.MouseDown` → `ClientToScreen` → `TPlatformWin.ClientToScreen` →
`MultiDisplayWin.PxToDp` → `TDpPxConverter.PXToDP`, поэтому чинить нужно было и `PXToDP`,
и `DPToPX` (через `DefineCellByDP`). Ограничиться одним `DefineCellByDP` недостаточно —
симптом «мышь работает только на мониторе №1» сохраняется.

Файл добавлен в `TaskMobile.dproj` (`<DCCReference Include="src\FMX.Platform.Screen.Win.pas"/>`).

## Обязательное условие: сборка без runtime packages

Подмена юнита работает, только если `FMX.Platform.Screen.Win` **компилируется в ваш exe**,
а не берётся из `fmx.bpl`. Поэтому в `TaskMobile.dproj` в группе `Base` добавлено:

```xml
<DCC_RuntimePackages>false</DCC_RuntimePackages>
```

Проверьте в IDE: **Project → Options → Building → Delphi Compiler → Linking →
Build with runtime packages** — флажок должен быть **снят**. Иначе правило не сработает.

## Как проверить, что подмена сработала

1. Соберите проект (Win32 или Win64). В логе сборки должен компилироваться
   `src\FMX.Platform.Screen.Win.pas` (а не браться .dcu из RTL).
2. Размер `TaskMobile.exe` заметно вырастет (FMX теперь линкуется статически) — это нормально.
3. Запустите приложение. Через ~1,5 с появится окно с диагностикой, а в
   `Документы\taskmobile_diag.txt` запишется тот же текст. Строки
   `multidisp ...` и `disp[N] ... bounds=...` показывают, считается ли конвертер.
   Если `bounds` и `desktop` — осмысленные числа (примерно в пределах
   1920×1080 на монитор), подмена сработала. Если там мусор вроде `-1.2e+09` —
   значит в exe попала все еще RTL-версия юнита (проверьте лог сборки и
   `DCC_RuntimePackages`).
4. Перетащите окно на любой монитор: кнопки и ввод должны работать.
5. Пришлите `taskmobile_diag.txt` — по строкам `hit ...` видно, какой контрол
   находится под курсором и доходит ли до формы `MouseDown`.

## Откат

Удалить `src/FMX.Platform.Screen.Win.pas`, убрать строку
`<DCCReference Include="src\FMX.Platform.Screen.Win.pas"/>` из `TaskMobile.dproj`
(и при желании вернуть `<DCC_RuntimePackages>` в исходное состояние).
