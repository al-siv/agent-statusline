---
id: agy
title: agy — контракт компонента: статус-лайн Antigravity CLI
kind: contract
status: active
created: 2026-11-15
updated: 2026-12-02
owners: [alsiv]
refs:
  - agy-journal.md
  - ../analysis/2026-11-15-multi-harness-statusline-research.md
---

# agy — контракт компонента

## Map {#map}

- [Purpose](#purpose) — роль контракта и специфика объекта
- [Invariants](#invariants) — INV-1..INV-7: постоянные свойства компонента
- [Specification](#specification) — гомогенизированная текущая спецификация компонента
- [Acceptance gates](#gates) — GATE-1..GATE-3: критерии приёмки
- [Risks](#risks) — RISK-1..RISK-4 с митигациями
- [Q&A](#qa) — QA-1..QA-8: архитектурные и визуальные решения
- Журнал (provenance, нормативной силы не имеет): [agy-journal.md](agy-journal.md)

## Purpose {#purpose}

`agy` — статус-лайн Antigravity CLI (`agy`): скрипт `agy/statusline.sh` (`#!/usr/bin/env bash`), который Antigravity CLI вызывает через хук `statusLine`, передавая JSON состояния сессии (`StatusLineData`) в stdin. Скрипт рендерит одну компактную строку с семантическим цветовым кодированием: фиксированные 3-символьные ASCII-знаки состояния агента `agent_state` в шести цветовых группах слева (с выводом исходного имени для неизвестных состояний), текущая директория, git-ветка вне `MAIN_BRANCH` (на `MAIN_BRANCH` сегмент ветки скрывается, а на прочих ветках выделяется), объединённый счётчик незакоммиченных файлов и чистого баланса строк `∆:C+N/<bal>` (`-` при отсутствии изменённых строк, `0` при нулевом балансе ненулевых правок, `+B` зелёным, `-B` красным), семейство и сокращённое имя модели с приклеенным цветным уровнем рассуждений `<model>•<eff>` (без дублирования слова `Gemini` и со сжатием `Orchestrator`/`Orchistrator` в `Orch.`), светофор остатка лимитов `5h:X% 7d:Y%/X.X{d|h|m}` с нейтральным суффиксом времени до сброса 7-дневного лимита для активного семейства моделей (`gemini` или `3p`) и автоматическим выводом второй недельной доли `3p`/Anthropic в приглушённом серо-голубом цвете как `7d:G+3p%/X.X{d|h|m}`, когда расход `3p` уже начат (округлённый остаток `< 100%`), и цветовая градация режима доступа `<mode>` справа (без сегмента объёма контекста).

**Решаемая проблема.** Встроенная палитра статус-лайна Antigravity CLI не отражает одним взглядом различие между активным и простаивающим агентом, домашней и рабочей веткой git, уровнем автономии режима доступа, недельным остатком квоты моделей `Gemini-x` / `Orchestrator` и оставшимся временем до сброса 7-дневного лимита; текстовые метки состояний разной длины смещают последующие сегменты по горизонтали при каждом переходе цикла, а префикс `Gemini`, полное слово `Orchestrator` и раздельные счётчики git-диффа перегружают строку по ширине. Компонент задаёт единую для харнесса компактную цветовую и текстовую раскладку в стиле `claude-code-status-line`, фиксируя ширину левого индикатора известного состояния в 3 ASCII-символа (форма + цвет без сдвига колонок), убирая лишний шум (префикс `Gemini`, длинный `Orchestrator`, счётчик использованного контекста, раздельный построчный сегмент `δ:+A/-D`) и выделяя операционные состояния.

**Стороны.**

- Пользователь/оператор: считывает состояние сессии в Antigravity CLI; изменяет компонент через контрактный цикл.
- Харнесс Antigravity CLI (`agy`): передаёт `StatusLineData` JSON в stdin настроенного `statusLine` скрипта и отображает первую строку stdout.
- Репозиторий `~/dev/agent-statusline`: источник правды; корневой `AGENTS.md` задаёт политику (`repo-first`, `contract-first`, запрет молчаливого `pull`, conventional commits).
- Рантайм `~/.gemini/antigravity-cli/statusline.sh`: разворачиваемая копия скрипта (привязка в `~/.gemini/antigravity-cli/settings.json` находится за жёсткой системной границей защиты Antigravity и скриптом синхронизации не затрагивается).
- Удалённый репозиторий (`origin`, github.com/al-siv/agent-statusline): точка публикации.

Контракт — единственный нормативный источник компонента: гомогенизированная текущая спецификация. **Принцип восстановимости:** секция Specification несёт полный нормативный состав скрипта, так что `agy/statusline.sh` восстановим из контракта практически как он есть; скрипт — рендер контракта для рантайма. Эпизоды изменений и их замыслы — в журнале [agy-journal.md](agy-journal.md).

## Invariants {#invariants}

INV-1: Компонент — один исполняемый файл `agy/statusline.sh` (`#!/usr/bin/env bash`); внешние зависимости — только `bash`, `jq`, `git`, `awk` и стандартные POSIX/macOS-утилиты (`cat`, `basename`, `sed` с флагом `E`/`I`, `grep`, `tr`, `printf`). Входные данные читаются из stdin (`StatusLineData` / совместимый JSON), переменных окружения (`STATUSLINE_RL_WARN_LEFT`, `STATUSLINE_RL_CRIT_LEFT`, `STATUSLINE_MAIN_BRANCH`, `NO_COLOR`) и рабочего дерева git. Скрипт не делает сетевых запросов, не читает секреты и не обращается к `~/.gemini/antigravity-cli/settings.json`.

INV-2: Репозиторий `~/dev/agent-statusline` — единственный источник правды: рантайм-копия `~/.gemini/antigravity-cli/statusline.sh` обновляется через `./sync.sh push agy`, а намеренные правки рантайма принимаются в репозиторий только после явного подтверждения (`./sync.sh pull --confirmed agy`) и проведения через контрактный цикл.

INV-3: Семантическая раздельность цветовых слоёв: оранжевый (`ORANGE`) и красный (`RED` / `STATE_ERR`) резервируются под количественные пороги квот (плюс отрицательный баланс строк `-B` в `∆:C+N/<bal>` и критическое состояние `agent_state == error`), не пересекаясь с цветами информационных маркеров (`branch`, `C` и `N` в `∆:C+N/<bal>`, положительный баланс `+B`) и нейтральных состояний; вторая недельная квота `3p`/Anthropic в парном сегменте `7d:G+3p%/X.X{d|h|m}` (при `< 100%`) окрашивается приглушённым серо-голубым (`RL_3P`, `38;5;110`) и перекрывается цветами светофора (`ORANGE` / `RED`) при падении ниже порогов; `agent_state` кодирует операционный статус двойным каналом (форма + цвет): фиксированные 3-символьные ASCII-знаки в шести цветовых группах (`===` серый для `idle`, цветные `...` / `>>>` / `***` / `???` / `!!!` для активных состояний) и исходная строка `$state` в цвете `STATE_WORK` для неизвестных значений, `•eff` — уровень рассуждений, модель — семейство, `branch` — скрыт на `MAIN_BRANCH` и жирный ярко-голубой вне её, разделитель `+` и знак `%` в парном `7d:G+3p%/X.X{d|h|m}`, а также суффикс обратного отсчёта до сброса 7-дневной квоты `/X.X{d|h|m}` в обоих режимах (`7d:Y%/X.X{d|h|m}` и `7d:G+3p%/X.X{d|h|m}`, как и значения `-` и `0` в `<bal>` и `7d:-/X.X{d|h|m}`) выводятся нейтральным цветом (без ANSI-окраски), `<mode>` — режим доступа. При непустом `NO_COLOR` все цветовые переменные и `RESET` обнуляются в `""`.

INV-4: Деградация без падения: отсутствие необязательных полей JSON (`.agent_state`, `.cycle_mode`, `.quota`, `.rate_limits`, `.model`, `.effort`), отсутствие одного из недельных бакетов `gemini`/`3p` в `.quota`, использование схемы `.rate_limits`, отсутствие, нечисловой или неконечный тип (`null`, строка, `NaN`/`Infinity`) полей сброса `reset_in_seconds` / `reset_time` / `resets_at` и квотных полей `remaining_fraction` / `used_percentage`, не-объектные или некорректные значения полей/JSON, отсутствие git-репозитория, пустой JSON `{}` и полностью пустой stdin `""` не приводят к ошибке или шуму в stderr — отсутствующие/некорректные сегменты и суффикс сброса `/X.X{d|h|m}` опускаются, парный недельный формат плавно откатывается к одиночному `7d:Y%/X.X{d|h|m}` (или `7d:-/X.X{d|h|m}`, если известно только время сброса без процента `7d`), `cwd` при пустом значении падает на `"."`, а скрипт завершается с кодом 0 и непустым выводом.

INV-5: В статус-лайне отсутствует сегмент объёма использованного контекста (`NNNk`) и не читаются поля `.context_window` / переменные `STATUSLINE_CTX_*`.

INV-6: Pre-push hook не обходится: блокировка пуша возвращает к устранению нарушения, а не к отключению проверки.

INV-7: Восстановимость: контракт исчерпывающе описывает все переменные, ANSI-коды палитры (включая `RL_3P` и `NEON`), `jq`-выражения, правила нормализации/сокращения модели и `effort`, логику квот `5h`/`7d` (включая 5-строчный вывод `quota_parsed` с `gem_week`/`tp_week`, помощник `rl_left_pct` и парный формат `7d:G+3p%/X.X{d|h|m}`), извлечение времени сброса 7-дневной квоты и форматирование/промоушен суффикса `/X.X{d|h|m}` в `fmt_reset`, объединённый git-счётчик `∆:C+N/<bal>`, маппинги знаков и цветов `agent_state` и режима доступа, а также разделители строки.

## Specification {#specification}

Состав ниже — полный нормативный состав компонента; реконструкция `agy/statusline.sh` выполняется по этому тексту.

**Чтение входа и конфигурация окружения.**

- Весь stdin считывается в начале работы: `input=$(cat)`.
- Переменные окружения с дефолтами:
  - `RL_WARN_LEFT="${STATUSLINE_RL_WARN_LEFT:-20}"` — порог предупреждения (оранжевый) по остатку квоты в процентах (строго меньше).
  - `RL_CRIT_LEFT="${STATUSLINE_RL_CRIT_LEFT:-5}"` — критический порог (красный) по остатку квоты в процентах (строго меньше).
  - `MAIN_BRANCH="${STATUSLINE_MAIN_BRANCH:-main}"` — имя основной (домашней) ветки git, сегмент которой скрывается в выводе.

**Палитра ANSI (256 цветов) и `NO_COLOR`.**

- Коды задаются через ANSI-C quoting `$'\033[...m'`:
  - Базовый серый и информационные цвета / светофор: `GRAY=$'\033[38;5;245m'` (`idle` → `===`, ручной режим `ask`/`strict`), `ORANGE=$'\033[38;5;208m'` (предупреждение квоты), `RED=$'\033[38;5;196m'` (критический остаток квоты и отрицательный баланс строк `-B` в `∆:C+N/<bal>`), `GREEN=$'\033[38;5;40m'` (новые файлы и положительный баланс строк `+B` в `∆:C+N/<bal>`), `YELLOW=$'\033[38;5;220m'` (изменённые отслеживаемые файлы), `BRANCH_HI=$'\033[1;38;5;51m'` (ветка, отличная от `MAIN_BRANCH`), `RL_3P=$'\033[38;5;110m'` (приглушённый серо-голубой для второй недельной квоты `3p`/Anthropic в `7d:G+3p%`, когда `< 100%` и не перекрыт `ORANGE`/`RED`).
  - Градация состояния агента (`agent_state`): `STATE_INIT=$'\033[38;5;75m'` (`initializing`, `authenticating` → `...`), `STATE_WORK=$'\033[1;38;5;81m'` (`thinking`, `working` → `>>>`, а также прочие не-`idle` неизвестные значения как исходный текст `$state`), `STATE_TOOL=$'\033[1;38;5;214m'` (`tool_use`, `merging` → `***`), `STATE_REV=$'\033[1;38;5;201m'` (`reviewing` → `???`), `STATE_ERR=$'\033[1;38;5;196m'` (`error` → `!!!`).
  - Градация уровня рассуждений (`•eff`): `EFF_LOW=$'\033[1;38;5;203m'`, `EFF_MED=$'\033[1;38;5;214m'`, `EFF_HIGH=$'\033[1;38;5;118m'`, `EFF_XHIGH=$'\033[1;38;5;201m'` (`xhigh` и `max`).
  - Семейства моделей (обычное начертание): `OPUS=$'\033[38;5;135m'` (Opus / Carbon / Orchestrator), `SONNET=$'\033[38;5;211m'` (Sonnet / Hydrogen), `FABLE=$'\033[38;5;43m'` (Fable / Argon), `HAIKU=$'\033[38;5;75m'` (Haiku / Flash), `NEON=$'\033[38;5;222m'` (Neon, тёплый светло-золотой).
  - Градация режима доступа (`<mode>`): `MODE_PLAN=$'\033[38;5;75m'` (`plan` и неизвестные режимы), `MODE_EDIT=$'\033[1;38;5;214m'` (`accept-edits`), `MODE_AUTO=$'\033[1;38;5;118m'` (`auto`), `MODE_BEST=$'\033[38;5;135m'` (`best-of-n`), `MODE_YOLO=$'\033[1;38;5;203m'` (`yolo` / `always-proceed`).
  - Сброс: `RESET=$'\033[0m'`.
- При `[ -n "${NO_COLOR:-}" ]` все 27 переменных (`GRAY`, `ORANGE`, `RED`, `GREEN`, `YELLOW`, `BRANCH_HI`, `RL_3P`, `STATE_INIT`, `STATE_WORK`, `STATE_TOOL`, `STATE_REV`, `STATE_ERR`, `EFF_LOW`, `EFF_MED`, `EFF_HIGH`, `EFF_XHIGH`, `OPUS`, `SONNET`, `FABLE`, `HAIKU`, `NEON`, `MODE_PLAN`, `MODE_EDIT`, `MODE_AUTO`, `MODE_BEST`, `MODE_YOLO`, `RESET`) обнуляются в `""`.

**Разбор полей входного JSON и нормализация модели / `effort`.**

Каждое поле извлекается через `jq -r ... <<<"$input" 2>/dev/null` с защитой `?` на каждом шаге доступа к свойствам объекта и фильтром `| strings` на скалярных строковых полях (чтобы не-объектные или не-строковые значения не срывали fallback и не попадали в вывод как JSON-сериализованные объекты/массивы):

1. `state`: `(.agent_state? | strings) // empty`.
2. `mode`: `(.cycle_mode? | strings) // (.mode? | strings) // (.permission_mode? | strings) // empty`.
3. `product`: `(.product? | strings) // empty`.
4. `cwd`: `(.workspace?.current_dir? | strings | select(length > 0)) // (.cwd? | strings | select(length > 0)) // "."`. Если `cwd` остался пустым (например, на полностью пустом или некорректном stdin `""`, когда `jq` не получил ни одного JSON-значения), выполняется `[ -z "$cwd" ] && cwd="."`, после чего вычисляется `dir=$(basename -- "$cwd" 2>/dev/null); [ -z "$dir" ] && dir="."`.
5. `raw_model`: `(.model?.display_name? | strings) // empty` с фильтрацией `sed 's/ context)/)/'`.
6. `model_id`: `(.model?.id? | strings) // empty`.
7. `eff`: `(.effort?.level? | strings) // (.model?.effort? | strings) // empty`. Если `eff` пуст, перебором `for src_eff in "$raw_model" "$model_id"` (с `shopt -s nocasematch` перед циклом и `shopt -u nocasematch` после него) ищется суффикс вида `\((low|medium|high|xhigh|max)\)$` или `-(low|medium|high|xhigh|max)$`; первое совпадение записывается в `eff="${BASH_REMATCH[1]}"`.
8. `model`: `raw_model` преобразуется конвейером `sed -E` (все правила нечувствительны к регистру, флаг `I`):
   1. `s/ \((Low|Medium|High|XHigh|Max)\)$//I` — снимает суффикс `effort` в скобках, уже вынесенный в `•eff`;
   2. `s/Gemini[- ]+//Ig` — удаляет слово `Gemini` с последующим дефисом или пробелом в любой позиции (например, `Gemini 4 Argon` → `4 Argon`);
   3. `s/Pro +(Orch[ei]strator)/\1/Ig` — убирает `Pro ` перед `Orchestrator`/`Orchistrator`;
   4. `s/Orch[ei]strator *\(([^)]+)\)/Orch. \1/Ig` — раскрывает `Orchestrator (Carbon)` / `Orchestrator (Argon)` в `Orch. Carbon` / `Orch. Argon`;
   5. `s/Orch[ei]strator[- ]+/Orch. /Ig` — сокращает `Orchestrator-X` / `Orchistrator X` в `Orch. X`;
   6. `s/Orch[ei]strator$/Orch./I` — сокращает голое слово `Orchestrator`/`Orchistrator` на конце строки в `Orch.`.

**Извлечение квот `5h`, `7d`, времени до сброса 7d и раздельных недельных бакетов `gemini`/`3p` (`quota_parsed` → `five`, `week`, `week_reset`, `gem_week`, `tp_week`).**

- Единый вызов `jq -r --arg mid "$model_id" --arg mname "$raw_model" ... <<<"$input" 2>/dev/null` печатает пять строк (`$five`, `$week`, `$week_reset`, `$gem_week`, `$tp_week`), которые считываются в `five`, `week`, `week_reset`, `gem_week` и `tp_week` (изначально обнулены в `""`) через five-line `IFS= read -r` (heredoc) только при `[ -n "$quota_parsed" ]`.
- Вспомогательные функции `jq`:
  - `slugify`: `ascii_downcase | gsub("[^a-z0-9.]+"; "-") | sub("^-+"; "") | sub("-+$"; "")`.
  - `model_family`: по объединённой строке `($mid + " " + $mname)` в нижнем регистре (`ascii_downcase`) возвращает `"gemini"` при совпадении с `"gemini|argon|carbon|hydrogen|neon|flash|orch[ei]strator"`, `"3p"` при совпадении с `"claude|opus|sonnet|haiku|fable|anthropic|gpt|3p"`, иначе `""`.
  - `bucket_family`: по ключу бакета в `.quota` (приводится к нижнему регистру через `ascii_downcase`) возвращает `"gemini"` при совпадении с `"gemini|argon|carbon|hydrogen|neon|flash|orch[ei]strator"`, `"3p"` при совпадении с `"^3p|claude|opus|sonnet|haiku|fable|anthropic|gpt"`, иначе `""`.
  - `bucket_win($k; $b)`: по ключу `$k` в нижнем регистре (`ascii_downcase`) возвращает `"7d"` при совпадении с `"weekly|7d|week"`, `"5h"` при совпадении с `"5h|five"`, иначе `"7d"` при `(($b.reset_in_seconds? // 0) | type == "number" and isfinite and (isnan | not) and . > 86400)`, иначе `"5h"`.
  - `used_pct($b)`: `if ((($b.remaining_fraction? // null) | (type == "number" and isfinite and (isnan | not) and ((100 - (. * 100)) | isfinite)))) then ((100 - ($b.remaining_fraction * 100)) | tostring) else empty end`.
  - `reset_sec($b)`: определяет оставшиеся секунды до сброса бакета `$b`:
    1. если `(($b.reset_in_seconds? // null) | type == "number" and isfinite and (isnan | not))`, возвращает `((if $b.reset_in_seconds < 0 then 0 else $b.reset_in_seconds end) | tostring)`;
    2. иначе если `(($b.reset_time? // null) | type == "string")`, удаляет дробные секунды `sub("\\.[0-9]+"; "")`, нормализует суффикс `+00:00` в `Z` (`sub("\\+00:00$"; "Z")`), разбирает дату через `try fromdateiso8601 catch null` в `$ts` и при `$ts != null` возвращает `((($ts - now) | if . < 0 then 0 else . end) | tostring)`, иначе `""`;
    3. иначе возвращает `""`.
- Вычисляемые привязки и отбор бакетов из `.quota`:
  - `(($mid + " " + $mname) | model_family) as $fam` — активное семейство модели;
  - `($mid | slugify) as $mslug` и `($mname | slugify) as $nslug` — слаги идентификатора и исходного display-имени модели для точного сопоставления персональных бакетов;
  - `$all`: все записи `.quota? // {}` (если объект), чьи значения — объекты, у которых либо конечная не-`NaN` доля `remaining_fraction?` с конечным результатом `100 - (. * 100)`, либо непустой результат `reset_sec(.value)` (`select((.value | type) == "object" and (((.value.remaining_fraction? // null) | (type == "number" and isfinite and (isnan | not) and ((100 - (. * 100)) | isfinite))) or (reset_sec(.value) != "")))`);
  - `$fam_entries`: если `$fam != ""`, все элементы `$all`, у которых `(.key | bucket_family) == $fam or .key == $mid or .key == $mslug or .key == $nslug` (иначе `[]`);
  - `$picked`: если `($fam_entries | length) > 0`, используется `$fam_entries`, иначе `$all`;
  - `((.rate_limits?.seven_day?.used_percentage? // null) | type == "number" and isfinite and (isnan | not)) as $has_rl_week` — признак использования схемы `.rate_limits` для недельного окна (исключает смешивание с `.quota`).
- Значение `$five`: если `((.rate_limits?.five_hour?.used_percentage? // null) | type == "number" and isfinite and (isnan | not))`, берётся `(.rate_limits.five_hour.used_percentage | tostring)`; иначе первый элемент из `$picked` с `bucket_win(.key; .value) == "5h"`, преобразованный через `used_pct(.value)` (или `""`).
- Значение `$week`: `if $has_rl_week then (.rate_limits.seven_day.used_percentage | tostring) else ([ $picked[] | select(bucket_win(.key; .value) == "7d") | used_pct(.value) ][0] // "") end`.
- Значение `$week_reset`: если `((.rate_limits?.seven_day?.resets_at? // null) | type == "number" and isfinite and (isnan | not) and . > 0)`, берётся `(((.rate_limits.seven_day.resets_at - now) | if . < 0 then 0 else . end) | tostring)`; иначе первый непустой элемент `[ $picked[] | select(bucket_win(.key; .value) == "7d") | reset_sec(.value) | select(. != "") ][0] // ""`.
- Значение `$gem_week`: `if $has_rl_week then "" else ([ $all[] | select((.key | bucket_family) == "gemini" and bucket_win(.key; .value) == "7d") | used_pct(.value) ][0] // "") end`.
- Значение `$tp_week`: `if $has_rl_week then "" else ([ $all[] | select((.key | bucket_family) == "3p" and bucket_win(.key; .value) == "7d") | used_pct(.value) ][0] // "") end`.
- Формат вывода `jq`-программы: `"\($five)\n\($week)\n\($week_reset)\n\($gem_week)\n\($tp_week)"`.

**Сборка выходной строки.**

1. **Левый сегмент `agent_state` и `dir`:**
   - При непустом `state` сначала задаются `s_label="$state"` и `scol=""`, затем по `$(tr '[:upper:]' '[:lower:]' <<<"$state")` выбираются 3-символьный ASCII-знак `s_label` и цвет `scol`:
     - `idle` → `s_label="==="`, `scol="$GRAY"`;
     - `initializing` | `authenticating` → `s_label="..."`, `scol="$STATE_INIT"`;
     - `thinking` | `working` → `s_label=">>>"`, `scol="$STATE_WORK"`;
     - `tool_use` | `merging` → `s_label="***"`, `scol="$STATE_TOOL"`;
     - `reviewing` → `s_label="???"`, `scol="$STATE_REV"`;
     - `error` → `s_label="!!!"`, `scol="$STATE_ERR"`;
     - `*` (любое прочее непустое состояние) → `s_label` сохраняет исходную строку `$state` (в оригинальном регистре), `scol="$STATE_WORK"`.
   - Исходная переменная `state` при этом не перезаписывается, чтобы последующая проверка `[ -n "$state" ]` для дефолта `mode="ask"` сохраняла семантику наличия сессии Antigravity.
   - Начальное значение `out` собирается в двойных кавычках (чтобы символы `*` и `?` в `***`, `???` и неизвестных состояниях не вызывали glob-раскрытия): `${scol}${s_label}${RESET}  ${dir}` (если `scol` непуст) или `${s_label}  ${dir}` (если `scol` пуст, например при `NO_COLOR=1`); при пустом `state` — `out="$dir"`.

2. **Git-сегменты (`branch`, `∆:C+N/<bal>`):**
   - Ветка определяется командой `branch=$(git -C "$cwd" --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null)`, и если результат пуст — fallback из JSON: `[ -z "$branch" ] && branch=$(jq -r '(.vcs?.branch? | strings) // empty' <<<"$input" 2>/dev/null)`.
   - Git-блок обрабатывается при `[ -n "$branch" ]`:
     - **Ветка:** выводится только если `branch != "$MAIN_BRANCH"` — к `out` дописывается `  ${BRANCH_HI}${branch}${RESET}`; при `branch = "$MAIN_BRANCH"` сегмент ветки опускается (без добавления в `out`).
     - **Объединённый счётчик файлов и баланса строк `∆:C+N/<bal>`:** всегда показывается при `[ -n "$branch" ]` (в том числе на `MAIN_BRANCH` и при чистом дереве). По `porc=$(git -C "$cwd" --no-optional-locks status --porcelain 2>/dev/null)` при непустом `porc`: `n=$(grep -c '^??' <<<"$porc")`, `c=$(grep -vc '^??' <<<"$porc")`; иначе `n=0; c=0`. Функция `col_n(number, color)` при `[ "$1" -gt 0 ] 2>/dev/null` печатает `printf '%s%s%s' "$2" "$1" "$RESET"`, а иначе (включая `0`) — нейтральное `printf '%s' "$1"`. Для баланса строк отслеживаемых файлов по `diffstat=$(git -C "$cwd" --no-optional-locks diff HEAD --numstat 2>/dev/null)` числовые колонки суммируются локале-независимо через `la=$(LC_ALL=C awk '$1 ~ /^[0-9]+$/ {a+=$1} END{printf "%.0f", a+0}' <<<"$diffstat")` и `lr=$(LC_ALL=C awk '$2 ~ /^[0-9]+$/ {d+=$2} END{printf "%.0f", d+0}' <<<"$diffstat")` (бинарные строки с `-` отфильтровываются регулярным выражением `^[0-9]+$`). Если `[ "$la" -eq 0 ] && [ "$lr" -eq 0 ]`, то `bal_s="-"` (нет изменённых текстовых строк, нейтрально); иначе вычисляется `bal=$(( la - lr ))`: при `[ "$bal" -gt 0 ]` → `bal_s="${GREEN}+${bal}${RESET}"`, при `[ "$bal" -lt 0 ]` → `bal_s="${RED}${bal}${RESET}"`, иначе (`la == lr > 0`) → `bal_s="0"` (нейтрально). Дописывается `  ∆:$(col_n "$c" "$YELLOW")+$(col_n "$n" "$GREEN")/${bal_s}`.

3. **Сегмент модели (`model`) и уровня рассуждений (`•eff`):**
   - При `[ -n "$model" ]` перебираются `for src in "$raw_model" "$model_id"` (в нижнем регистре, до первого совпадения, в точном порядке веток): `*sonnet*|*hydrogen*` → `SONNET`, `*fable*|*argon*` → `FABLE`, `*haiku*|*flash*` → `HAIKU`, `*neon*` → `NEON`, `*opus*|*carbon*|*orchestrator*|*orchistrator*` → `OPUS`. Дописывается `  ${mcol}${model}${RESET}` (или `  $model`).
   - При `[ -n "$eff" ]` нижний регистр `eff_lc` отображается в метку и цвет: `low` → `L` (`EFF_LOW`), `medium` → `M` (`EFF_MED`), `high` → `H` (`EFF_HIGH`), `xhigh` → `XH` (`EFF_XHIGH`), `max` → `X` (`EFF_XHIGH`), прочее → `$eff` без цвета. Разделитель `sep` равен `•` при непустом `model`, иначе `  `. Дописывается `$sep${ecol}${ef}${RESET}` (или `$sep$ef`).

4. **Сегмент квот (`5h:X% 7d:Y[+Z]%/X.X{d|h|m}`, слой Traffic Light с опциональной долей `RL_3P` и нейтральным суффиксом сброса):**
   - Вспомогательная функция `rl_left_pct(used_pct)`: при пустом `$1` возвращается с кодом `1`; выполняет локале-независимый расчёт через `LC_ALL=C awk -v u="$1" 'BEGIN { if (u !~ /^[+-]?([0-9]+([.][0-9]+)?|[.][0-9]+)([eE][+-]?[0-9]+)?$/) exit 1; p = 100 - sprintf("%.0f", u); if (p <= 0) p = 0; s = sprintf("%.0f", p); if (s !~ /^[0-9]+$/ || length(s) > 18) exit 1; print s }'`, отбрасывая нечисловой, неконечный или переполняющий ввод без ошибки и округления к `100%`.
   - Вспомогательная функция `rl_seg(label, used_pct)`: объявляет `local p col=""` отдельно от присваивания (чтобы в Bash 3.2 код возврата `local` не маскировал отказ), затем `p=$(rl_left_pct "$2") || return 0`; если `p < RL_CRIT_LEFT` → `RED`, иначе если `p < RL_WARN_LEFT` → `ORANGE`; печатает `${col}${label}:${p}%${RESET}` (или `${label}:${p}%`).
   - Вспомогательная функция `fmt_reset(remaining_seconds)`:
     - при пустом `$1` возвращается без вывода (`return`);
     - `local val; val=$(LC_ALL=C awk -v s="$1" 'BEGIN { ... }') || return 0` — объявление `local val` выполняется отдельно от присваивания, чтобы код возврата `local` в Bash 3.2 не маскировал `exit 1` из `awk`; `LC_ALL=C` гарантирует десятичную точку независимо от локали, а проверка соответствия числовому регулярному выражению `^[+-]?([0-9]+([.][0-9]+)?|[.][0-9]+)([eE][+-]?[0-9]+)?$` при несовпадении завершает `awk` с `exit 1`, и `fmt_reset` выходит с `return 0` без вывода;
     - отрицательные значения зажимаются в `0`: `r = s + 0; if (r <= 0) r = 0` (исключает `-0.0m`);
     - единица выбирается с повышением разряда при граничном округлении и форматируется в переменную `out`:
       - если `r >= 86400`: `out = sprintf("%.1fd", r / 86400)`;
       - иначе если `r >= 3600`: вычисляется `h = sprintf("%.1f", r / 3600) + 0`; если `h >= 24`, `out = sprintf("%.1fd", r / 86400)`, иначе `out = sprintf("%.1fh", h)`;
       - иначе: вычисляется `m = sprintf("%.1f", r / 60) + 0`; если `m >= 60`, `out = sprintf("%.1fh", r / 3600)`, иначе `out = sprintf("%.1fm", m)`;
     - защита от переполнения и `inf`: `if (out !~ /^[0-9]+[.][0-9][dhm]$/ || length(out) > 18) exit 1; print out`;
     - выводит `printf '%s' "$val"` в нейтральном цвете (без ANSI-кодов).
   - Сборка группы `rl`:
     - `seg=$(rl_seg 5h "$five"); [ -n "$seg" ] && rl="$seg"`;
     - для 7-дневного окна сначала вычисляются `p_gem` (из `gem_week`, если непуст, через `p_gem=$(rl_left_pct "$gem_week") || p_gem=""`) и `p_3p` (из `tp_week`, если непуст, через `p_3p=$(rl_left_pct "$tp_week") || p_3p=""`), а также `seg=""`:
       - если `[ -n "$p_gem" ] && [ -n "$p_3p" ] && [ "$p_3p" -lt 100 ]`:
         - для левой части (`7d:${p_gem}`) выбирается цвет `g_col`: `RED` при `p_gem < RL_CRIT_LEFT`, `ORANGE` при `p_gem < RL_WARN_LEFT`, иначе `""`; формируется `g_part="${g_col}7d:${p_gem}${RESET}"` при непустом `g_col` или `g_part="7d:${p_gem}"`;
         - для правой части (`${p_3p}`) выбирается цвет `t_col`: `RED` при `p_3p < RL_CRIT_LEFT`, `ORANGE` при `p_3p < RL_WARN_LEFT`, иначе `"$RL_3P"`; формируется `t_part="${t_col}${p_3p}${RESET}"` при непустом `t_col` или `t_part="${p_3p}"`;
         - объединяются в `seg="${g_part}+${t_part}%"` (разделитель `+` и знак `%` всегда нейтральны, порядок `Gemini+3p` фиксирован независимо от активной модели);
       - иначе: `seg=$(rl_seg 7d "$week")`;
     - затем вычисляется `rt=$(fmt_reset "$week_reset")`:
       - если `[ -n "$seg" ] && [ -n "$rt" ]` → `seg="${seg}/${rt}"` (поскольку `${RESET}` закрывает цветовую обёртку `7d:Y%` / `${p_3p}` до `%` или внутри `rl_seg`, суффикс `/${rt}` остаётся в нейтральном цвете даже при цветной квоте);
       - иначе если `[ -z "$seg" ] && [ -n "$rt" ]` → `seg="7d:-/${rt}"` (нейтральный цвет);
       - иначе (нет `rt`) → остаётся собранный `seg` (`7d:Y%`, `7d:G+3p%` или пусто);
     - при `[ -n "$seg" ]` добавляется к `rl` через один пробел (`rl="$rl${rl:+ }$seg"`); при непустом `rl` дописывается `  $rl`.

5. **Правый сегмент режима доступа (`<mode>`):**
   - Если `mode` пуст, но задан `state` или `product = "antigravity"`, подставляется `mode="ask"` (в `StatusLineData` пустой `cycle_mode` означает ручной режим с подтверждением).
   - При непустом `mode` по значению в нижнем регистре выбираются метка `m_label` и цвет `m_col`:
     - `ask` | `manual` | `default` | `normal` | `request-review` → `ask` (`GRAY`);
     - `strict` → `strict` (`GRAY`);
     - `plan` → `plan` (`MODE_PLAN`);
     - `accept-edits` | `edits` | `proceed-in-sandbox` → `accept-edits` (`MODE_EDIT`);
     - `auto` → `auto` (`MODE_AUTO`);
     - `bestn` | `best-of-n` → `best-of-n` (`MODE_BEST`);
     - `always-proceed` | `bypasspermissions` | `yolo` → `yolo` (`MODE_YOLO`);
     - `*` (прочие значения) → исходный `$mode` (`MODE_PLAN`).
   - Дописывается `  ${m_col}${m_label}${RESET}` (или `  $m_label`).

6. Завершение вывода: `printf '%s\n' "$out"`.

Out of scope (сознательно не в компоненте):

- Вывод и подсчёт использованного контекста (`NNNk`, `.context_window`): намеренно исключён, чтобы не перегружать статус-лайн (`INV-5`).
- Модификация `~/.gemini/antigravity-cli/settings.json`: закрыта системной границей защиты Antigravity CLI; пользовательские конфиги в этом файле правятся только самим пользователем вручную.
- Repo-механика (`sync.sh`, `.hooks/pre-push`, `.harness-pin`): принадлежит уровню репозитория (`AGENTS.md`, `README.md`), а не спецификации скрипта.

## Acceptance gates {#gates}

GATE-1 — полнота спецификации и соответствие рендеру: каждая семантическая точка `agy/statusline.sh` (3 переменные окружения, 26 цветовых кодов палитры включая `RL_3P` и `NEON` + `RESET` и `NO_COLOR`, разбор полей `StatusLineData` со строковыми гардами `| strings` и `basename --` / fallback `cwd="."`, 6 правил `sed -E` для сокращения модели, извлечение `effort`, 5-строчный парсер `.quota`/`.rate_limits` для `5h`, `7d`, `week_reset`, `gem_week` и `tp_week` с распознаванием `neon`/`anthropic` и без смешивания `.rate_limits` с `.quota`, помощник `rl_left_pct`, парный рендер `7d:G+3p%/X.X{d|h|m}` при `p_3p < 100` с цветом `RL_3P` и перекрытием светофора, форматирование и промоушен суффикса `/X.X{d|h|m}` в `fmt_reset` и его объединение с `7d`, маппинг 6 3-символьных ASCII-знаков и цветов `agent_state` (`===`, `...`, `>>>`, `***`, `???`, `!!!`), сохранение исходного `$state` в `STATE_WORK` для неизвестных состояний, сохранение `$state` для дефолта `ask`, отсутствие glob-раскрытия `***`/`???` и неизвестных `$state`, 5-цветная палитра Identity для моделей `OPUS`/`SONNET`/`FABLE`/`HAIKU`/`NEON` с приоритетом специфических семейств над `*orchestrator*`, градация режима доступа `<mode>`, скрытие ветки `MAIN_BRANCH` и выделение офф-`main` ветки (при сохранении `∆:C+N/<bal>` на `MAIN_BRANCH`), объединённый `∆:C+N/<bal>` со всеми четырьмя состояниями `-`/`0`/`+B` зелёным/`-B` красным, отсутствие `NNNk`) покрыта Specification и совпадает с рендером. Verify: построчная сверка `agy/statusline.sh` против `Specification` и тестовые прогоны JSON-пейлоадов и временных git-деревьев (все 9 известных состояний `agent_state`: `idle`, `initializing`, `authenticating`, `thinking`, `working`, `tool_use`, `merging`, `reviewing`, `error` + смешанный регистр вроде `IDLE`, `Working`, `Tool_Use`, `REVIEWING`, `ERROR` → точные 3-символьные знаки и ANSI-коды; неизвестные состояния вроде `compacting`, `ReTrying`, `a*b`, `???x` → исходный регистр в `1;38;5;81m`; прогон в каталоге с файлами, сопоставимыми с масками `***`, `???`, `a*b` и `???x` (например, `foo`, `bar`, `axb`, `foox`), с `NO_COLOR=1` по всем 6 знакам и glob-содержащим неизвестным состояниям (`a*b`, `???x`) → точные знаки/исходные строки без ANSI-кодов и без glob-раскрытия; сохранение дефолта `ask` при наличии `agent_state` и пустом `cycle_mode`; пропуск левого сегмента при `""`, `{}`, `{"agent_state":""}`, `{"agent_state":123}`; все 5 цветовых семейств моделей с точными ANSI-кодами: `Gemini 4 Carbon (High)` → `38;5;135m`, `Gemini 4 Hydrogen (Low)` → `38;5;211m`, `Gemini 4 Argon (Medium)` → `38;5;43m`, `Gemini 2.5 Flash` → `38;5;75m`, `Gemini 4 Neon (High)` → `38;5;222m`, оркестраторы `Orchestrator (Carbon)` → `38;5;135m`, `Orchestrator (Argon)` → `38;5;43m`, `Orchestrator (Hydrogen)` → `38;5;211m`, `Orchestrator (Neon)` → `38;5;222m`, fallback по `model_id` (`display_name: "Custom"`, `id: "gemini-4-neon-high"` → `38;5;222m`), отсутствие ANSI-кода для `Gemini 4 Neon (High)` при `NO_COLOR=1`, разные `cycle_mode`, ветка `main` (сегмент ветки скрыт, `∆:C+N/<bal>` выводится), кастомный `STATUSLINE_MAIN_BRANCH=master` (скрывает `master`, показывает `main` в `1;38;5;51m`), не-`main` ветка (`feat/x` в `1;38;5;51m`), detached `HEAD` (`HEAD` в `1;38;5;51m`), каталог вне git (ни ветки, ни `∆`), четыре ветки `∆:C+N/<bal>`: `-`, `0`, `+B`, `-B`, проверка `reset_in_seconds`/`reset_time`/`resets_at`, режим без процента `7d:-/X.X{d|h|m}` для `.quota` и `.rate_limits` и без сброса `7d:Y%`, парный `7d:G+3p%/X.X{d|h|m}`: `p_3p == 100` (`1.00` и округлённый `0.996` → одиночный `7d:97%/6.9d`), `p_3p == 99` (`0.994` → парный с `38;5;110m`), `p_3p == 87` → точный ANSI `7d:97+\033[38;5;110m87\033[0m%/6.9d`, `p_3p` warn (`ORANGE`) и `0`/`crit` (`RED`), `p_gem` warn/crit при нормальном `p_3p`, одновременные warn/crit на обоих числах, фиксированный порядок `G+3p` как при активной модели Gemini (`Gemini 4 Neon`), так и при активной модели Anthropic/Opus (`Claude Opus 4`), откат на одиночный при отсутствии одного из бакетов `gemini`/`3p`, при невалидном/`NaN` бакете `3p`, при `gemini-weekly` без `remaining_fraction` и активной модели `gemini` (`7d:-/6.9d`) и при наличии `.rate_limits.seven_day.used_percentage` даже при заполненной `.quota`, `NO_COLOR=1` на парном `7d` без ANSI-кодов, отрицательный зажим `< 0` → `0.0m`, нечисловые/неконечные/переполняющие поля `null`/`NaN`/`"NaN"`/`1e999`/`1e308`/`-1e308`/`-1e25`/битый `reset_time`, не-строковые поля и `cwd="-v"`, отсутствие ANSI-кодов на `+` и `%` в парном `7d:G+3p%/X.X{d|h|m}` и на `/X.X{d|h|m}` в обоих режимах (одиночном и парном) при цветных долях `7d` по `INV-3`, пороги переключения и промоушена `m`/`h`/`d`, изоляция семейств `gemini-weekly`/`3p-weekly`, локаль `LC_ALL=fr_FR.UTF-8`, полный пейлоад при `NO_COLOR=1`, пустой ввод `""` и `{}`).

GATE-2 — синхронизация и гейты харнесса проходят: `./sync.sh status` чист по всем компонентам включая `agy`, `.hooks/pre-push` завершается с кодом 0, `bash -n agy/statusline.sh` чист, деградация на `""` и `{}` вне git-репозитория возвращает код 0 и непустую строку. Verify: вывод `./sync.sh status`, `.hooks/pre-push </dev/null`, `bash -n agy/statusline.sh`, а также явный запуск вне git-репозитория: `(cd /tmp && printf '' | bash "$REPO_DIR/agy/statusline.sh")` и `(cd /tmp && printf '{}' | bash "$REPO_DIR/agy/statusline.sh")` (код 0, непустой вывод).

GATE-3 — независимые аудиты по `RULE-audit-pass` (`audit-prompts` + `audit-causal-structure` для контракта и независимый аудит кода для скрипта) завершены с нулём неустранённых объективных дефектов (либо с зафиксированным решением пользователя). Verify: запись и диспозиция находок в `contracts/agy-journal.md`.

## Risks {#risks}

RISK-1 — Дрейф между рантайм-файлом `~/.gemini/antigravity-cli/statusline.sh` и репозиторием при правках в живой сессии или сбросе привязки в `settings.json`: поскольку `~/.gemini/antigravity-cli/settings.json` закрыт системной границей защиты Antigravity, `./sync.sh` контролирует только сам скрипт `~/.gemini/antigravity-cli/statusline.sh`, но не может автоматически проверить или восстановить секцию `.statusLine` внутри `settings.json`. Mitigation: `./sync.sh push agy` атомарно обновляет рантайм-скрипт без изменения `settings.json`, а при потере привязки оператор однократно восстанавливает путь `~/.gemini/antigravity-cli/statusline.sh` в `settings.json` вручную; правки скрипта в живой сессии возвращаются в репо строго через `./sync.sh pull --confirmed agy` с прохождением контрактного цикла.

RISK-2 — Скрытое изменение JSON-схемы `StatusLineData` или имён квот/моделей в новых релизах `agy`, а также дискретность обновления отсчёта времени: переименование бакетов (`gemini-5h`, `gemini-weekly`, `3p-*`), полей `.cycle_mode`, `.agent_state`, `reset_in_seconds`/`reset_time`/`resets_at` или названий моделей (`Orchestrator (...)`) может нарушить подбор квоты, времени сброса, сокращение имени, цвет или показ парного недельного сегмента `7d:G+3p%`; кроме того, между ходами и в состоянии `idle` суффикс отсчёта `/X.X{d|h|m}` у `7d` обновляется только с частотой вызовов статус-лайна самим CLI (скрипт не запускает фоновый тикер). Mitigation: `jq`-парсер поддерживает обе схемы (`.rate_limits` и `.quota`), распознаёт бакеты как по имени (`5h`/`five`, `weekly`/`7d`/`week`), так и по числовому конечному `reset_in_seconds > 86400`, поддерживает запасные поля времени сброса (`reset_in_seconds` / `reset_time` наряду с `.rate_limits.seven_day.resets_at`) и fallback с `$fam_entries` на `$all`, а при переименовании или разделении недельных бакетов `gemini-weekly`/`3p-weekly` парный сегмент `7d:G+3p%` плавно деградирует к одиночному `7d:Y%`; шаг `0.1` (`d`/`h`/`m`) убирает субсекундный шум между обновлениями ходов, а отставание счётчика в длительном `idle` между вызовами CLI является принятым ограничением рендера без фонового тикера; `case`-блоки модели/состояний/режимов имеют ветку `*)` с осмысленным цветом/текстом по умолчанию, а изменение схемы в новом релизе `agy` закрывается отдельным контрактным эпизодом.

RISK-3 — Зависимость от диалекта `sed -E` с флагом `I`: на старых версиях BSD `sed` (до macOS 14) регистронезависимый флаг `I` в `s/...//I` не поддерживается. Mitigation: компонент нацелен на актуальное рабочее окружение macOS (`/usr/bin/sed` поддерживает флаг `I`), что проверено напрямую на целевой системе; при переносе на среду со старым BSD `sed` оформляется отдельный эпизод по переводу нормализации имени модели на POSIX `awk` (`tolower()`).

RISK-4 — Гонка чтения `bash` при перезаписи `~/.gemini/antigravity-cli/statusline.sh` на месте (in-place write) во время активных сессий `agy`: если редактировать рантайм-файл напрямую, параллельный процесс `bash`, уже читающий этот inode частями, может получить синтаксическую ошибку (`unexpected EOF`). Mitigation: рантайм всегда обновляется через `./sync.sh push agy` (`mktemp` + `mv`, атомарная замена inode), поэтому уже запущенные процессы дочитывают старый inode без сбоя.

## Q&A {#qa}

QA-1 — Как сокращать длинные названия моделей вроде `Orchestrator (Carbon)` / `Orchestrator (Argon)` / `Orchistrator-Gemini 4 Carbon`, чтобы экономить ширину статус-лайна. Decision: удалять `Gemini` (и `Pro` перед `Orchestrator`) в любой позиции названия и сжимать `Orchestrator (X)` / `Orchestrator-X` / `Orchistrator-X` в `Orch. X` (например, `Orch. Carbon`, `Orch. Argon`). Сохраняет мгновенную различимость оркестратора и конкретной модели-исполнителя без лишних скобок и повторения `Gemini`; альтернатива с однобуквенным `Orch(C)` отвергнута ради читаемости названия модели в цвете её семейства.

QA-2 — Какое дефолтное состояние и цвет показывать для режима доступа (`<mode>`), когда Antigravity CLI не передаёт поле `cycle_mode` в `StatusLineData`. Decision: если в payload есть признаки сессии Antigravity (`agent_state != ""` или `product == "antigravity"`), пустое поле интерпретируется как `ask` в спокойном сером цвете (`GRAY`); в самом бинарнике `agy` строка `StatusLineData.cycle_mode` имеет тег `omitempty` и опускается именно в базовом ручном режиме с подтверждением. Альтернатива скрывать `<mode>` при пустом `cycle_mode` отвергнута, чтобы правый сегмент не пропадал и контраст с активными режимами (`plan`, `accept-edits`, `auto`) оставался явным.

QA-3 — Почему `~/.gemini/antigravity-cli/settings.json` не синхронизируется скриптом `sync.sh` в отличие от `qoder` и `claude`. Decision: `~/.gemini/antigravity-cli/settings.json` защищён жёсткой системной границей Antigravity и не должен читаться или изменяться инструментами агента. Поэтому `sync.sh` синхронизирует для `agy` только сам исполняемый скрипт `agy/statusline.sh` ↔ `~/.gemini/antigravity-cli/statusline.sh`, а привязка `statusLine` в `settings.json` считается преднастроенной пользователем.

QA-4 — Почему счётчик файлов и дифф строк объединены в `∆:C+N/<bal>`, а время до сброса 7-дневного лимита встроено в `7d:Y%/X.X{d|h|m}` через разделитель `/` с сохранением `<mode>` справа. Decision:
1. **Единый разделитель `/`:** выбран вместо `:` (уже занятого как разделитель «ключ:значение» в `∆:`, `5h:`, `7d:`) и `|` (воспринимающегося как межсегментный барьер), визуально склеивая подполя внутри одного смыслового блока и экономя два пробела на каждый объединяемый сегмент.
2. **Баланс строк `<bal>` и различие `-` / `0`:** замена пары `δ:+A/-D` на чистый баланс `<bal>` в `∆:C+N/<bal>` сокращает ширину git-блока и сохраняет различение чистого состояния и уравновешенных правок: `-` обозначает отсутствие изменённых текстовых строк (`la == 0 && lr == 0`), тогда как `0` показывает ненулевые правки с нулевой суммарной дельтой (`la == lr > 0`). Альтернатива оставлять отдельный сегмент `δ:` или выводить `0` на чистом дереве отвергнута, чтобы не путать отсутствие правок с симметричным изменением строк и не тратить горизонтальное пространство.
3. **Склейка времени сброса в `7d:Y%/X.X{d|h|m}`:** присоединение отсчёта прямо к 7-дневной метрике делает отдельный префикс (например, греческую букву) и отдельный хвостовой сегмент избыточными, оставляя правый маркер режима доступа `<mode>` крайней точкой строки. Шкала `d` (от 24 ч), `h` (от 1 ч до < 24 ч) и `m` (меньше часа) с повышением разряда на границе (`24.0h` → `1.0d`, `60.0m` → `1.0h`) избавляет от бессмысленной дробной секунды `.0s` и ложного ожидания по-секундного тикера, а нейтральный цвет суффикса `/X.X{d|h|m}` не смешивается со светофором `ORANGE`/`RED` (`INV-3`). При отсутствии процента `7d` конструкция `7d:-/X.X{d|h|m}` сохраняет видимость времени сброса без утраты контекста окна.

QA-5 — Почему левый сегмент `agent_state` использует фиксированные 3-символьные ASCII-знаки (`===`, `...`, `>>>`, `***`, `???`, `!!!`) в связке 1:1 с шестью цветами и выводит исходное слово для неизвестных состояний. Decision:
1. **Однородные 3-символьные ASCII-знаки против текстовых слов и скобочных форм (`[*]`, `[?]`, `[!]`):** фиксированная ширина в 3 ячейки на чистом 7-bit ASCII удерживает все правые колонки строки (`dir`, ветка, `∆`, модель, квоты, `<mode>`) на неизменных позициях при каждом цикле смены состояний и не зависит от метрик шрифтов emoji или Nerd Fonts; однородные тройки несут форму всем трёхсимвольным силуэтом для периферийного считывания, тогда как словесные метки разной длины (`idle` vs `authenticating`) сдвигают строку на 3–10 колонок, а скобочные формы с общими `[` и `]` (отвергнуты) оставляют различимым лишь один средний символ.
2. **Связка 1:1 с шестью цветовыми группами против дробления редких состояний (`authenticating`, `thinking`, `merging`):** шесть знаков точно дублируют шесть цветовых слоёв («форма + цвет») с минимальной когнитивной нагрузкой и сохраняют полную различимость при `NO_COLOR=1`; дополнительное расщепление алиасов вроде `@@@` / `~~~` / `///` отвергнуто, чтобы не множить знаки при общей операционной семантике.
3. **Исходный `$state` в `STATE_WORK` для ветки `*` против единого общего глифа:** сохранение исходной строки неизвестного состояния делает сразу заметным появление нового значения `agent_state` в будущих релизах `agy`, вместо того чтобы молча скрывать его за общим знаком-заглушкой (отвергнуто).

QA-6 — Как и когда отображается недельная квота моделей Anthropic (`3p`) в недельном сегменте `7d`, в каком порядке выводятся числа и какой цвет для неё выбран. Decision:
1. **Порог `< 100%` по округлённому целому остатку и сохранение одиночного `5h`:** вторая доля в `7d:G+3p%` появляется только при наличии обоих валидных недельных бакетов (`gemini` и `3p`) в `.quota` (без смешивания со схемой `.rate_limits`) и когда округлённый целый остаток `3p` строго меньше `100` (`0..99`). Проверка по округлённому целому в `bash` исключает шум вроде `7d:97+100%` при микрорасходе (`remaining_fraction = 0.996`); окно `5h` остаётся одиночным для активного семейства, поскольку 5-часовой роллинг-лимит интересен только для текущей работающей модели.
2. **Фиксированный порядок `Gemini+3p` независимо от активной модели:** в `7d:G+3p%` левое число всегда относится к `gemini`, а правое — к `3p` (включая сценарий, когда активна модель Claude/Anthropic). Отвергнут динамический пересчёт в духе «активная+другая», чтобы позиция и цвет никогда не меняли семантику при переключении модели.
3. **Приглушённый серо-голубой `RL_3P` (`38;5;110`) с перекрытием светофором против жёлтого/охры:** регулярный серо-голубой цвет `38;5;110` спокойно отделяет второе значение от нейтрального текста и не сближается с оранжевым предупреждением светофора (`ORANGE`, `38;5;208`) по `INV-3` — в отличие от отвергнутых жёлтых/охристых оттенков; при падении остатка ниже `RL_WARN_LEFT` или `RL_CRIT_LEFT` любая из двух половин переключается на `ORANGE` или `RED`, а разделитель `+`, знак `%` и суффикс сброса `/X.X{d|h|m}` остаются нейтральными.

QA-7 — Почему для семейства `Neon` выбран отдельный 5-й цвет слоя Identity (`NEON`, `38;5;222`) и почему ветка `*neon*` стоит раньше `*orchestrator*`. Decision:
1. **Отдельный тёплый светло-золотой `38;5;222` (`#ffd787`, обычное начертание) против переиспользования `HAIKU` (`38;5;75`) или неоново-мятного (`38;5;156`):** в Antigravity CLI все четыре линейки Gemini 4 (`Carbon` — фиолетовый `135`, `Argon` — бирюзовый `43`, `Hydrogen` — розовый `211`, `Neon` — тёплый светло-золотой `222`) и `Haiku`/`Flash` (небесно-голубой `75`) получают пять попарно различимых оттенков обычного начертания. Светло-золотой `38;5;222` держится в стороне от оранжево-красного светофора (`ORANGE` `208`, `RED` `196`) и даёт высокий контраст с приклеенными `•H` (`1;38;5;118`, жирный лаймовый) и `•XH` (`1;38;5;201`, жирная маджента); переиспользование `HAIKU` (`75`) отвергнуто, чтобы `Neon` визуально отличался от `Flash`/`Haiku`, а неоново-мятный (`156`) отвергнут из-за ослабления контраста рядом с лаймовым `•H`.
2. **Порядок `*neon*` до `*opus*|*carbon*|*orchestrator*|*orchistrator*`:** гарантирует, что `Orchestrator (Neon)` получает цвет `NEON`, согласованно с `Orchestrator (Argon)` → `FABLE` и `Orchestrator (Hydrogen)` → `SONNET`, тогда как `Orchestrator (Carbon)` и голое `Orchestrator` остаются в `OPUS` (`38;5;135`).

QA-8 — Почему при совпадении текущей ветки с `MAIN_BRANCH` (`main`) сегмент ветки скрывается, а не выводится серым. Decision: в базовом рабочем состоянии на домашней ветке (`main`) отсутствие сегмента экономит ширину плотной строки `agy` и превращает появление ветки (`1;38;5;51`) в чистый сигнал отклонения от базы (рабочая ветка, `master` при дефолтном `MAIN_BRANCH=main`, detached `HEAD`). При этом счётчик `∆:C+N/<bal>` выводится всегда при `[ -n "$branch" ]`, поэтому git-репозиторий на `main` (есть `∆:C+N/<bal>`, нет ветки) однозначно отличим от каталога вне git без `.vcs.branch` (нет ни ветки, ни `∆`); альтернатива показывать `main` серым (`GRAY`) отвергнута как визуальный шум в самом частом состоянии.
