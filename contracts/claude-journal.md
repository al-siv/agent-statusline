---
id: claude-journal
title: claude — Contract Journal
kind: journal
contract: claude.md
created: 2026-11-15
updated: 2026-12-02
---

# claude — Journal

## Episodes {#episodes}

### EP-1 (status: implemented) — базовая спецификация компонента Claude Code (baseline backfill)
touched: INV-1..INV-6, Specification, GATE-1..GATE-3, RISK-1..RISK-5, QA-1, QA-2

Полный снимок спецификации компонента `claude` (`claude/statusline.sh` и иллюстрация `docs/claude-example.svg`) при переносе из репозитория `~/dev/claude-code-status-line` (коммит `e93beda440c56836641f11f60814b91107318409`, 2026-11-15) в единый репозиторий `~/dev/agent-statusline` (research: [../analysis/2026-11-15-multi-harness-statusline-research.md](../analysis/2026-11-15-multi-harness-statusline-research.md)). По правилу backfill (`RULE-contract-first`, `RULE-audit-pass`) скрипт перенесён байт-в-байт без скрытых правок; особенности baseline-реализации (поведение на пустом stdin вне git-репозитория и предположения о типах/локали в `rl_seg`) зафиксированы в `RISK-4` и `RISK-5`. Рантайм-копия развёрнута в `~/.claude/statusline.sh`, а привязка `.statusLine` в `~/.claude/settings.json` переведена на `STATUSLINE_SAFE_EFFORT="medium high xhigh" bash ~/.claude/statusline.sh` под управление `./sync.sh`.

GATE-1: pass (2026-11-15) — построчная сверка `claude/statusline.sh` (253 строки) против `Specification` в `contracts/claude.md`: все переменные окружения, 11 переменных палитры и `NO_COLOR`, 11 полей JSON, git-сегменты (`branch`, `∆:C+N`, `δ:+A/-D`), цвета семейств моделей, форматирование и флаг `•eff`, функции `acw_settings` и `ctx_window`, светофоры `NNNk` и `5h`/`7d` покрыты полностью (`(a) = 0`, `(b) = 0`, `(c) = 0`).

GATE-2: pass (2026-11-15) — после выполнения `./sync.sh push` рантайм-копия `~/.claude/statusline.sh` и привязка `.statusLine` в `~/.claude/settings.json` развёрнуты, `./sync.sh status` чист (`in sync: qoder claude codex`), `bash -n claude/statusline.sh` и `.hooks/pre-push` завершаются с кодом 0.

GATE-3: pass (2026-11-15) — независимый аудит backfill-снимка по `RULE-audit-pass` (`audit-prompts` + `audit-causal-structure`, агент `aeae0ef6`, и независимый аудит кода/механики, агент `1d4ad14f`): двунаправленная сверка `Specification` против `claude/statusline.sh` подтвердила 100% покрытие без расхождений. Текстовые находки по контракту и журналу устранены: порядок фиксации `GATE-2` после реального `./sync.sh push` (F-2, High — fixed), снятие inline-маркеров коммита/эпизода в `RISK-4`/`RISK-5`/`QA-1` по `RULE-provenance` (F-5, Medium — fixed), унификация относительного пути журнала в `refs` (F-6, Low — fixed), добавление `cat` в список стандартных утилит `INV-1` и уточнение зависимости пустого stdin от git-дерева с коммитами в `INV-4`/`RISK-4` (Defects 6 и 7.1, Low — fixed).

### EP-2 (status: implemented) — объединение git-счётчиков в ∆:C+N/<bal> и добавление времени до сброса 7d в 7d:Y%/X.X{d|h|m}
touched: Map, Purpose, Invariants (INV-3, INV-4, INV-6), Specification, Acceptance gates (GATE-1), Risks (RISK-5), Q&A (QA-3)

Уплотнить статус-лайн Claude Code, объединив связанные счётчики через единый разделитель `/`:

1. **Единый git-сегмент `∆:C+N/<bal>` (вместо раздельных `∆:C+N  δ:+A/-D`):**
   - Сохранить цветные счётчики файлов (`C` изменённых отслеживаемых жёлтым при `> 0`, `N` новых неотслеживаемых зелёным при `> 0`).
   - Вместо отдельных `+A/-D` рассчитывать чистый баланс изменённых строк по `diffstat` (`la` добавлено, `lr` удалено, суммирование через `LC_ALL=C awk ... END{printf "%.0f", ...}` с фильтрацией бинарных строк `^[0-9]+$`):
     - если `la == 0 && lr == 0` (нет изменённых текстовых строк — чистое дерево, только untracked или только бинарные правки) → нейтральный `-`;
     - если есть правки, но `la == lr` (`bal == 0`) → нейтральный `0`;
     - если `bal > 0` → `+B` зелёным (`GREEN`, информационный слой);
     - если `bal < 0` → `-B` **нейтральным** цветом терминала (чтобы красный `RED` по `INV-3` оставался строго зарезервированным за слоем светофора потолков).
   - Объединённый формат: `∆:C+N/<bal>` (разделитель `/`).

2. **Объединённый сегмент 7-дневного лимита `7d:Y%/X.X{d|h|m}`:**
   - Добавить 12-е поле JSON `week_reset`: извлекается через `jq -r '(.rate_limits?.seven_day?.resets_at? // null) | if type == "number" and isfinite and (isnan | not) and . > 0 then ((. - now) | if . < 0 then 0 else . end) else empty end' <<<"$input" 2>/dev/null`.
   - Добавить вспомогательную функцию `fmt_reset(remaining_seconds)` (`local val; val=$(LC_ALL=C awk -v s="$1" 'BEGIN { ... }') || return 0` с разделением объявления и присваивания для Bash 3.2):
     - при пустом или нечисловом входе завершается без вывода;
     - отрицательные значения зажимает в `0` (`0.0m`, без `-0.0m`), десятичная точка фиксирована через `LC_ALL=C`;
     - выбирает единицу с повышением разряда при граничном округлении: `>= 86400` → `%.1fd`; `3600 .. < 86400` → при `sprintf("%.1f", r/3600)+0 >= 24` повышается до `%.1fd`, иначе `%.1fh`; `< 3600` → при `sprintf("%.1f", r/60)+0 >= 60` повышается до `%.1fh`, иначе `%.1fm`;
     - защищает вывод от переполнения / `inf`: `if (out !~ /^[0-9]+[.][0-9][dhm]$/ || length(out) > 18) exit 1; print out`.
   - Объединение с `7d` в блоке `rl`:
     - если есть и процент `7d:Y%`, и время сброса `rt` → `${seg}/${rt}` (цвет светофора закрывается `${RESET}` до `/`, чтобы `/${rt}` оставался нейтральным по `INV-3`);
     - если процента `7d` нет, а время сброса `rt` есть → `7d:-/${rt}` (нейтральный);
     - если времени сброса нет или поле невалидно (`null`, строка, `NaN`, `Infinity`, `<= 0`, переполнение) → обычный `7d:Y%` (или пропуск при отсутствии обоих).

3. **Документация, превью и индекс:** обновить `docs/claude-example.svg` (под новый макет `∆:2+1/+35` и `7d:3%/2.4d`), секцию 2 `README.md` (`Claude Code (claude)`) и строку `IDX-2` в `contracts/AGENTS.md`.
- **Audit Stage A (`RULE-homogenization` + `RULE-audit-pass`, `f7bdd717-07b0-4ee8-9e43-afcffa768ce4`):** независимый аудит черновика `contracts/claude.md` выявил 4 объективные находки (1 High, 2 Medium, 1 Low): (1, High) в `GATE-1` смешаны отрицательный JSON `resets_at` (отбрасывается фильтром `. > 0`) и прошедший положительный `resets_at` (`0 < resets_at < now`, дающий `0.0m`); (2, Medium) в `GATE-1` прогон `LC_ALL=fr_FR.UTF-8` не был ограничен под `RISK-5` (целочисленным или пустым `used_percentage` в `rl_seg`); (3, Medium) прогон `не-объектного .rate_limits` в `GATE-1` не учитывал stderr полей 10–11 в `RISK-5`; (4, Low) в `QA-3` п. 2 нарушал `RULE-provenance` формулировкой «замена отдельного сегмента δ:+A/-D». Все 4 находки устранены правками `GATE-1`, `RISK-5` и `QA-3` в `contracts/claude.md`; повторная точечная верификация тем же аудитором подтвердила закрытие всех 4 находок (`0` остаточных дефектов).
- **Audit Stage B (`RULE-audit-pass`, `d3a00895-de5d-4c5f-9b6e-234c85a09b83`):** независимый аудит кода, превью `docs/claude-example.svg`, секции 2 `README.md` и `IDX-2` в `contracts/AGENTS.md` подтвердил 100% соответствие `claude/statusline.sh` контракту `contracts/claude.md` (`0` объективных дефектов, `bash -n` и `shellcheck -s bash` чисты, `./harness-check.sh check` — exit 0, `xmllint --noout` на `docs/claude-example.svg` чист, ссылки Gate 3 валидны).
- **GATE-1:** pass (`bash -n claude/statusline.sh` и `shellcheck -s bash claude/statusline.sh` — exit 0, 0 предупреждений; прогон 34 сценариев во временных git-репозиториях и `/tmp`: все 4 ветки `∆:C+N/<bal>` (`-` на чистом/untracked-only/binary-only дереве, `0` на равном балансе, `+B` зелёным, `-B` нейтральным без `RED`), не-`main` ветка, динамические `resets_at` и промоушен `m`/`h`/`d`, прошлое положительное `resets_at` и прямой `fmt_reset -5` → `0.0m`, `7d:-/X.X{d|h|m}` без `used_percentage`, точная ANSI-нейтральность `/2.4d` при красном `7d:3%`, пропуск `null`/`0`/`-10`/`NaN`/`"NaN"`/`1e999`/`1e308`, не-объектный `.rate_limits` (`exit 0`, без суффикса, допустимый `jq`-stderr полей 10–11 по `RISK-5`), `LC_ALL=fr_FR.UTF-8` по `RISK-5`, `NO_COLOR=1`, деградация на `""` и `"{}"` — все 34 pass, exit 0).
- **GATE-2:** pass (`./sync.sh push claude` → `pushed: claude -> /Users/alsiv/.claude/statusline.sh`, `./sync.sh status` → `in sync: qoder claude codex agy`, `.hooks/pre-push </dev/null` — exit 0).
- **GATE-3:** pass (Stage A `f7bdd717-07b0-4ee8-9e43-afcffa768ce4` и Stage B `d3a00895-de5d-4c5f-9b6e-234c85a09b83` закрыты с нулём остаточных объективных дефектов).

### EP-3 (status: implemented) — скрытие сегмента домашней ветки MAIN_BRANCH (main) в статус-лайне
touched: Map, Purpose, Specification, Acceptance gates (GATE-1), Risks (RISK-4), Q&A (QA-4)

Убрать вывод сегмента git-ветки, когда текущая ветка совпадает с `MAIN_BRANCH` (`STATUSLINE_MAIN_BRANCH`, по умолчанию `main`), чтобы экономить горизонтальное пространство и показывать ветку только как сигнал отклонения от основной ветки (согласованно с `agy`):

1. **Поведение git-блока (`[ -n "$branch" ]`):**
   - При `[ "$branch" != "$MAIN_BRANCH" ]` дописывать к `out` сегмент `  ${CYAN}${branch}${RESET}` (`38;5;45`), включая рабочие ветки, `master` (при дефолтном `MAIN_BRANCH=main`) и detached `HEAD`.
   - При `[ "$branch" = "$MAIN_BRANCH" ]` сегмент ветки не выводится (вместо прежнего нейтрального `$branch`).
   - Счётчик незакоммиченных изменений `∆:C+N/<bal>` продолжает выводиться всегда при `[ -n "$branch" ]` (в том числе на `MAIN_BRANCH` и при чистом дереве), сохраняя различимость между git-репозиторием на `main` и каталогом вне git.
2. **Уточнение `RISK-4`:** на полностью пустом stdin (`""`) внутри git-репозитория с коммитами `git -C ""` выводит `∆:C+N/<bal>`, а ветку — только если она отлична от `MAIN_BRANCH`.
3. **Документация и индекс:** обновить секцию 2 `README.md` (`Claude Code (claude)` — `Segments`, `Environment Variables`) и строку `IDX-2` в `contracts/AGENTS.md` (превью `docs/claude-example.svg` уже показывает ветку `feature/login` и правки не требует).
- **Audit Stage A (`RULE-homogenization` + `RULE-audit-pass`, `847489c8-3af5-4d01-ae9f-bd689815438c`):** независимый аудит черновика `contracts/claude.md` выявил 1 объективную находку `Medium` (класс `(c)`): в `RISK-4` утверждалось, что на unborn `HEAD` при пустом stdin строка пуста (`\n`), тогда как `git rev-parse --abbrev-ref HEAD 2>/dev/null` без `--verify` выводит в stdout буквальный `HEAD` до выхода `128`, давая `  ${CYAN}HEAD${RESET}  ∆:C+N/-` (пустой `\n` возникает только вне git-репозитория). Находка устранена в `RISK-4` (`contracts/claude.md`) без расширения кодового скоупа `EP-3`; повторная точечная верификация тем же аудитором подтвердила закрытие находки (`0` остаточных дефектов Low+).
- **Audit Stage B (`RULE-audit-pass`, `1722ae48-8ab4-4113-a0aa-c72c954b99c8`):** независимый аудит кода и документации подтвердил 100% соответствие `claude/statusline.sh`, `README.md` (§2), `docs/claude-example.svg` и `contracts/AGENTS.md` (`IDX-2`) контракту `contracts/claude.md` (`0` объективных дефектов; `bash -n claude/statusline.sh` и `shellcheck -s bash claude/statusline.sh` — exit 0; проверка 34 относительных ссылок/изображений и 13 якорей через CommonMark AST — pass; полные end-to-end прогоны с временными git-репозиториями и pre-push хук выполнены в основном контуре вне RO-песочницы).
- **GATE-1:** pass (построчная сверка `claude/statusline.sh` против `contracts/claude.md`; `bash -n claude/statusline.sh` и `shellcheck -s bash claude/statusline.sh` — exit 0; прогон 11 end-to-end сценариев во временном git-репозитории и вне git: unborn `HEAD` на пустом stdin `""` → `  \033[38;5;45mHEAD\033[0m  ∆:0+0/-` (подтверждение `RISK-4`); ветка `main` → сегмент ветки скрыт, `∆:0+0/-` следует сразу за `dir`; пустой stdin `""` на `main` → `  ∆:0+0/-`; `STATUSLINE_MAIN_BRANCH=master` на ветке `main` → `main` в `38;5;45m`, на ветке `master` → скрыта; ветка `feat/x` в `38;5;45m` и с `NO_COLOR=1`; detached `HEAD` → `HEAD` в `38;5;45m`; каталог вне git → ни ветки, ни `∆`; не-git `""` → `""` и `"{}"` → `"."` — 11/11 pass, exit 0, пустой stderr).
- **GATE-2:** pass (`./sync.sh push claude` → `pushed: claude -> /Users/alsiv/.claude/statusline.sh`, `./sync.sh status` → `in sync: qoder claude codex agy`, `bash -n claude/statusline.sh` — exit 0, `.hooks/pre-push </dev/null` — exit 0 с пустым stderr).
- **GATE-3:** pass (Stage A `847489c8-3af5-4d01-ae9f-bd689815438c` и Stage B `1722ae48-8ab4-4113-a0aa-c72c954b99c8` закрыты с нулём остаточных объективных дефектов).

## Chronicle {#chronicle}

CHANGE-2026-11-15-a — EP-1 (implemented): импорт `claude/statusline.sh` и `docs/claude-example.svg` из `~/dev/claude-code-status-line` (`e93beda`) в `~/dev/agent-statusline`, создание backfill-контракта `contracts/claude.md` и журнала `contracts/claude-journal.md`, добавление `IDX-2` в `contracts/AGENTS.md`, подключение `~/.claude/statusline.sh` и `.statusLine` в `~/.claude/settings.json` через `./sync.sh` (research: [../analysis/2026-11-15-multi-harness-statusline-research.md](../analysis/2026-11-15-multi-harness-statusline-research.md)). Все находки независимого аудита (`aeae0ef6` и `1d4ad14f`) устранены и верифицированы.

CHANGE-2026-11-22-a — EP-2 (implemented): в `claude/statusline.sh` и контракте `contracts/claude.md` git-счётчики объединены в `∆:C+N/<bal>` (`-`/`0`/`+B` зелёным/`-B` нейтральным без `RED`), добавлен суффикс обратного отсчёта 7-дневного лимита `7d:Y%/X.X{d|h|m}` (`7d:-/X.X{d|h|m}` при отсутствии `%`) из `.rate_limits.seven_day.resets_at` с защитой типов и переполнения, обновлены `docs/claude-example.svg`, `README.md` (§2) и `contracts/AGENTS.md` (`IDX-2`).

CHANGE-2026-12-02-a — EP-3 (implemented): в `claude/statusline.sh` и контракте `contracts/claude.md` скрыт вывод сегмента ветки при совпадении с `MAIN_BRANCH` (`STATUSLINE_MAIN_BRANCH`, по умолчанию `main`) при сохранении `∆:C+N/<bal>` для `[ -n "$branch" ]` и выделения не-`main` веток (`CYAN`, `38;5;45`), уточнён `RISK-4` для `unborn HEAD` и `MAIN_BRANCH`, обновлены `README.md` (§2) и `contracts/AGENTS.md` (`IDX-2`).
