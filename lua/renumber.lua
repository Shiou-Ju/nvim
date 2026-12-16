-- Markdown 數字列表編號（#117 #118）
--
-- 所有功能共用 classify() 與 ends_list() 判斷列表範圍：
--   - 任何層級的標題都會結束列表；空行不會
--   - 縮排更深的內容（子項目、補充說明、程式碼區塊）屬於上一項，不會結束列表
--   - 同層或更外層的一般文字、程式碼區塊會結束列表
--   - 程式碼區塊的內容一律不改
local M = {}

-- 編號最多 3 位數，避免把「2026. 」這類內文當成編號
local NUMBER = "%d%d?%d?"
local ITEM_PATTERN = "^(%s*)(" .. NUMBER .. ")%.%s+(.*)"

local function width_of(line)
  local indent = line:match("^%s*"):gsub("\t", "    ")
  return #indent
end

-- 逐行分類。kind：blank / heading / code / item / text
-- 程式碼區塊（含頭尾的圍欄）的 width 一律取圍欄本身的縮排
local function classify(lines)
  local entries = {}
  local fence = nil

  for i, line in ipairs(lines) do
    local marker, rest = line:match("^%s*(```+)(.*)$")
    if not marker then
      marker, rest = line:match("^%s*(~~~+)(.*)$")
    end

    if fence then
      entries[i] = { kind = "code", width = fence.width }
      if marker and marker:sub(1, 1) == fence.char and #marker >= fence.len and rest:match("^%s*$") then
        fence = nil
      end
    elseif marker and not (marker:sub(1, 1) == "`" and rest:find("`", 1, true)) then
      fence = { char = marker:sub(1, 1), len = #marker, width = width_of(line) }
      entries[i] = { kind = "code", width = fence.width }
    elseif line:match("^%s*$") then
      entries[i] = { kind = "blank", width = 0 }
    elseif line:match("^#+%s") then
      entries[i] = { kind = "heading", width = 0 }
    else
      local indent, num, content = line:match(ITEM_PATTERN)
      if indent then
        entries[i] = { kind = "item", width = width_of(line), indent = indent, num = num, content = content }
      else
        entries[i] = { kind = "text", width = width_of(line) }
      end
    end
  end

  return entries
end

-- 這一行是否會結束縮排為 width 的列表
local function ends_list(entry, width)
  if entry.kind == "blank" then return false end
  if entry.kind == "heading" then return true end
  if entry.kind == "item" then return entry.width < width end
  return entry.width <= width
end

local function is_sibling(entry, width)
  return entry.kind == "item" and entry.width == width
end

local function read_buffer()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  return lines, classify(lines)
end

local function write_line(lines, row, new_line)
  if lines[row] ~= new_line then
    vim.api.nvim_buf_set_lines(0, row - 1, row, false, { new_line })
  end
end

local function write_item(lines, row, entry, number)
  write_line(lines, row, entry.indent .. number .. ". " .. entry.content)
end

-- 從 first 往下替同層項目編號，直到列表結束
local function renumber_down(lines, entries, first, width, number)
  for i = first, #entries do
    local entry = entries[i]
    if ends_list(entry, width) then break end
    if is_sibling(entry, width) then
      write_item(lines, i, entry, number)
      number = number + 1
    end
  end
end

-- 各縮排層級各自計數；回到外層時，內層重新從 1 開始
local function new_counter()
  local counts = {}
  return {
    reset = function() counts = {} end,
    -- 結束縮排大於等於 width 的列表
    close = function(width)
      for key in pairs(counts) do
        if key >= width then counts[key] = nil end
      end
    end,
    next = function(width)
      for key in pairs(counts) do
        if key > width then counts[key] = nil end
      end
      counts[width] = (counts[width] or 0) + 1
      return counts[width]
    end,
  }
end

-- 重新編號游標所在的列表（只處理游標那一層）
M.renumber_entire_list = function()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local lines, entries = read_buffer()
  local current = entries[row]

  if not current or current.kind ~= "item" then
    vim.notify("游標不在數字列表項上", vim.log.levels.WARN)
    return
  end

  local first = row
  for i = row - 1, 1, -1 do
    if ends_list(entries[i], current.width) then break end
    if is_sibling(entries[i], current.width) then first = i end
  end

  renumber_down(lines, entries, first, current.width, 1)
end

-- 從 insertion_line 開始，接續上方同層項目的編號（Enter 鍵自動編號用）
M.renumber_list_from_insertion = function(insertion_line, indent)
  local lines, entries = read_buffer()
  local width = width_of(indent)

  local number = 1
  for i = math.min(insertion_line - 1, #entries), 1, -1 do
    if ends_list(entries[i], width) then break end
    if is_sibling(entries[i], width) then
      number = tonumber(entries[i].num) + 1
      break
    end
  end

  renumber_down(lines, entries, insertion_line, width, number)
end

-- 重新編號全文的所有列表（支援嵌套列表）
M.renumber_all_sections = function()
  local lines, entries = read_buffer()
  local counter = new_counter()

  for i, entry in ipairs(entries) do
    if entry.kind == "heading" then
      counter.reset()
    elseif entry.kind == "item" then
      write_item(lines, i, entry, counter.next(entry.width))
    elseif entry.kind ~= "blank" then
      counter.close(entry.width)
    end
  end
end

-- 去掉行首既有的編號（3. / 3)）或項目符號（- * +）
local function strip_marker(text)
  for _, pattern in ipairs({ "^" .. NUMBER .. "[.)]%s+", "^[-*+]%s+" }) do
    local rest, count = text:gsub(pattern, "", 1)
    if count > 0 then return rest end
  end
  return text
end

-- 替 first 到 last 的每一行加上編號；空行、標題、程式碼區塊不加
M.number_range = function(first, last)
  -- 從檔案開頭分類，選取範圍落在程式碼區塊內才判斷得出來
  local lines, entries = read_buffer()
  local counter = new_counter()

  for i = first, math.min(last, #lines) do
    local entry = entries[i]
    if entry.kind == "heading" then
      counter.reset()
    elseif entry.kind == "item" or entry.kind == "text" then
      local indent, text = lines[i]:match("^(%s*)(.*)$")
      write_line(lines, i, indent .. counter.next(entry.width) .. ". " .. strip_marker(text))
    end
  end
end

-- 選取模式映射用：編號後離開選取模式
M.number_selection = function()
  local from, to = vim.fn.line('v'), vim.fn.line('.')
  vim.cmd('normal! \27')
  M.number_range(math.min(from, to), math.max(from, to))
end

-- Enter 鍵處理函數（expr 映射用）
M.handle_enter_key = function()
  local line = vim.api.nvim_get_current_line()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))

  -- 只在數字列表項末尾接續；內容為空時正常換行
  local indent, num, content = line:match(ITEM_PATTERN)
  if not indent or content == "" or col < #line then
    return "<CR>"
  end

  -- 新行插入後才重新編號：row + 1 是新項目，從它的下一行開始
  vim.defer_fn(function()
    M.renumber_list_from_insertion(row + 2, indent)
  end, 10)

  -- 縮排由 autoindent 補上，這裡不可重複加
  return "<CR>" .. (tonumber(num) + 1) .. ". "
end

return M
