-- Результат сжатия контекста (`/compact`) вместо сырого JSON.
--
-- Агент (Pi, Claude Code, Cursor, OpenCode) отвечает на `/compact` объектом
-- `{ summary, firstKeptEntryId, tokensBefore, estimatedTokensAfter, usage }`,
-- и Zeron печатает его в чате как обычный текст. Здесь этот ответ читается и
-- переписывается в короткую сводку: сколько было, сколько стало, сам текст
-- сводки.
--
--   compact_result.of(text)      результат сжатия из текста сообщения, или nil
--   compact_result.markdown(r)   его текст для чата (заголовок, окно, сводка)
--   compact_result.Card(words, key)  карточка в чате: свёрнутая выжимка,
--                                полная сводка по кнопке
--
-- Распознаётся только объект с `summary` и `tokensBefore`: обычный текст и
-- JSON другой формы остаются как есть.

local FoldButton = require("@self/fold_button")
local Markdown = require("@self/markdown")

local M = {}

-- Какие карточки раскрыты: по ключу сообщения. Свёрнутая карточка - первые
-- строки сводки, остальное по кнопке.
local OPEN = ui.state("compact_result_open", {} :: { [string]: boolean })

-- Сколько строк сводки видно, пока карточка свёрнута: обычно это
-- первый раздел, то есть сама суть.
local PREVIEW_LINES = 4

export type Result = {
	summary: string,
	tokens_before: number?,
	tokens_after: number?,
}

-- Сколько знаков в тексте: разбор JSON дорогой, а ответ сжатия всегда
-- начинается с `{` и заметно длиннее любого обычного сообщения.
local LEAST = 24

-- Тысячи через запятую: 150000 -> "150,000".
local function grouped(n: number): string
	local digits = string.format("%d", math.max(0, math.floor(n + 0.5)))
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	return (string.gsub(out, "^,", ""))
end

-- Короткий вид числа токенов: 150000 -> "150k", 950 -> "950".
local function short(n: number): string
	if n >= 1000000 then
		return string.format("%.1fM", n / 1000000)
	elseif n >= 1000 then
		return string.format("%dk", math.floor(n / 1000 + 0.5))
	end
	return string.format("%d", math.floor(n + 0.5))
end

local function number_field(t: any, key: string): number?
	local v = t[key]
	if type(v) == "number" then
		return v
	end
	-- (Иной раз приходит строкой.)
	if type(v) == "string" then
		return tonumber(v)
	end
	return nil
end

-- Последний разобранный текст и что из него вышло: reply строится на
-- каждом кадре, а разбор JSON не бесплатный.
local last_text: string? = nil
local last_result: Result? = nil
local last_done = false

-- Результат сжатия из текста сообщения, или nil.
function M.of(text: string?): Result?
	if last_done and text == last_text then
		return last_result
	end
	local result = M.parse(text)
	last_text, last_result, last_done = text, result, true
	return result
end

-- Разбор без кеша.
function M.parse(text: string?): Result?
	if not text or #text < LEAST then
		return nil
	end
	-- Быстрая проверка до разбора: JSON-объект с полями сжатия.
	if string.sub(text, 1, 1) ~= "{" then
		return nil
	end
	if not string.find(text, "summary", 1, true) or not string.find(text, "tokensBefore", 1, true) then
		return nil
	end
	local ok, decoded = pcall(ui.json.decode, text)
	if not ok or type(decoded) ~= "table" then
		return nil
	end
	local summary = decoded.summary
	if type(summary) ~= "string" or summary == "" then
		return nil
	end
	local before = number_field(decoded, "tokensBefore")
	if not before then
		return nil
	end
	return {
		summary = summary,
		tokens_before = before,
		tokens_after = number_field(decoded, "estimatedTokensAfter"),
	}
end

-- Текст результата для чата: заголовок, окно контекста, сводка.
function M.markdown(r: Result): string
	local out = { "**Context compacted**" }
	local before, after = r.tokens_before, r.tokens_after
	if before and after and before > 0 then
		local pct = math.floor((1 - after / before) * 100 + 0.5)
		table.insert(out, string.format("Context window: %s -> %s tokens (%d%% less)", short(before), short(after), pct))
	elseif before then
		table.insert(out, string.format("Context window: %s tokens before", short(before)))
	end
	table.insert(out, "")
	table.insert(out, r.summary)
	return table.concat(out, "\n")
end

-- То же число, но с разрядами: для подсказки курсором.
M.grouped = grouped

-- Короткая выжимка сводки: первый её раздел без заголовка разметки, до
-- `n` строк. Полный текст - по кнопке, она же и открывает карточку.
-- (Сводки агентов размечены заголовками "## Goal", "## Progress" и т.п.:
-- свёрнутая карточка показывает суть, а не оглавление.)
local function head(text: string, n: number): string
	local out, seen, started = {}, 0, false
	for line in string.gmatch(text .. "\n", "(.-)\n") do
		if string.match(line, "^%s*#") then
			if started then
				break
			end
			-- (Заголовок первого раздела: его имя не нужно, текст дальше.)
			continue
		end
		if string.match(line, "^%s*$") then
			if started and #out > 0 then
				break
			end
			continue
		end
		started = true
		table.insert(out, line)
		seen += 1
		if seen >= n then
			break
		end
	end
	return table.concat(out, "\n")
end

-- Карточка результата: заголовок, окно контекста, сводка (свёрнутая, пока
-- её не раскрыли).
-- (`words`: текст сообщения, читается при построении; `key`: чей это ответ.)
function M.Card(words: () -> string, key: string?): Node
	local r = M.of(words())
	if not r then
		-- (Не разобралось: что было, то и показываем.)
		return ui.text { words(), min_w = 0 }
	end
	local window = ""
	if r.tokens_before and r.tokens_after and r.tokens_before > 0 then
		window = string.format(
			"%s -> %s tokens (%d%% less)",
			short(r.tokens_before),
			short(r.tokens_after),
			math.floor((1 - r.tokens_after / r.tokens_before) * 100 + 0.5)
		)
	elseif r.tokens_before then
		window = string.format("%s tokens before", short(r.tokens_before))
	end
	local id = key or r.summary
	local function open(): boolean
		return OPEN:peek()[id] == true
	end
	local brief = head(r.summary, PREVIEW_LINES)
	-- (Сводка длиннее выжимки: есть что раскрывать.)
	local cut = brief ~= r.summary
	local function shown(): string
		return if open() then r.summary else brief
	end
	return ui.column {
		w_full = true,
		min_w = 0,
		gap = "$space.2",
		ui.text {
			"Context compacted",
			text_size = "$font.size.sm",
			weight = "$font.weight.medium",
			color = "$text.secondary",
		},
		ui.text {
			window,
			text_size = "$font.size.sm",
			color = "$text.tertiary",
			tabular = true,
		},
		ui.column {
			w_full = true,
			min_w = 0,
			pt = "$space.1",
			gap = "$space.2",
			Markdown { text = shown },
			if cut
				then FoldButton.FoldButton {
					label = function(): string
						return if open() then "Show less" else "Show the full summary"
					end,
					open = open,
					class = "compact-result-fold",
					on_click = function()
						local all = table.clone(OPEN:peek())
						all[id] = if open() then nil else true
						OPEN:set(all)
					end,
					place = { self = "start" },
				}
				else nil,
		},
	}
end

return M
