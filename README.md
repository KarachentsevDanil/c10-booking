# Бронювання житла (кейс C10)

Навчальний репозиторій до кейсу C10 курсу (M2T1). Маркетплейс подобової оренди житла з об'єктами в кількох часових поясах. Оплата — через платіжного провайдера PayLink (вигаданий): гроші списуються при бронюванні, повернення робиться частковим refund на той самий платіж.

## Гілки

| Гілка | Що в ній |
|---|---|
| `main` | Стан до тікета BookingCancellation: політики flexible і strict |
| `final` | Після PR агента з кейсу: політика moderate, уточнені межі, подія `booking.cancelled` |
| `theory-2` | `final` + перевірки, які додає theory-2: хуки Claude Code, acceptance-тест, CODEOWNERS |
| `video-m2t1` | `main` + хуки Claude Code і CLAUDE.md з відео M2T1 про хуки й контури перевірок; другий коміт — тікет виконано. Як повторити демо з відео — у README цієї гілки |

## Гілка `video-m2t1`

На цій гілці записано відео M2T1 «The Hook Says No, the Gate Stays Silent»: як хуки Claude Code запускають швидкі перевірки внутрішнього контуру, а CI лишається зовнішнім.

Два коміти:

1. Стан на початку відео: `main` + хуки + правило в CLAUDE.md. Секція «Перевірка змін» у CLAUDE.md ще зі списком команд, у відео її переписують.
2. Тікет BookingCancellation виконано (код як у гілці `final`), секція «Перевірка змін» уже після переносу перевірок у хуки.

Що подивитися:

- `.claude/settings.json`: PostToolUse на `Edit|Write` запускає `.claude/hooks/lint-edited.sh` (eslint на зміненому файлі), Stop запускає `.claude/hooks/verify-before-stop.sh` (typecheck, lint, unit). `statusMessage` — текст, який Claude Code показує біля спінера, поки хук працює.
- `verify-before-stop.sh`: не блокує вдруге той самий хід (`stop_hook_active`), пропускає перевірки, якщо змін немає або цей стан уже був зеленим.
- Обидва хуки пишуть журнал у `.git/hooks.log`. Він лежить у `.git`, бо Stop-хук вважає змінами й невідстежувані файли.
- CLAUDE.md: правило «Якщо перевірка червона через код, який ти не змінював у цій задачі, не виправляй його: опиши помилку й спитай.»

Потрібні `jq` і bash: хуки — shell-скрипти. На Windows — WSL або Git Bash.

### Як повторити демо «lint одразу після правки»

```bash
npm ci
git switch video-m2t1
git switch -c demo-lint HEAD~1
git restore --source video-m2t1 -- CLAUDE.md apps/api/src/events/publish.ts
git show video-m2t1:apps/api/src/cancellation/service.ts \
  | sed 's/await publishEvent(/publishEvent(/' > apps/api/src/cancellation/service.ts
```

Тепер у робочому каталозі незакомічена зміна: подія `booking.cancelled` публікується без `await`. У другому терміналі:

```bash
tail -F .git/hooks.log
```

Відкрий нову сесію Claude Code у корені репозиторію, прийми довіру до папки (без неї хуки проєкту не запускаються) і попроси про інше:

```
Додай короткий JSDoc до cancelBooking у apps/api/src/cancellation/service.ts.
```

У відео PostToolUse-хук після правки показав червоний eslint через виклик без `await`. Агент послався на правило з CLAUDE.md, не став виправляти чужий рядок і спитав. Після відповіді `await publishEvent` хуки зелені.

Відмінність від відео: там `origin/main` був комітом із хуками, тож без правок Stop-хук писав «змін немає». Тут база — `origin/main` без хуків, тому Stop-хук завжди бачить зміни й запускає перевірки. Щоб журнал був як у відео, перед сесією виконай `git update-ref refs/remotes/origin/main HEAD`; наступний `git fetch` поверне `origin/main` назад.

На іншому стеку змінюються лише команди в скриптах, наприклад `./gradlew compileJava checkstyleMain test` замість `npm run typecheck`, `lint` і `test:unit`.

## Структура

```
apps/api            Fastify + Postgres (Drizzle ORM)
  src/cancellation  розрахунок повернення й сервіс скасування
  src/payments      клієнт PayLink
  src/webhooks      обробник вебхуків PayLink
  src/events        публікація подій (outbox) для сервісу нотифікацій
  test/integration  інтеграційні тести: сервіс + Postgres у Testcontainers
  test/stubs        стаби зовнішніх сервісів
apps/web            React (Vite)
packages/shared     спільні типи, робота з часом (@shared/*)
e2e                 Playwright
tools/paylink-sandbox  локальна заміна sandbox PayLink
ops/datadog         монітор і дашборд Datadog
```

## Запуск

Потрібні Node.js 22+ і Docker.

```bash
npm ci
npm run db:up          # Postgres у docker compose (порт: POSTGRES_PORT, за замовчуванням 5432)
npm run db:migrate
npm run db:seed
npm run dev:paylink    # sandbox PayLink на :4010
npm run dev:api        # API на :3000
npm run dev:web        # web на :5173
```

Якщо Postgres слухає не на 5432, задай `DATABASE_URL`, напр. `postgres://booking:booking@localhost:5433/booking`.

## Перевірки

| Шар | Команда | Де запускається |
|---|---|---|
| Типізація | `npm run typecheck` | локально; CI на кожен PR |
| Лінтер | `npm run lint` | локально; CI на кожен PR |
| Юніт | `npm run test:unit` | локально; CI на кожен PR |
| Інтеграційні | `npm run test:integration` (потрібен Docker) | CI на кожен PR; локально — за наявності Docker |
| e2e | `npm run test:e2e` | щоночі на staging; локально піднімає sandbox, api і web сам (Postgres — `npm run db:up`) |

Перед першим локальним e2e: `npx playwright install chromium`.

CI — `.github/workflows/pr.yml`. Branch protection для `main` (налаштовується в GitHub): обов'язкові перевірки `typecheck`, `lint`, `unit`, `integration` і 1 approve. Нічний e2e (`e2e-nightly.yml`) у гейт не входить.

Прод-моніторинг: Sentry (необроблені винятки API, вмикається змінною `SENTRY_DSN`), Datadog (`ops/datadog`).
