# StockControl — Умная система складского учёта

Универсальное приложение для магазинов, складов и небольших производств. Позволяет руководителю видеть остатки в реальном времени, а кладовщику — оформлять приход/расход.

## Технологии
- **Frontend**: Flutter (Android, Web, Windows).
- **Backend**: Supabase (PostgreSQL, Auth, RLS).
- **CI/CD**: GitHub Actions.

## Функционал
- Авторизация (Email/Password).
- Роли: Руководитель (дашборд, история), Кладовщик (товары, операции).
- Каталог товаров с остатками.
- Приход/расход товара.
- История операций.
- Дашборд с аналитикой.

## Тестовые аккаунты
- **Руководитель**: `manager@example.com` / `password123`
- **Кладовщик**: `storekeeper@example.com` / `password123`

## Запуск
1. Установите Flutter.
2. Клонируйте репозиторий.
3. Выполните `flutter pub get`.
4. Запустите `flutter run -d edge` (Web) или `flutter run` (Android).

## Схема БД
- `profiles` — пользователи и роли.
- `warehouses` — склады.
- `products` — товары.
- `stock_balances` — остатки.
- `stock_movements` — история операций.

## GitHub Actions
При каждом пуше запускаются: `flutter analyze`, `flutter test`, `flutter build web`.

## Ссылка на Web-версию
(будет добавлена после публикации)