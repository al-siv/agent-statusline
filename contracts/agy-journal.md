---
id: agy-journal
title: agy — Contract Journal
kind: journal
contract: agy.md
created: 2026-11-15
updated: 2026-12-02
---

# agy — Journal

## Episodes {#episodes}

### EP-1 (status: implemented) — постановка статус-лайна Antigravity CLI под управление контракта и доработка сегментов
touched: INV-1..INV-7, Specification, GATE-1..GATE-3, RISK-1..RISK-4, QA-1..QA-3

Принятие существующего рантайм-скрипта `~/.gemini/antigravity-cli/statusline.sh` в репозиторий `~/dev/agent-statusline` как компонента `agy` (`agy/statusline.sh`) с интеграцией в `sync.sh` (скрипт-онли, без доступа к `~/.gemini/antigravity-cli/settings.json`), `.hooks/pre-push` (`OBJECTS`) и `contracts/AGENTS.md` (`IDX-4`). Состав доработок по сравнению с исходным рантайм-вариантом: добавление остатка недельной квоты `7d:XX%` (бакеты `gemini-weekly` / `3p-weekly` из `StatusLineData.quota`) правее `5h:XX%`; удаление слова `Gemini` и `Pro` перед `Orchestrator`/`Orchistrator` с сокращением до `Orch. X`; цветовая градация левого сегмента `agent_state` (`idle` — серый, активные состояния — цветные); добавление правого сегмента режима доступа `<mode>` (`cycle_mode`, дефолт `ask` для Antigravity) с цветовой градацией; серый цвет ветки `main` и выделенный жирный ярко-голубой для не-`main` веток; удаление вывода использованного контекста (`NNNk` и `.context_window`); fallback `cwd="."` на полностью пустом stdin (`""`) для соблюдения `INV-4`.

- **Audit (RULE-audit-pass):** независимый аудит (`fcdfc41a-7a58-4d84-a7d7-58be010fe946`) на первичном проходе выявил 6 объективных находок (3 Medium, 3 Low). Все 6 находок устранены правками контракта `agy.md`, скрипта `agy/statusline.sh` (добавлен fallback `cwd="."`, поузловые `?` в путях `jq` с `2>/dev/null` и проверкой числового типа `.used_percentage`, переписан `rl_seg` на `LC_ALL=C awk` с валидацией чисел и защитой от `-0`, уточнены комментарии про `ask`/`strict` и `yolo`) и формулировок `README.md`; повторная точечная верификация подтвердила закрытие всех 6 находок (0 остаточных дефектов в контракте, `agy/statusline.sh`, `sync.sh`, `.hooks/pre-push` и Markdown-ссылках/якорях).
- **GATE-1:** pass (`bash -n` и `shellcheck -s bash` на `agy/statusline.sh`, `sync.sh`, `.hooks/pre-push` — exit 0; прогон payload-тестов: `Gemini 4 Argon`, `Orchestrator (Carbon)`, `Orchestrator (Argon)`, `NO_COLOR=1`, `LC_ALL=fr_FR.UTF-8`, скалярные родительские узлы, нечисловые `.rate_limits`, `"not json"`, скалярный корень `123`, вне-репо `""` и `"{}"` — все exit 0, пустой stderr).
- **GATE-2:** pass (`./sync.sh push` и `./sync.sh status` -> `in sync: qoder claude codex agy`, exit 0; изолированный синтетический тест подтвердил отказ `sync.sh pull` (exit 1) и успешный `sync.sh pull --confirmed agy` (exit 0)).
- **GATE-3:** pass (`./harness-check.sh check` — exit 0 после обновления `.harness-pin` на `cd9a0f8`; `.hooks/pre-push </dev/null` — exit 0; изолированный прогон 13 синтетических нарушений по гейтам 1, 2, 2b, 2c, 3, 4, 5 — 13/13 pass).

### EP-2 (status: implemented) — объединение git-счётчиков в ∆:C+N/<bal> и добавление времени до сброса 7d в 7d:Y%/X.X{d|h|m}
touched: Map, Purpose, Invariants (INV-3, INV-4, INV-7), Specification, Acceptance gates (GATE-1), Risks (RISK-2), Q&A (QA-4)

Уплотнить правую и git-части статус-лайна Antigravity CLI, объединив связанные счётчики через единый разделитель `/`:

1. **Единый git-сегмент `∆:C+N/<bal>` (вместо раздельных `∆:C+N  δ:+A/-D`):**
   - Сохранить цветные счётчики файлов (`C` изменённых отслеживаемых жёлтым при `> 0`, `N` новых неотслеживаемых зелёным при `> 0`).
   - Вместо отдельных `+A/-D` рассчитывать чистый баланс изменённых строк по `diffstat` (`la` добавлено, `lr` удалено, суммирование через `LC_ALL=C awk ... END{printf "%.0f", ...}` с фильтрацией бинарных строк `^[0-9]+$`):
     - если `la == 0 && lr == 0` (нет изменённых текстовых строк — чистое дерево, только untracked или только бинарные правки) → нейтральный `-`;
     - если есть правки, но `la == lr` (`bal == 0`) → нейтральный `0`;
     - если `bal > 0` → `+B` зелёным (`GREEN`);
     - если `bal < 0` → `-B` красным (`RED`, сохраняя семантику `INV-3` для потерь строк в `agy`).
   - Объединённый формат: `∆:C+N/<bal>` (разделитель `/`).

2. **Объединённый сегмент 7-дневной квоты `7d:Y%/X.X{d|h|m}`:**
   - В едином `jq`-парсере квот (`quota_parsed`) дополнительно извлекать третью строку `week_reset` — остаток секунд до сброса 7-дневного окна:
     - при наличии числового конечного положительного `.rate_limits?.seven_day?.resets_at?` (`type == "number" and isfinite and (isnan | not) and . > 0`) вычислять `max(resets_at - now, 0)`;
     - иначе по отобранному массиву бакетов активного семейства (`$picked`, где `bucket_win(.key; .value) == "7d"`) брать первый непустой результат `reset_sec($b)`: `reset_in_seconds?` (`type == "number" and isfinite and (isnan | not)`, зажато в `>= 0`), иначе `reset_time?` (удаление дробных секунд `sub("\\.[0-9]+"; "")`, нормализация `+00:00` → `Z`, разбор `try fromdateiso8601 catch null` → `max(ts - now, 0)`);
     - дополнительно защитить `bucket_win($k; $b)`, `$all`, `$five`, `$week` и `rl_seg` от нечисловых/неконечных (`NaN`/`Infinity`) и чрезмерных значений для строгого соблюдения `INV-4`;
     - считывать три строки (`five`, `week`, `week_reset`) через `IFS= read -r` (все обнулены в `""`).
   - Вспомогательная функция `fmt_reset` (`local val; val=$(LC_ALL=C awk ...) || return 0` с разделением объявления и присваивания для Bash 3.2):
     - при пустом или нечисловом входе завершается без вывода;
     - отрицательные значения зажимает в `0` (`0.0m`, без `-0.0m`), десятичная точка фиксирована через `LC_ALL=C`;
     - выбирает единицу с повышением разряда при граничном округлении: `>= 86400` → `%.1fd`; `3600 .. < 86400` → при `sprintf("%.1f", r/3600)+0 >= 24` повышается до `%.1fd`, иначе `%.1fh`; `< 3600` → при `sprintf("%.1f", r/60)+0 >= 60` повышается до `%.1fh`, иначе `%.1fm`.
   - Объединение с `7d`:
     - если есть и процент `7d:Y%`, и время сброса `rt` → `${seg}/${rt}` (цвет светофора закрывается до `/`, чтобы `/${rt}` оставался нейтральным по `INV-3`);
     - если процента `7d` нет, а время сброса `rt` есть → `7d:-/${rt}` (нейтральный);
     - если времени сброса нет/некорректно → обычный `7d:Y%` (или пропуск при отсутствии обоих).
   - Правым крайним сегментом строки остаётся режим доступа `<mode>`.

3. **Документация и индекс:** обновить секцию 4 `README.md` (`Antigravity CLI (agy)`) и строку `IDX-4` в `contracts/AGENTS.md`.
- **Audit Stage A (`RULE-homogenization` + `RULE-audit-pass`, `3f1a408f-f6d1-41d9-bc28-8fc353880b1e`):** независимый аудит черновика `contracts/agy.md` выявил 5 объективных находок `(c)` (2 Medium, 3 Low): (1, Medium) отбор `$all` отбрасывал бакеты без валидного `remaining_fraction`, из-за чего терялся `7d:-/X.X{d|h|m}` для `.quota` и протекало чужое семейство, а `used_pct($b)` не проверял `isfinite` после `100 - (. * 100)`; (2, Medium) `fmt_reset` не ограничивал переполнение (`1e308` / `1e999` → 306 символов / `infd`); (3, Low) скалярные поля JSON не фильтровались через `| strings` и `basename` вызывался без `--` и fallback `dir="."`; (4, Low) в `Purpose` ветка `MAIN_BRANCH` была названа «нейтральная» вместо «серая» (`GRAY` по `INV-3`); (5, Low) в `RISK-2` был перевёрнут приоритет `.rate_limits` и `.quota`. Все 5 находок устранены в `contracts/agy.md` (дополнение к исходному замыслу `EP-2` по `INV-4`: включение в `$all` бакетов с непустым `reset_sec`, защита `used_pct` и `fmt_reset`, фильтры `| strings` и `basename --`); повторная точечная верификация тем же аудитором подтвердила закрытие всех 5 находок (`0` остаточных дефектов).
- **Audit Stage B (`RULE-audit-pass`, `3cb0ce29-7a34-45d1-a08c-ccc0f9dd82e4`):** независимый аудит кода и документации подтвердил 100% соответствие `agy/statusline.sh` контракту `contracts/agy.md` (`0` дефектов кода, `bash -n` и `shellcheck -s bash` чисты, `./harness-check.sh check` — exit 0) и выявил 1 находку `Low` в `README.md` (инвертированное описание приоритета `.rate_limits` / `.quota`); формулировка в `README.md` исправлена и подтверждена повторной верификацией (`0` остаточных дефектов).
- **GATE-1:** pass (`bash -n agy/statusline.sh` и `shellcheck -s bash agy/statusline.sh` — exit 0; прогон 48 тестовых сценариев во временных git-репозиториях и в `/tmp`: все 4 ветки `∆:C+N/<bal>` (`-` на чистом/untracked-only/binary-only дереве, `0` на равном балансе, `+B` зелёным, `-B` красным), не-`main` ветка, `reset_in_seconds` / `reset_time` (`Z`, дробные секунды, `+00:00`, прошлое/битое) / `.rate_limits.seven_day.resets_at`, `7d:-/X.X{d|h|m}` для `.quota` и `.rate_limits`, `7d:Y%` без сброса, пороги и промоушен `m`/`h`/`d`, точная ANSI-нейтральность `/X.X{d|h|m}` при красном `7d:3%`, отрицательный зажим, `NaN`/`"NaN"`/`1e999`/`1e308`/`-1e308`/`-1e25`, не-строковые поля и `cwd="-v"`, изоляция семейств `gemini`/`3p`, `Orchestrator`, `LC_ALL=fr_FR.UTF-8`, `NO_COLOR=1`, не-git `""` и `"{}"` — все 48 pass, exit 0, пустой stderr).
- **GATE-2:** pass (`./sync.sh push agy` → `pushed: agy -> /Users/alsiv/.gemini/antigravity-cli/statusline.sh`, `./sync.sh status` → `in sync: qoder claude codex agy`, `.hooks/pre-push </dev/null` — exit 0).
- **GATE-3:** pass (Stage A `3f1a408f-f6d1-41d9-bc28-8fc353880b1e` и Stage B `3cb0ce29-7a34-45d1-a08c-ccc0f9dd82e4` закрыты с нулём остаточных объективных дефектов).

### EP-3 (status: implemented) — замена слов agent_state слева на 3-символьные ASCII-знаки
touched: Map, Purpose, Invariants (INV-3, INV-7), Specification, Acceptance gates (GATE-1), Q&A (QA-5)

Заменить словесные метки известных состояний `agent_state` слева в статус-лайне Antigravity CLI на фиксированные 3-символьные ASCII-знаки в привязке 1:1 к шести цветовым группам, чтобы убрать горизонтальный сдвиг колонок и усилить периферийное считывание («форма + цвет»):

1. **Маппинг знаков и цветов (регистронезависимо по нижнему регистру `$state`):**
   - `idle` → `===` (`GRAY`, `38;5;245`);
   - `initializing` | `authenticating` → `...` (`STATE_INIT`, `38;5;75`);
   - `thinking` | `working` → `>>>` (`STATE_WORK`, `1;38;5;81`);
   - `tool_use` | `merging` → `***` (`STATE_TOOL`, `1;38;5;214`);
   - `reviewing` → `???` (`STATE_REV`, `1;38;5;201`);
   - `error` → `!!!` (`STATE_ERR`, `1;38;5;196`).
2. **Неизвестные, пустые и бесцветные состояния:**
   - на ветке `*` (любое прочее непустое состояние) сохранять исходное значение `$state` (оригинальный регистр) в цвете `STATE_WORK`, чтобы новые состояния будущих релизов `agy` оставались сразу видны;
   - исходную переменную `state` не перезаписывать (использовать отдельную переменную `s_label`), чтобы последующая проверка `[ -n "$state" ]` для дефолта `mode="ask"` сохраняла работу;
   - при пустом или отсутствующем `state` левый сегмент опускается (`out="$dir"`, `INV-4`);
   - при `NO_COLOR=1` выводится знак `s_label` (или исходный `$state` для `*`) без ANSI-кодов;
   - все подстановки `s_label` и `out` строго в двойных кавычках, чтобы символы `*` и `?` в `***`, `???` и неизвестных состояниях не вызывали glob-раскрытия имён файлов.
3. **Документация и индекс:** обновить секцию 4 `README.md` (`Antigravity CLI (agy)`) и строку `IDX-4` в `contracts/AGENTS.md`.
- **Audit Stage A (`RULE-homogenization` + `RULE-audit-pass`, `dde307da-19b4-4838-9918-992a637222e7`):** независимый аудит черновика `contracts/agy.md` (двунаправленная сверка + `audit-prompts` + `audit-causal-structure`) подтвердил корректное перенесение логики знаков в `Map`, `Purpose`, `Invariants`, `Specification` и `QA-5` и выявил 3 объективные находки `Low` в `GATE-1`: (1) потеря слова `градация` перед `<mode>` с ошибочной привязкой `<mode>` к `отсутствие glob-раскрытия`; (2) сужение проверки `NO_COLOR=1` в `Verify:` до минимальных `agent_state`-пейлоадов без полного пейлоада; (3) неспособность `Verify:` фальсифицировать glob-раскрытие для `a*b` и `???x` (цветные обёртки ANSI и 3-символьные файлы). Все 3 находки исправлены в `contracts/agy.md` (`GATE-1`); повторная точечная верификация тем же аудитором подтвердила закрытие всех 3 находок (`0` остаточных объективных дефектов Low+).
- **Audit Stage B (`RULE-audit-pass`, `31018124-a00b-4db9-adc3-bc873f7fe62d`):** независимый аудит кода и документации подтвердил 100% соответствие новой логики `agent_state` в `agy/statusline.sh`, `README.md` (§4) и `contracts/AGENTS.md` (`IDX-4`) контракту `contracts/agy.md` (проверены `bash -n`, `shellcheck -s bash`, `harness-check.sh check`, изолированные парсеры `jq`/квот/`rl_seg`/`fmt_reset`/`sed`, кейсы `agent_state`, относительные ссылки) и выявил 1 объективную находку `Low` в существующем заголовке `agy/statusline.sh:27` (`XH (xhigh/max)` вместо `XH / X (xhigh/max)` при фактическом рендере `max` → `X`). Находка исправлена в `agy/statusline.sh:27`; повторная точечная верификация тем же аудитором (`bash -n`, `shellcheck -s bash`, проверка диффа) подтвердила закрытие дефекта (`0` остаточных объективных дефектов Low+; полнострочные запуски вне RO-песочницы подтверждены отдельно).
- **GATE-1:** pass (построчная сверка `agy/statusline.sh` против `contracts/agy.md`; `bash -n agy/statusline.sh` и `shellcheck -s bash agy/statusline.sh` — exit 0; прогон 41 end-to-end сценария во временных деревьях после финальной правки: все 9 известных состояний `agent_state` + 9 вариантов смешанного регистра → 6 знаков и ANSI-кодов, 4 неизвестных состояния включая glob-маски `a*b` и `???x` → исходный регистр в `1;38;5;81m`, `NO_COLOR=1` в каталоге с файлами `foo`/`bar`/`axb`/`foox` по всем 6 знакам и `a*b`/`???x` без ANSI и без glob-раскрытия, пустые/отсутствующие/не-строковые `.agent_state` + сохранение дефолта `ask`, не-git `""` / `"{}"` в `/tmp`, полный пейлоад в локали `LC_ALL=fr_FR.UTF-8` и с `NO_COLOR=1`, 4 состояния `∆:C+N/<bal>` `-`/`0`/`+B`/`-B`, `Orchestrator (Carbon)`/`Gemini 4 Argon`, `5h`/`7d/X.X{d|h|m}` — 41/41 pass, exit 0, пустой stderr; плюс независимые проверки изолированных `jq`-парсера квот, `rl_seg` и `fmt_reset` в Stage B).
- **GATE-2:** pass (`./sync.sh push agy` → `pushed: agy -> /Users/alsiv/.gemini/antigravity-cli/statusline.sh`, `./sync.sh status` → `in sync: qoder claude codex agy`, `.hooks/pre-push </dev/null` — exit 0, пустой stderr; не-git `""` / `"{}"` в `/tmp` — код 0, вывод `"."`, пустой stderr).
- **GATE-3:** pass (Stage A `dde307da-19b4-4838-9918-992a637222e7` и Stage B `31018124-a00b-4db9-adc3-bc873f7fe62d` закрыты с нулём остаточных объективных дефектов).

### EP-4 (status: implemented) — отображение недельной квоты 3p (Anthropic) в сегменте 7d как 7d:G+3p%/X.X{d|h|m}
touched: Map, Purpose, Invariants (INV-3, INV-4, INV-7), Specification, Acceptance gates (GATE-1), Risks (RISK-2), Q&A (QA-6)

Добавить в недельный сегмент квот статус-лайна Antigravity CLI отображение остатка недельной квоты семейства `3p` (модели Anthropic / Claude / сторонние) в паре с недельной квотой `gemini` как `7d:<p_gem>+<p_3p>%/X.X{d|h|m}` (например, `7d:97+87%/6.9d`), когда квота `3p` начала расходоваться (округлённый остаток `< 100%`):

1. **Палитра и `NO_COLOR`:**
   - Добавить спокойный приглушённый серо-голубой цвет `RL_3P=$'\033[38;5;110m'` (обычное начертание, без жирности и яркого жёлтого/оранжевого сближения с `ORANGE` `38;5;208` по `INV-3`) и обнулять `RL_3P=""` при непустом `NO_COLOR` (итого 25 цветовых переменных + `RESET` = 26 переменных).
2. **Извлечение квот (`quota_parsed` → 5 строк: `five`, `week`, `week_reset`, `gem_week`, `tp_week`):**
   - Расширить `model_family` и `bucket_family` в `jq`: добавить `neon` в ветку `"gemini"` и `anthropic` в ветку `"3p"`.
   - Вычислить флаг `((.rate_limits?.seven_day?.used_percentage? // null) | type == "number" and isfinite and (isnan | not)) as $has_rl_week` для исключения смешивания схем `.rate_limits` и `.quota`.
   - Если `$has_rl_week` истинен, `$week` берётся из `.rate_limits.seven_day.used_percentage`, а `$gem_week` и `$tp_week` остаются пустыми `""`.
   - Если `$has_rl_week` ложен, дополнительно из `$all` извлекаются:
     - `$gem_week`: первый бакет с `(.key | bucket_family) == "gemini" and bucket_win(.key; .value) == "7d"`, преобразованный через `used_pct(.value)` (или `""`);
     - `$tp_week`: первый бакет с `(.key | bucket_family) == "3p" and bucket_win(.key; .value) == "7d"`, преобразованный через `used_pct(.value)` (или `""`).
   - Вывод `jq`: `"\($five)\n\($week)\n\($week_reset)\n\($gem_week)\n\($tp_week)"`; чтение в `bash` через 5-строчный `IFS= read -r` heredoc (все 5 переменных предварительно инициализированы в `""`).
3. **Расчёт и рендер парного `7d`:**
   - Выделить helper `rl_left_pct(used_pct)`, который возвращает `1` при пустом аргументе, валидирует число через `LC_ALL=C awk`, вычисляет округлённый остаток `p = 100 - sprintf("%.0f", u)` (зажим `<= 0` → `0`, защита от переполнения) и печатает целое `0..100+` (или завершается ненулевым кодом на некорректном входе).
   - Перевести `rl_seg(label, used_pct)` на `local p col=""` (отдельное объявление для Bash 3.2) и `p=$(rl_left_pct "$2") || return 0`.
   - При сборке сегмента `7d`: вычислить `p_gem` из `gem_week` и `p_3p` из `tp_week` через `rl_left_pct` (при непустой строке и валидном расчёте). Если оба `p_gem` и `p_3p` непусты и `[ "$p_3p" -lt 100 ]`:
     - вывести фиксированный порядок `7d:<p_gem>+<p_3p>%` (независимо от активной модели, чтобы позиция не меняла смысл):
       - `g_part`: `7d:${p_gem}` в цвете светофора (`RED` при `< RL_CRIT_LEFT`, `ORANGE` при `< RL_WARN_LEFT`, иначе без цвета);
       - `t_part`: `${p_3p}` в цвете светофора (`RED` при `< RL_CRIT_LEFT`, `ORANGE` при `< RL_WARN_LEFT`, иначе `RL_3P`);
       - разделитель `+`, знак `%` и суффикс сброса `/${rt}` остаются нейтральными (`RESET` закрывается до `+` и до `%`).
   - Иначе (нет одного из бакетов, `p_3p >= 100`, невалидное значение или используется схема `.rate_limits`): падать обратно на одиночный `seg=$(rl_seg 7d "$week")` (с последующим `/${rt}` или `7d:-/${rt}`, как прежде). `5h:X%` остаётся одиночным для активного семейства.
4. **Документация и индекс:** обновить секцию 4 `README.md` (`Antigravity CLI (agy)`) и строку `IDX-4` в `contracts/AGENTS.md`.
- **Audit Stage A (`RULE-homogenization` + `RULE-audit-pass`, `a87bc70a-c250-4ec0-9437-2f5dd1417249`):** независимый аудит черновика `contracts/agy.md` (двунаправленная сверка + нормативный аудит + прогоны `jq-1.7.1-apple` / `awk` / `sed -E`) выявил 2 объективные находки (1 Medium, 1 Low) и 1 открытый вопрос: (1, Medium, `(a)`/`(c)`) формулировки `INV-3` и `GATE-1` ошибочно требовали нейтральности `+` и `%` и для одиночного режима `7d:Y%/X.X{d|h|m}`, противореча `Specification` (`rl_seg` оборачивает `${col}${label}:${p}%${RESET}`); (2, Low, `(c)`) `GATE-1` не указывал активное семейство `gemini` для проверки `7d:-/6.9d` при `gemini-weekly` без `remaining_fraction`; открытый вопрос: оставление `4 Neon` без цвета семейства в сегменте 3 (принято вне скоупа `EP-4`). Обе объективные находки устранены в `contracts/agy.md` (`INV-3`, `GATE-1`); повторная точечная верификация тем же аудитором подтвердила закрытие обеих находок (`0` остаточных объективных дефектов Low+).
- **Audit Stage B (`RULE-audit-pass`, `75036239-0ef7-4a86-8d07-09095d5af892`):** независимый аудит кода и документации подтвердил 100% соответствие `agy/statusline.sh`, `README.md` (§4) и `contracts/AGENTS.md` (`IDX-4`) контракту `contracts/agy.md` (`0` объективных дефектов, `bash -n agy/statusline.sh` и `/opt/homebrew/bin/shellcheck -s bash agy/statusline.sh` — exit 0, статические проверки гейтов 2/2b/2c/3 и изолированные покомпонентные прогоны `sed -E` 7/7, `rl_left_pct` 16/16, `fmt_reset` 16/16, `quota_parsed` 9/9, `jq`+`basename` 5/5, Bash 3.2 `eff` 4/4, палитра+парный `7d` в `LC_ALL=fr_FR.UTF-8` 10/10, `agent_state`+`mode` 17/17 — pass; полные end-to-end прогоны и хук оставлены на запись в основном контуре).
- **GATE-1:** pass (построчная сверка `agy/statusline.sh` против `contracts/agy.md`; `bash -n agy/statusline.sh` и `/opt/homebrew/bin/shellcheck -s bash agy/statusline.sh` — exit 0; прогон 36 end-to-end сценариев в записываемой песочнице: парный `7d:97+\033[38;5;110m87\033[0m%/6.9d`, `p_3p == 100` (`1.00` и `0.996` → `7d:97%/6.9d`), `p_3p == 99` (`0.994` → `7d:97+\033[38;5;110m99\033[0m%/6.9d`), warn/crit на `p_3p`/`p_gem`/обоих, `NO_COLOR=1` на парном `7d`, фиксированный порядок `G+3p` для `Gemini 4 Neon (High)` и `Claude Opus 4`, `anthropic-weekly`, отсутствие одного из бакетов `gemini`/`3p`, изоляция `.rate_limits` от `.quota`, `"NaN"` в `3p-weekly`, `gemini-weekly` без `remaining_fraction` при активной `gemini` (`7d:-/6.9d`), локаль `LC_ALL=fr_FR.UTF-8`, не-git `""`/`"{}"`/не-строковые поля и `cwd="-v"`, 8 масок `agent_state` включая `a*b`/`???x` с `NO_COLOR=1` в каталоге с `foo`/`bar`/`axb`/`foox`, 4 состояния `∆:C+N/<bal>` `-`/`+1`/`-1`/`0` — 36/36 pass, exit 0, пустой stderr).
- **GATE-2:** pass (`./sync.sh push agy` → `pushed: agy -> /Users/alsiv/.gemini/antigravity-cli/statusline.sh`, `./sync.sh status` → `in sync: qoder claude codex agy`, `bash -n agy/statusline.sh` — exit 0, `.hooks/pre-push </dev/null` — exit 0 с пустым stderr, не-git `""` и `"{}"` в `/tmp` — код 0, вывод `"."`, пустой stderr).
- **GATE-3:** pass (Stage A `a87bc70a-c250-4ec0-9437-2f5dd1417249` и Stage B `75036239-0ef7-4a86-8d07-09095d5af892` закрыты с нулём остаточных объективных дефектов; `./harness-check.sh check` — exit 0, `.hooks/pre-push </dev/null` — exit 0).

### EP-5 (status: implemented) — отдельный цвет семейства Neon (38;5;222) в палитре Identity
touched: Map, Invariants (INV-7), Specification, Acceptance gates (GATE-1), Q&A (QA-7)

Обеспечить различимые цвета названия моделей для всех четырёх линеек `Neon` / `Carbon` / `Argon` / `Hydrogen` (с сохранением отдельного цвета для `Haiku` / `Flash`), добавив 5-й цвет слоя Identity для `Neon`:

1. **Палитра и `NO_COLOR`:**
   - Добавить переменную обычного начертания `NEON=$'\033[38;5;222m'` (тёплый светло-золотой `#ffd787`), отличную от `OPUS` (`135`, фиолетовый — `Opus`/`Carbon`/`Orchestrator`), `SONNET` (`211`, розовый — `Sonnet`/`Hydrogen`), `FABLE` (`43`, бирюзовый — `Fable`/`Argon`), `HAIKU` (`75`, небесно-голубой — `Haiku`/`Flash`), а также от цветов светофора (`ORANGE` `208`, `RED` `196`) и соседних `•H` (`1;38;5;118`) / `•XH` (`1;38;5;201`).
   - Добавить `NEON=""` в блок обнуления `NO_COLOR` (итого 26 цветовых переменных + `RESET` = 27 переменных).
2. **Сопоставление модели (`case` по `"$raw_model"` и `"$model_id"`):**
   - Добавить ветку `*neon*) mcol="$NEON";;` строго перед веткой `*opus*|*carbon*|*orchestrator*|*orchistrator*) mcol="$OPUS";;`, чтобы модели вроде `Gemini 4 Neon (High)`, `Orchestrator (Neon)` и фолбэк по `model_id` (`gemini-4-neon-high`) получали цвет `NEON`, а `Carbon` / `Argon` / `Hydrogen` / `Flash` / `Orchestrator (Carbon)` / `Orchestrator (Argon)` / `Orchestrator (Hydrogen)` сохраняли свои существующие цвета.
3. **Документация:** обновить секцию 4 `README.md` (`Antigravity CLI (agy)` — таблица `Color Layers`, строка `Identity`).
- **Audit Stage A (`RULE-homogenization` + `RULE-audit-pass`, `a08d3dcd-2537-44c0-af4e-08ebaf497aa1`):** независимый аудит черновика `contracts/agy.md` (двунаправленная сверка, математика ANSI `38;5;222` == `#ffd787`, паритет 27 переменных в палитре и `NO_COLOR`, порядок веток `case`, ссылки/якоря) подтвердил отсутствие структурных и логических дефектов (`0` High/Medium) и выявил 1 остаток класса `(b)` уровня `Low`: упоминание в `QA-7` отклонённой альтернативы `38;5;156` (неоново-мятный) без источника в тексте замысла `EP-5`. Зафиксировано как заметка редакторской интеграции `(b)`: обе отклонённые альтернативы (`HAIKU` `38;5;75` и неоново-мятный `38;5;156`) были явно предложены пользователю при выборе цвета `Neon` в рамках согласования `EP-5` и отклонены в пользу `38;5;222`; правки `contracts/agy.md` не потребовались (`0` остаточных объективных дефектов Low+).
- **Audit Stage B (`RULE-audit-pass`, `94253132-fa4b-4e07-8571-0ade6a43202d`):** независимый аудит кода и документации подтвердил 100% соответствие `agy/statusline.sh`, `README.md` (§4) и `contracts/AGENTS.md` (`IDX-4`) контракту `contracts/agy.md` (`0` объективных дефектов; `bash -n agy/statusline.sh` и `shellcheck -s bash agy/statusline.sh` — exit 0; проверка точных байтов палитры `OPUS`/`SONNET`/`FABLE`/`HAIKU`/`NEON`/`RESET` и обнуления 27 переменных при `NO_COLOR=1` в `/bin/bash` 3.2.57 — pass; проверка ссылок/якорей через CommonMark AST — pass; полные end-to-end прогоны и pre-push хук оставлены на основной контур вне RO-песочницы).
- **GATE-1:** pass (построчная сверка `agy/statusline.sh` против `contracts/agy.md`; `bash -n agy/statusline.sh` и `shellcheck -s bash agy/statusline.sh` — exit 0; прогон 20 end-to-end сценариев: все 5 цветовых семейств `Gemini 4 Carbon (High)` → `38;5;135m`, `Gemini 4 Hydrogen (Low)` → `38;5;211m`, `Gemini 4 Argon (Medium)` → `38;5;43m`, `Gemini 2.5 Flash` → `38;5;75m`, `Gemini 4 Neon (High)` → `38;5;222m`, оркестраторы `Orchestrator (Carbon)`/`(Argon)`/`(Hydrogen)`/`(Neon)`/голый `Orchestrator`, Claude-модели, неизвестная модель без цвета, fallback по `model_id` `gemini-4-neon-high`, `NO_COLOR=1` на полном пейлоаде с `Neon`, `LC_ALL=fr_FR.UTF-8` на полном пейлоаде с `Neon` и парным `7d:97+87%/6.9d`, не-git `""` и `"{}"` — 20/20 pass, exit 0, пустой stderr).
- **GATE-2:** pass (`./sync.sh push agy` → `pushed: agy -> /Users/alsiv/.gemini/antigravity-cli/statusline.sh`, `./sync.sh status` → `in sync: qoder claude codex agy`, `bash -n agy/statusline.sh` — exit 0, `.hooks/pre-push </dev/null` — exit 0 с пустым stderr, не-git `""` и `"{}"` в `/tmp` — код 0, вывод `"."`, пустой stderr).
- **GATE-3:** pass (Stage A `a08d3dcd-2537-44c0-af4e-08ebaf497aa1` и Stage B `94253132-fa4b-4e07-8571-0ade6a43202d` закрыты с нулём остаточных объективных дефектов; `./harness-check.sh check` — exit 0).

## Chronicle {#chronicle}

- CHANGE-2026-11-15-a — EP-1 (implemented): компонент `agy` (`agy/statusline.sh`) взят под управление контракта `contracts/agy.md` и интегрирован в `sync.sh` (скрипт-онли, без доступа к `~/.gemini/antigravity-cli/settings.json`), `.hooks/pre-push` (`OBJECTS`) и `contracts/AGENTS.md` (`IDX-4`); доработаны сегменты статус-лайна, адаптирована дельта родительского харнесса `b6cc755..cd9a0f8` и обновлён `.harness-pin`.
- CHANGE-2026-11-22-a — EP-2 (implemented): в `agy/statusline.sh` и контракте `contracts/agy.md` git-счётчики объединены в `∆:C+N/<bal>` (`-`/`0`/`+B` зелёным/`-B` красным), добавлен суффикс обратного отсчёта 7-дневной квоты `7d:Y%/X.X{d|h|m}` (`7d:-/X.X{d|h|m}` при отсутствии `%`) из `.rate_limits`/`reset_in_seconds`/`reset_time` с усиленной защитой типов и конечности, обновлены `README.md` (§4) и `contracts/AGENTS.md` (`IDX-4`).
- CHANGE-2026-11-22-b — EP-3 (implemented): в `agy/statusline.sh` и контракте `contracts/agy.md` словесные метки известных состояний `agent_state` слева заменены на 6 фиксированных 3-символьных ASCII-знаков (`===`, `...`, `>>>`, `***`, `???`, `!!!`) 1:1 с цветовыми слоями при сохранении исходного `$state` в `STATE_WORK` для неизвестных состояний, уточнена строка комментария `XH / X` для `max`, обновлены `README.md` (§4) и `contracts/AGENTS.md` (`IDX-4`).
- CHANGE-2026-12-01-a — EP-4 (implemented): в `agy/statusline.sh` и контракте `contracts/agy.md` добавлен парный вывод недельной квоты `7d:G+3p%/X.X{d|h|m}` при округлённом остатке `3p`/Anthropic `< 100%` в цвете `RL_3P` (`38;5;110`, с перекрытием `ORANGE`/`RED` и нейтральными `+`/`%`/`/${rt}`), распознавание `neon`/`anthropic` в `jq`, защита от смешивания `.rate_limits` и `.quota`, помощник `rl_left_pct`, обновлены `README.md` (§4) и `contracts/AGENTS.md` (`IDX-4`).
- CHANGE-2026-12-02-a — EP-5 (implemented): в `agy/statusline.sh` и контракте `contracts/agy.md` добавлен 5-й цвет слоя Identity `NEON` (`38;5;222`, тёплый светло-золотой) для семейства `Neon` (с обнулением в `NO_COLOR` и веткой `*neon*` перед `*orchestrator*`, обеспечивая 5 попарно различимых цветов для `Carbon`, `Argon`, `Hydrogen`, `Flash`/`Haiku` и `Neon`), обновлена таблица `Color Layers` в `README.md` (§4).
