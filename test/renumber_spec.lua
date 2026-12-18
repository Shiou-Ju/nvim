-- 用法（在 repo 根目錄）：
--   env -u NVIM nvim --headless -i NONE -c 'Lazy! load plenary.nvim' \
--     -c 'lua require("plenary.busted").run("test/renumber_spec.lua")'
--
-- 結束碼：0 全部通過、1 有項目失敗。需載入完整設定（不可加 --clean），按鍵測試才有映射可用。

local renumber = require('renumber')

local function set_lines(lines)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
end

local function get_lines()
  return vim.api.nvim_buf_get_lines(0, 0, -1, false)
end

-- 以 markdown buffer 載入內容、游標放到指定行，再送出真實按鍵
local function press(lines, row, keys)
  vim.bo.filetype = 'markdown'
  set_lines(lines)
  vim.api.nvim_win_set_cursor(0, { row, 0 })
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), 'mx', false)
  vim.wait(50) -- Enter 的重新編號是延遲執行
  return get_lines()
end

describe("數字列表重新編號", function()
  before_each(function()
    -- 為每個測試創建新的 buffer
    vim.cmd('enew!')
  end)

  -- 以下兩組用到真實按鍵，必須放在 Mock 測試之前，避免受 stub 影響
  describe("編號範圍 (#117)", function()
    it("<leader>rn 不影響相鄰的 h2、h3", function()
      local result = press({
        "## A", "3. a", "4. b", "", "### A-1", "1. c", "2. d", "", "## B", "1. e", "2. f",
      }, 2, "<Space>rn")
      assert.are.same({
        "## A", "1. a", "2. b", "", "### A-1", "1. c", "2. d", "", "## B", "1. e", "2. f",
      }, result)
    end)

    it("<leader>rn 遇到子項目仍處理整個列表，且不動子層編號", function()
      local result = press({
        "5. a", "6. b", "   - sub", "   4. nested", "", "   補充說明", "7. c", "9. d",
      }, 7, "<Space>rn")
      assert.are.same({
        "1. a", "2. b", "   - sub", "   4. nested", "", "   補充說明", "3. c", "4. d",
      }, result)
    end)

    it("Enter 不影響緊接在後、沒有空行的下一章節", function()
      local result = press({ "## A", "1. a", "## B", "1. x", "2. y" }, 2, "A<CR>new<Esc>")
      assert.are.same({ "## A", "1. a", "2. new", "## B", "1. x", "2. y" }, result)
    end)

    it("Enter 不影響同章節內被段落隔開的列表", function()
      local result = press({ "## A", "1. a", "", "para", "", "1. x", "2. y" }, 2, "A<CR>new<Esc>")
      assert.are.same({ "## A", "1. a", "2. new", "", "para", "", "1. x", "2. y" }, result)
    end)

    it("Enter 在縮排項目上維持相同縮排", function()
      local result = press({ "1. a", "   1. s", "   2. t", "2. b" }, 2, "A<CR>new<Esc>")
      assert.are.same({ "1. a", "   1. s", "   2. new", "   3. t", "2. b" }, result)
    end)

    it("Enter 在最後一個字元之前只正常換行", function()
      local result = press({ "1. abc", "2. d" }, 1, "A<Left><CR><Esc>")
      assert.are.same({ "1. ab", "c", "2. d" }, result)
    end)

    it("<leader>rN 不因子項目而中斷外層編號", function()
      local result = press({ "## A", "1. a", "   - sub", "2. b", "3. c" }, 1, "<Space>rN")
      assert.are.same({ "## A", "1. a", "   - sub", "2. b", "3. c" }, result)
    end)

    it("<leader>rN 不改程式碼區塊", function()
      local result = press({ "3. a", "4. b", "", "```", "5. keep", "# 9", "9. keep", "```" }, 1, "<Space>rN")
      assert.are.same({ "1. a", "2. b", "", "```", "5. keep", "# 9", "9. keep", "```" }, result)
    end)

    it("不把年份當成編號", function()
      local result = press({ "## A", "2026. 回顧", "", "## B", "5. x" }, 1, "<Space>rN")
      assert.are.same({ "## A", "2026. 回顧", "", "## B", "1. x" }, result)
    end)
  end)

  describe("選取範圍編號 (#118)", function()
    it("沒有編號的行加上編號，範圍外不動", function()
      local result = press({ "top", "a", "b", "c", "bottom" }, 2, "V2j<Space>rn")
      assert.are.same({ "top", "1. a", "2. b", "3. c", "bottom" }, result)
    end)

    it("由下往上選取結果相同，完成後離開選取模式", function()
      local result = press({ "a", "b", "c" }, 3, "Vk<Space>rn")
      assert.are.same({ "a", "1. b", "2. c" }, result)
      assert.are.equal("n", vim.fn.mode())
    end)

    it("已有編號與項目符號會換成新編號，勾選框保留", function()
      local result = press({ "3. a", "7) b", "- c", "* d", "+ e", "- [ ] f", "g" }, 1, "VG<Space>rn")
      assert.are.same({ "1. a", "2. b", "3. c", "4. d", "5. e", "6. [ ] f", "7. g" }, result)
    end)

    it("空行後接續編號，標題後從 1 開始", function()
      local result = press({ "a", "", "b", "### H", "c", "d" }, 1, "VG<Space>rn")
      assert.are.same({ "1. a", "", "2. b", "### H", "1. c", "2. d" }, result)
    end)

    it("各縮排層級各自編號", function()
      local result = press({ "a", "   x", "   y", "b", "   z" }, 1, "VG<Space>rn")
      assert.are.same({ "1. a", "   1. x", "   2. y", "2. b", "   1. z" }, result)
    end)

    it("不改程式碼區塊，之後接續編號", function()
      local result = press({ "a", "```", "5. keep", "```", "b" }, 1, "VG<Space>rn")
      assert.are.same({ "1. a", "```", "5. keep", "```", "2. b" }, result)
    end)

    it("年份、小數與粗體開頭視為內文", function()
      local result = press({ "2026. 回顧", "3.14 圓周率", "**粗體** 說明" }, 1, "VG<Space>rn")
      assert.are.same({ "1. 2026. 回顧", "2. 3.14 圓周率", "3. **粗體** 說明" }, result)
    end)

    it("重複執行結果不變", function()
      local once = press({ "a", "   - x", "", "b" }, 1, "VG<Space>rn")
      local twice = press(once, 1, "VG<Space>rn")
      assert.are.same({ "1. a", "   1. x", "", "2. b" }, once)
      assert.are.same(once, twice)
    end)

    it("按一次 u 全部復原", function()
      local original = { "a", "b", "- c" }
      -- 先設定內容並切斷 undo 區塊，避免 u 連同載入內容一起復原
      press(original, 1, "<Esc>")
      vim.cmd('let &undolevels = &undolevels')
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("ggVG<Space>rn", true, false, true), 'mx', false)
      assert.are.same({ "1. a", "2. b", "3. c" }, get_lines())
      vim.cmd('normal! u')
      assert.are.same(original, get_lines())
    end)
  end)

  describe("renumber_all_sections", function()
    it("應該為每個章節獨立重新編號", function()
      local input = {
        "# 日記",
        "## 教學",
        "5. tommy 16.01",
        "6. anna 17.02",
        "7. john 18.03",
        "",
        "## PM",
        "8. 聯繫 13.38",
        "9. 會議 14.00",
        "",
        "## 開發",
        "3. dev 12.45",
        "4. test 19.09"
      }

      vim.api.nvim_buf_set_lines(0, 0, -1, false, input)
      renumber.renumber_all_sections()

      local result = vim.api.nvim_buf_get_lines(0, 0, -1, false)

      -- 檢查教學章節從 1 開始
      assert.are.equal("1. tommy 16.01", result[3])
      assert.are.equal("2. anna 17.02", result[4])
      assert.are.equal("3. john 18.03", result[5])

      -- 檢查 PM 章節從 1 開始
      assert.are.equal("1. 聯繫 13.38", result[8])
      assert.are.equal("2. 會議 14.00", result[9])

      -- 檢查開發章節從 1 開始
      assert.are.equal("1. dev 12.45", result[12])
      assert.are.equal("2. test 19.09", result[13])
    end)

    it("應該處理嵌套列表", function()
      local input = {
        "## 主要任務",
        "5. 任務一",
        "  3. 子任務 A",
        "  4. 子任務 B",
        "6. 任務二",
        "  8. 子任務 C"
      }

      vim.api.nvim_buf_set_lines(0, 0, -1, false, input)
      renumber.renumber_all_sections()

      local result = vim.api.nvim_buf_get_lines(0, 0, -1, false)

      -- 主列表重新編號
      assert.are.equal("1. 任務一", result[2])
      assert.are.equal("2. 任務二", result[5])

      -- 子列表重新編號
      assert.are.equal("  1. 子任務 A", result[3])
      assert.are.equal("  2. 子任務 B", result[4])
      assert.are.equal("  1. 子任務 C", result[6])
    end)

    it("應該忽略非列表內容", function()
      local input = {
        "## 章節",
        "這是一般段落",
        "3. 列表項目一",
        "4. 列表項目二",
        "這是另一個段落",
        "7. 新列表開始",
        "8. 新列表項目"
      }

      vim.api.nvim_buf_set_lines(0, 0, -1, false, input)
      renumber.renumber_all_sections()

      local result = vim.api.nvim_buf_get_lines(0, 0, -1, false)

      -- 第一個列表
      assert.are.equal("1. 列表項目一", result[3])
      assert.are.equal("2. 列表項目二", result[4])

      -- 第二個列表
      assert.are.equal("1. 新列表開始", result[6])
      assert.are.equal("2. 新列表項目", result[7])

      -- 非列表內容保持不變
      assert.are.equal("這是一般段落", result[2])
      assert.are.equal("這是另一個段落", result[5])
    end)
  end)

  describe("renumber_entire_list", function()
    it("應該重新編號當前章節的列表", function()
      local input = {
        "## 測試章節",
        "5. 第一項",
        "6. 第二項",
        "7. 第三項"
      }

      vim.api.nvim_buf_set_lines(0, 0, -1, false, input)
      -- 將游標設置在第二行（第一個列表項）
      vim.api.nvim_win_set_cursor(0, {2, 0})

      renumber.renumber_entire_list()

      local result = vim.api.nvim_buf_get_lines(0, 0, -1, false)

      assert.are.equal("1. 第一項", result[2])
      assert.are.equal("2. 第二項", result[3])
      assert.are.equal("3. 第三項", result[4])
    end)
  end)

  describe("Enter 鍵處理函數測試 (Mock)", function()
    local mock = require('luassert.mock')
    local stub = require('luassert.stub')

    it("應該在列表項末尾生成新項目", function()
      -- Mock vim.api 函數
      local api_mock = mock(vim.api, true)
      local defer_stub = stub(vim, 'defer_fn')

      -- 模擬 get_lines，解決 nil 錯誤
      stub(vim.api, 'nvim_buf_get_lines').returns({"1. 第一項", "2. 第二項"})

      -- 設置模擬返回值 - "2. 第二項" 長度為 12 (UTF-8)
      api_mock.nvim_get_current_line.returns("2. 第二項")
      api_mock.nvim_win_get_cursor.returns({2, 12})  -- 插入模式行尾 = 字串長度

      -- 執行函數
      local result = renumber.handle_enter_key()

      -- 驗證結果
      assert.are.equal("<CR>3. ", result)

      -- 驗證延遲函數被調用
      assert.stub(defer_stub).was.called()

      -- 清理
      mock.revert(api_mock)
      defer_stub:revert()
    end)

    it("應該在空列表項時退出列表模式", function()
      local api_mock = mock(vim.api, true)

      -- 空內容列表項
      api_mock.nvim_get_current_line.returns("2. ")
      api_mock.nvim_win_get_cursor.returns({2, 3})  -- 游標在行末

      local result = renumber.handle_enter_key()

      -- 應該返回正常換行
      assert.are.equal("<CR>", result)

      mock.revert(api_mock)
    end)

    it("應該在非列表行時正常換行", function()
      local api_mock = mock(vim.api, true)

      -- 非列表行
      api_mock.nvim_get_current_line.returns("這是普通段落")
      api_mock.nvim_win_get_cursor.returns({1, 10})

      local result = renumber.handle_enter_key()

      -- 應該返回正常換行
      assert.are.equal("<CR>", result)

      mock.revert(api_mock)
    end)

    it("應該在游標不在行末時正常換行", function()
      local api_mock = mock(vim.api, true)

      -- 列表項但游標不在末尾
      api_mock.nvim_get_current_line.returns("1. 這是一個列表項目")
      api_mock.nvim_win_get_cursor.returns({1, 5})  -- 游標在中間

      local result = renumber.handle_enter_key()

      -- 應該返回正常換行
      assert.are.equal("<CR>", result)

      mock.revert(api_mock)
    end)

    it("應該處理嵌套列表", function()
      local api_mock = mock(vim.api, true)
      local defer_stub = stub(vim, 'defer_fn')

      -- 模擬 get_lines
      stub(vim.api, 'nvim_buf_get_lines').returns({"1. 主項目", "  1. 子項目"})

      -- 嵌套列表項 "  1. 子項目" 長度為 14 (UTF-8)
      api_mock.nvim_get_current_line.returns("  1. 子項目")
      api_mock.nvim_win_get_cursor.returns({2, 14})  -- 插入模式行尾 = 字串長度

      local result = renumber.handle_enter_key()

      -- 縮排由 autoindent 補上，回傳值不含縮排
      assert.are.equal("<CR>2. ", result)

      -- 驗證延遲函數被調用
      assert.stub(defer_stub).was.called()

      mock.revert(api_mock)
      defer_stub:revert()
    end)

    it("應該正確處理不同縮排層級", function()
      local api_mock = mock(vim.api, true)
      local defer_stub = stub(vim, 'defer_fn')

      -- 深度嵌套列表 "    3. 深度嵌套項目" 長度為 25 (UTF-8)
      api_mock.nvim_get_current_line.returns("    3. 深度嵌套項目")
      api_mock.nvim_win_get_cursor.returns({3, 25})  -- 插入模式行尾 = 字串長度

      local result = renumber.handle_enter_key()

      -- 縮排由 autoindent 補上，回傳值不含縮排
      assert.are.equal("<CR>4. ", result)

      mock.revert(api_mock)
      defer_stub:revert()
    end)

    it("在新章節的列表項後按 Enter 應從該章節繼續編號", function()
      -- Arrange
      local api_mock = mock(vim.api, true)
      local defer_stub = stub(vim, 'defer_fn')

      local input = {
        "## Section A",
        "1. A1",
        "2. A2",
        "",
        "## Section B",
        "1. B1", -- 游標在此行末尾
      }

      -- 模擬 handle_enter_key 內部會讀取整個 buffer
      api_mock.nvim_buf_get_lines.returns(input)
      -- 模擬當前行
      api_mock.nvim_get_current_line.returns("1. B1")
      -- 模擬游標位置 (第6行, "1. B1" 的結尾)
      api_mock.nvim_win_get_cursor.returns({6, 5})

      -- Act
      local result = renumber.handle_enter_key()

      -- Assert
      -- 預期結果應該是 "2. "，而不是繼承 Section A 的 "3. "
      assert.are.equal("<CR>2. ", result)
      assert.stub(defer_stub).was.called()

      -- Clean up
      mock.revert(api_mock)
      defer_stub:revert()
    end)

    it("跨章節 Enter 不影響其他章節", function()
      -- Arrange
      local input = {
        "## Section A",
        "1. Item A1",
        "2. Item A2",
        "",
        "## Section B",
        "1. Item B1",
        "2. Item B2",
        "",
        "## Section C",
        "1. Item C1",
        "2. Item C2",
      }

      vim.api.nvim_buf_set_lines(0, 0, -1, false, input)

      -- Manually insert a line after "2. Item A2" (line 3) with a placeholder number
      vim.api.nvim_buf_set_lines(0, 3, 3, false, {"3. New Item A"})

      -- Now, simulate the deferred call to renumber_list_from_insertion
      -- The insertion_line would be 4 (the new line's position), and indent is ""
      renumber.renumber_list_from_insertion(4, "")

      local result = vim.api.nvim_buf_get_lines(0, 0, -1, false)

      -- Assert Section A is renumbered correctly
      assert.are.equal("1. Item A1", result[2])
      assert.are.equal("2. Item A2", result[3])
      assert.are.equal("3. New Item A", result[4])

      -- Assert Section B remains unchanged
      assert.are.equal("## Section B", result[6]) -- Section B heading is now at line 6
      assert.are.equal("1. Item B1", result[7])
      assert.are.equal("2. Item B2", result[8])

      -- Assert Section C remains unchanged
      assert.are.equal("## Section C", result[10]) -- Section C heading is now at line 10
      assert.are.equal("1. Item C1", result[11])
      assert.are.equal("2. Item C2", result[12])
    end)
  end)

  describe("renumber_list_from_insertion", function()
    it("應該重新編號插入點後的列表項", function()
      local input = {
        "1. 第一項",
        "2. 第二項",
        "3. [新插入]",
        "3. 第三項",
        "4. 第四項"
      }

      vim.api.nvim_buf_set_lines(0, 0, -1, false, input)

      -- 從第4行（第三項）開始重新編號
      renumber.renumber_list_from_insertion(4, "")

      local result = vim.api.nvim_buf_get_lines(0, 0, -1, false)

      -- 前面不變
      assert.are.equal("1. 第一項", result[1])
      assert.are.equal("2. 第二項", result[2])
      assert.are.equal("3. [新插入]", result[3])

      -- 插入點後重新編號
      assert.are.equal("4. 第三項", result[4])
      assert.are.equal("5. 第四項", result[5])
    end)

    it("應該處理縮排列表的插入", function()
      local input = {
        "1. 主項目",
        "  1. 子項目一",
        "  2. [新插入]",
        "  2. 子項目二",
        "  3. 子項目三"
      }

      vim.api.nvim_buf_set_lines(0, 0, -1, false, input)

      -- 從第4行開始重新編號子列表
      renumber.renumber_list_from_insertion(4, "  ")

      local result = vim.api.nvim_buf_get_lines(0, 0, -1, false)

      -- 主列表不變
      assert.are.equal("1. 主項目", result[1])

      -- 子列表前面不變
      assert.are.equal("  1. 子項目一", result[2])
      assert.are.equal("  2. [新插入]", result[3])

      -- 插入點後的子列表重新編號
      assert.are.equal("  3. 子項目二", result[4])
      assert.are.equal("  4. 子項目三", result[5])
    end)

    it("應該處理跨章節插入時避免跨章節編號累加", function()
      local input = {
        "## 教學",
        "1. 第一項",
        "2. 第二項",
        "",
        "## PM",
        "3. [新插入的項目]",  -- 這個編號 3 是錯誤的，應該是 1
        "4. 後續項目"
      }

      vim.api.nvim_buf_set_lines(0, 0, -1, false, input)

      -- 模擬在 PM 章節第一行按 Enter 後的重新編號 (第7行開始)
      renumber.renumber_list_from_insertion(7, "")

      local result = vim.api.nvim_buf_get_lines(0, 0, -1, false)

      -- 教學章節保持不變
      assert.are.equal("1. 第一項", result[2])
      assert.are.equal("2. 第二項", result[3])

      -- PM 章節的插入項目保持原狀
      assert.are.equal("3. [新插入的項目]", result[6])
      -- 後續項目應該接續編號，而不是跨章節累計
      assert.are.equal("4. 後續項目", result[7])
    end)

    it("應該在新章節中正確計算起始編號", function()
      local input = {
        "## 教學",
        "1. 第一項",
        "2. 第二項",
        "",
        "## PM",
        "1. 第一個 PM 項目"  -- 使用者已手動建立第一個項目
      }

      vim.api.nvim_buf_set_lines(0, 0, -1, false, input)

      -- 模擬在 PM 章節 "1. 第一個 PM 項目" 後按 Enter
      -- Enter 鍵會插入新行，然後調用重新編號
      vim.api.nvim_buf_set_lines(0, 6, 6, false, {"2. [新產生的項目]"})

      -- 重新編號從新插入行的下一行開始 (第8行，但現在沒有內容)
      renumber.renumber_list_from_insertion(8, "")

      local result = vim.api.nvim_buf_get_lines(0, 0, -1, false)

      -- 教學章節保持不變
      assert.are.equal("1. 第一項", result[2])
      assert.are.equal("2. 第二項", result[3])

      -- PM 章節應該正確編號
      assert.are.equal("1. 第一個 PM 項目", result[6])
      assert.are.equal("2. [新產生的項目]", result[7])
    end)
  end)
end)