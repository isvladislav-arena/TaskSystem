# Информационная система учёта и контроля задач сотрудников

Состоит из трёх частей:

| Часть | Технология | Назначение |
|---|---|---|
| `www/database/` | MySQL / MariaDB | Схема БД и демонстрационные данные |
| `www/` | PHP 8 (PDO) | Веб-интерфейс: вход, справочники, CRUD задач |
| `mobile/` | RAD Studio (Delphi, FireMonkey) | Кросс-платформенное приложение для просмотра задач сотрудника |

---

## 1. Структура базы данных

```
employees (id, full_name, position, phone, email, login, password_hash, photo, created_at)
projects  (id, name, description, created_at)
tasks     (id, project_id → projects, name, date_created, deadline_plan, deadline_fact,
           description, priority[low|medium|high|critical], progress[0..100], ...)
task_employees (task_id → tasks, employee_id → employees)   -- связь M:N «задача — ответственные»
api_tokens (token, employee_id → employees, created_at, expires_at)  -- токены мобильного приложения
v_tasks   -- представление: задача + проект + список ответственных
```

Карточка задания содержит все требуемые поля: **Проект, Наименование, Дата постановки,
Дата окончания (план), Дата окончания (факт), Описание, Приоритет, Процент выполнения,
Ответственные сотрудники** (связь через `task_employees`).

### Установка БД

Вариант А — через веб-установщик (рекомендуется):
1. Разверните `www/` на PHP-хостинге/сервере с MySQL.
2. Настройте подключение (см. ниже).
3. Откройте `http://<сервер>/install.php` и нажмите «Установить базу данных».

Вариант Б — вручную через `mysql`:
```bash
mysql -u root -p -e "CREATE DATABASE task_system CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
mysql -u root -p task_system < www/database/schema.sql
mysql -u root -p task_system < www/database/seed.sql
```

Вариант В — Docker: `docker compose up -d` — поднимутся MySQL и веб-интерфейс
(порты 3306 и 8080).

**Демо-доступ** (логины / пароли):
`admin/admin123`, `petrov/petrov123`, `sidorova/sidorova123`, `kozlov/kozlov123`, `smirnova/smirnova123`

---

## 2. Веб-интерфейс (PHP)

### Требования
- PHP 8.0+ с расширениями `pdo_mysql`, `session`, `fileinfo` (`mbstring` необязателен — есть запасной вариант)
- MySQL 5.7+ / MariaDB 10.3+
- Веб-сервер Apache/nginx ИЛИ встроенный сервер PHP для проверки
- Папка `www/photos/` с правом на запись (сюда загружаются фото сотрудников)

### Настройка подключения к БД
Параметры задаются в `www/config.php` или переменными окружения:

| Переменная | По умолчанию |
|---|---|
| `TASK_DB_HOST` | 127.0.0.1 |
| `TASK_DB_PORT` | 3306 |
| `TASK_DB_NAME` | task_system |
| `TASK_DB_USER` | root |
| `TASK_DB_PASS` | *(пусто)* |

### Запуск «как есть» для проверки
```bash
cd www
php -S 0.0.0.0:8080
# открыть http://localhost:8080
```

### Возможности
- Вход по логину/паролю сотрудника (сессии, хэширование `password_hash`),
  защита форм от CSRF.
- **Сводка**: статистика (всего / в работе / выполнено / просрочено / проекты /
  сотрудники), просроченные и ближайшие задачи.
- **Задачи**: список с фильтрами (проект, сотрудник, приоритет, статус, поиск),
  пагинация; просмотр карточки; добавление / изменение / удаление; назначение
  ответственных (несколько сотрудников). В поле «Ответственные» сотрудники
  показываются как **Фамилия И.О.**
- **Сотрудники**: Ф.И.О., должность, телефон, e-mail, логин, пароль, **фото**
  (загрузка из файла JPG/PNG/WEBP до 5 МБ; без фото показываются инициалы).
  Файлы хранятся в `www/photos/`, отдаются через `photo.php` (без прямого доступа).
- **Проекты**: название и описание.
- Статусы вычисляются: `progress = 100%` — выполнено; просрочено — плановая дата
  прошла, а выполнение < 100%.

### REST API для мобильного приложения

| Метод | URL | Описание |
|---|---|---|
| POST | `api/login.php` | `{"login","password"}` → `{token, employee}` (токен на 30 дней) |
| GET | `api/tasks.php?status=active\|done\|all` | Задачи текущего сотрудника |
| GET | `api/tasks.php?id=N` | Одна задача (только если сотрудник — ответственный) |
| GET | `api/employee.php` | Профиль и число задач сотрудника |
| POST | `api/logout.php` | Инвалидация токена |

Авторизация — заголовок `Authorization: Bearer <token>`.
Ответ всегда JSON: `{"ok":true,"data":...}` или `{"ok":false,"error":"..."}`.

Пример:
```bash
curl -X POST http://server/api/login.php -H 'Content-Type: application/json' \
     -d '{"login":"petrov","password":"petrov123"}'
curl http://server/api/tasks.php -H 'Authorization: Bearer <token>'
```

---

## 3. Мобильное приложение (RAD Studio 13.2, FireMonkey)

Проект `mobile/TaskMobile` — кросс-платформенное приложение (Windows, Android, iOS):
- экран входа по логину/паролю,
- список **своих** задач (вкладки «Активные / Выполненные / Все»),
- карточка задачи: проект, даты, приоритет, прогресс, ответственные, описание,
- сессия сохраняется между запусками, есть кнопки «Обновить» и «Выйти».

Интерфейс описан в файлах форм (дизайн-тайм, `.fmx`): серая шапка с логотипом и
надписью **«ЗАДАЧИ»**, разделённой вертикальной чертой, панель кнопок, фильтры
(«Активные / Выполненные / Все»), список задач и панель входа — всё это видно
в дизайнере RAD Studio. В коде (`uMainForm.pas`) остались только обработчики и
наполнение данными. Тот же стиль использует карточка задачи (`uTaskDetailForm.fmx`).

### Иконка приложения
За основу взят файл `ПромТех_Белый_в_круге.png` (белый круг, оранжево-зелёный
логотип «ПРОМТЕХ»). Готовые ресурсы лежат в проекте:
```
mobile/AppIcon.ico              -- иконка Windows (.exe), размеры 16/24/32/48/64
mobile/AppIcon.png
mobile/icons/android/
    mipmap-mdpi|hdpi|xhdpi|xxhdpi|xxxhdpi/
        ic_launcher.png         -- 48 / 72 / 96 / 144 / 192 px
        ic_launcher_round.png
    playstore/ic_launcher.png   -- 512 px (Google Play)
```
- **Windows:** иконка подключена в `TaskMobile.dproj` тегом
  `<Icon_MainIcon>AppIcon.ico</Icon_MainIcon>` для платформ Win32 и Win64 — она
  попадёт в `.exe` при сборке. Файл `mobile/AppIcon.ico` должен лежать рядом с
  проектом (путь именно `AppIcon.ico`, без подпапок). В `TaskMobile.dpr` для этого
  подключён ресурс `{$R *.res}` — IDE формирует `TaskMobile.res` из иконки и вшивает
  её в `.exe`.
- **Android:** иконки уже прописаны в `TaskMobile.dproj` тегами
  `<Android_LauncherIcon36|48|72|96|144|192>` (платформа Android64) — RAD Studio
  сам разложит их по `res\mipmap-*` при сборке. Там же можно заменить их через
  *Project → Options → Application → Launcher Icons* (кнопка **Load** для каждого
  размера). Иконка `playstore/ic_launcher.png` (512 px) используется при публикации
  в Google Play.

### Шрифт
В проекте лежат начертания `mobile/assets/Exo2-Regular.ttf` и `Exo2-Bold.ttf`
(кириллица включена). Обычный системный способ подключения шрифта на мобильных
платформах не работает, поэтому шрифт регистрируется в рантайме (см.
`RegisterAppFonts` в `uMainForm.pas`): через `IFMXFontManagerService`
(`FMX.FontManager`, сервис запрашивается через `TPlatformServices.Current`), то
есть `AddCustomFontFromFile`. Если в проекте используется Skia4Delphi, тот же
результат даёт `TSkDefaultProviders.RegisterTypeface`.

Файл `.ttf` должен существовать всё время работы приложения, поэтому его нужно
**развернуть рядом с исполняемым файлом**: *Project → Deployment* → добавить
`assets\Exo2-Regular.ttf` и `assets\Exo2-Bold.ttf` с путём назначения
`.\assets\` (для Win32/Win64 — рядом с `.exe`, для Android — в папку `assets`
пакета). Если файла нет, приложение просто возьмёт системный шрифт — на логику
это не влияет. В `.fmx` шрифт указан как `TextSettings.Font.Family = 'Exo 2'`.

### Сборка
1. Откройте `mobile/TaskMobile.dproj` в RAD Studio 13.2 (или создайте проект
   *File → New → Multi-Device Application*, добавьте файлы из `mobile/src/`).
2. Проверьте, что в `Project → Options → Building → Delphi Compiler → Unit scope names / Search path`
   есть папка `src` (в `.dproj` она уже прописана).
3. Выберите платформу (Win32/Win64 — отладка, Android/iOS — устройство) и соберите (F9).

> **Важно про `<ProjectVersion>`.** В `.dproj` стоит `<ProjectVersion>20.5</ProjectVersion>`
> (и `<Version Value="20.5"/>`) — это идентификатор версии RAD Studio: 19.x — RAD Studio 11,
> 20.1–20.3 — RAD Studio 12, 20.4–20.5 — RAD Studio 13. Если открыть проект в Studio другой
> версии, IDE может падать при сохранении проекта (`Access violation` в `xmlrtlNNN.bpl`,
> стек `Xml.XMLIniFile.FindXmlNodeOrAdd → NormalizeIdent → SaveFile`). В этом случае нужно
> привести значение к версии вашей Studio (12.3 → `20.3`, 13.2 → `20.5`) или пересоздать
> проект в вашей Studio через *File → New → Multi-Device Application*.

### Настройка адреса API
В `uDM.pas` (`TDM.Create`):
```pascal
FBaseURL := 'http://195.208.92.81/task/api';   // продакшн-сервер
```
Интерфейс развёрнут по адресу: **http://195.208.92.81/task/**
- **Android-эмулятор** (отладка на локальной машине): `http://10.0.2.2:<порт>/api`
- **iOS-симулятор / локальный сервер**: `http://localhost:<порт>/api`
- **Реальное устройство**: `http://<IP-сервера>:<порт>/api` (или https)

### Android-разрешения
В `Project → Options → Application → Uses Permissions` включите **Internet**.
Если API работает по обычному HTTP (без SSL), разрешите cleartext-трафик
(опция проекта / `usesCleartextTraffic="true"` в манифесте) — либо используйте HTTPS.

### Структура исходников
```
mobile/
├── TaskMobile.dpr          -- точка входа
├── TaskMobile.dproj        -- проект RAD Studio
└── src/
    ├── uModels.pas         -- типы TEmployeeInfo/TTaskItem, приоритеты, даты
    ├── uDM.pas             -- HTTP-клиент к API (THTTPClient + System.JSON)
    ├── uMainForm.pas       -- вход + список задач (обработчики, наполнение)
    ├── uTaskDetailForm.pas -- карточка задачи
    ├── uMainForm.fmx       -- форма списка задач (дизайн-тайм)
    ├── uTaskDetailForm.fmx -- карточка задачи (дизайн-тайм)
    ├── uDM.dfm             -- модуль данных
    ├── AppIcon.ico         -- иконка Windows
    ├── AppIcon.png
    ├── icons/android/      -- иконки Android (mipmap-*, playstore 512)
    └── assets/             -- Exo2-Regular.ttf, Exo2-Bold.ttf, logo.png, appicon.png
```

---

## 4. Быстрая проверка в этом окружении

В песочнице уже развёрнуты и запущены: MariaDB (порт 3307) и веб-интерфейс
(порт 8080). Можно открыть превью «Веб-интерфейс (PHP)» и войти, например,
`petrov / petrov123`.

## 5. Возможные доработки
- Роли (администратор / обычный сотрудник) — поле `role` в `employees`.
- Изменение пароля пользователем, восстановление по e-mail.
- Уведомления о приближении дедлайна, история изменений задачи.
- Загрузка файлов/комментарии к задачам, фильтры по датам в мобильном приложении.
