# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 專案概述

這是一個高度客製化的 Neovim 配置，專門針對中文使用者和現代編輯體驗優化。配置使用單一 `init.lua` 檔案架構，透過 lazy.nvim 管理插件，包含豐富的快捷鍵映射和專業的 Markdown 編輯支援。

## 核心架構

### 檔案結構
- **單一配置檔案**：所有配置集中在 `init.lua` 中（約 1180 行）
- **插件管理**：使用 lazy.nvim 進行插件管理
- **模組化設計**：透過 autocmd 和函數組織不同功能模組
- **備份支援**：`backup/` 目錄存放配置備份

### 插件生態系統
```lua
-- 核心插件
- lazy.nvim (插件管理器)
- telescope.nvim (模糊搜尋)
- nvim-lspconfig + mason.nvim (LSP 支援)
- nvim-surround (環繞操作)
- tokyonight.nvim (主題)

-- Markdown 支援
- vim-markdown (語法支援)
- glow.nvim (終端預覽)
- markdown-preview.nvim (瀏覽器預覽)
- nvim-lint (markdownlint 整合)

-- 中文支援
- jieba.vim (中文按詞移動，#107)
- vim-repeat (讓 . 可重複 jieba 操作)
```

## 關鍵功能與快捷鍵

### 領導鍵（Leader Key）
```lua
vim.g.mapleader = " "  -- 空格鍵作為領導鍵
```

### 模式切換快捷鍵
```lua
-- 多種方式退出插入模式
'jj', 'jk', 'kj', 'kk' -> <Esc>

-- 智能 JKL 組合（支援插入模式和終端模式）
'JKL' -> 根據模式自動選擇退出方式
```

### Telescope 檔案操作
```lua
<leader>ff  -- 檔案搜尋（包含隱藏檔案）
<leader>fr  -- 最近開啟檔案
<leader>fg  -- 文字內容搜尋
<leader>fb  -- 緩衝區搜尋
<leader>fh  -- 幫助文檔搜尋
<leader>@   -- 當前檔案模糊搜尋
<leader>nf  -- 進階新檔案創建（NewFile 命令）
```

### 終端整合
```lua
<C-`>       -- VS Code 風格終端開關（在 tmux 外使用）
<leader>tt  -- tmux 相容終端切換（space tt，所有環境皆可用）
<leader>tm  -- 終端全螢幕 tab ↔ 底部 split 切換
<leader>cd  -- 同步 Neovim 工作目錄與終端目錄（CdVimDirHere）
```

#### `<leader>tt` 終端切換規則（#103 #104 #105）
| 情況 | 行為 |
|------|------|
| 目前 tab 沒有終端視窗 | 開啟終端（沿用既有的終端 buffer，沒有才新建） |
| 只有一欄（split 模式） | 開在整個 tab 最底部，全寬 |
| 有左右並排的多欄（replace 模式） | 目前視窗直接變成終端，佔滿整欄 |
| 終端已開在別欄 | 那個視窗還原後，終端搬到目前視窗 |
| 終端已開在同一欄或只有一欄 | 游標跳到終端（不搬移，避免 Claude Code 全畫面重繪） |
| 游標在終端（split 模式） | 關閉終端視窗（buffer 保留） |
| 游標在終端（replace 模式） | 切回原本的檔案，找不到就開空白 buffer |
| replace 模式按 `<leader>tm` | 原視窗先切回原檔，再另開 tab 顯示終端 |
| 從全螢幕 tab 按 `<leader>tm` 降回 | 依上面的版面規則開在底部或目前視窗 |

- 只搜尋**目前 tab** 的視窗，並排除浮動視窗；不會跳到其他 tab 的終端（#103）
- 模式記在視窗變數 `w:tt_mode`（`split`／`replace`），原檔記在 `w:tt_prev_buf`；沒有標記的終端視窗依 split 模式處理
- 高度 = 畫面行數 × 23%，夾在 8~20 行，並設 `winfixheight`，只用於 split 模式（#104）；`resize 23%` 的 `%` 無效，勿再使用
- 回歸測試：`env -u NVIM nvim --headless -c 'luafile scripts/test_tt.lua' -c 'cquit! 2'`
  （在 nvim `:terminal` 裡執行必須加 `env -u NVIM`，否則 nvim-unception 會報錯中斷）

### 視窗導航
```lua
<leader>h/j/k/l  -- 視窗間導航
<Tab>/<S-Tab>    -- 縮排/反縮排
```

### 系統剪貼簿操作
```lua
<leader>y    -- 複製選中內容到系統剪貼簿
<leader>yy   -- 複製整行到系統剪貼簿
<leader>yiw  -- 複製單詞到系統剪貼簿
<leader>w    -- 快速儲存檔案
```

### Git 進階操作
```lua
-- vim-fugitive 左右對照 diff
<leader>gd   -- 工作目錄 vs 暫存區（查看未 staged 變更）
<leader>gD   -- 工作目錄 vs HEAD（查看所有變更）
<leader>gS   -- 暫存區 vs HEAD（查看將要 commit 的變更）
<leader>gb   -- Git blame
<leader>gl   -- Git log
-- gitsigns 快捷鍵（注意：<leader>gd 被 fugitive 覆蓋）
<leader>gs   -- 暫存變更（gitsigns）
<leader>gr   -- 復原變更（gitsigns）
]c / [c      -- 導航變更（gitsigns）
```

### Markdown 專用功能
```lua
-- 快捷鍵（僅在 Markdown 檔案中生效）
<leader>mp  -- Glow 終端預覽
<leader>mb  -- 瀏覽器預覽開關
<leader>ms  -- 停止瀏覽器預覽
<leader>vc  -- 選取當前代碼塊內容

-- 自動功能
- 數字列表自動遞增（按 Enter 鍵）
- 2 空格縮排
- 軟換行與 linebreak
- markdownlint 自動檢查
```

#### 數字列表編號規則（#117，`lua/renumber.lua`）
- `<leader>rn` 重編游標所在列表（只處理該層）、`<leader>rN` 重編全文、Enter 自動接續；三者共用同一套範圍判斷
- 選取模式 `<leader>rn`（#118）：選取範圍每行加上編號，既有的 `3. `／`3) `／`- ` 會被換掉；
  空行後接續、標題後從 1 開始、各縮排層級各自編號
- 標題（任何層級）、同層或更外層的一般文字會結束列表；空行與縮排更深的內容不會
- 程式碼區塊的內容一律不改；編號最多 3 位數，避免把 `2026. ` 當成編號
- Enter 的縮排由 `autoindent` 補上，`handle_enter_key` 回傳值不可再加縮排（會變兩倍）
- 回歸測試（需載入完整設定，不可加 `--clean`）：
  `env -u NVIM nvim --headless -i NONE -c 'Lazy! load plenary.nvim' -c 'lua require("plenary.busted").run("test/renumber_spec.lua")'`

- Glow 預覽回歸測試（#113）：`env -u NVIM nvim --headless -c 'luafile scripts/test_glow.lua' -c 'cquit! 2'`
  （headless 下 glow 不上色，只驗證預覽內容有出現，不驗排版）

### nvim-surround 自訂映射
```lua
-- Markdown 環繞操作
ysiw + M  -- 粗體 **text**
ysiw + I  -- 斜體 *text*
ysiw + S  -- 刪除線 ~~text~~

-- 刪除/修改環繞
ds + M/I/S  -- 刪除對應標記
cs + 原標記 + 新標記  -- 修改標記
```

## 開發環境配置

### Node.js 環境
```lua
-- markdown-preview.nvim 使用特定 Node.js 版本
vim.g.mkdp_node_path = "/Users/bamboo/.nvm/versions/node/v20.16.0/bin/node"
```

### LSP 配置
```lua
-- Mason 管理的 LSP 伺服器
- ts_ls (TypeScript/JavaScript)
- html, cssls (Web 開發)
- jsonls (JSON)
- marksman (Markdown LSP，不自動啟動)
```

#### marksman 不自動啟動（#121）
- 大型筆記資料夾會讓它逾時崩潰，因此設 `autostart = false`
- 需要跳轉或查引用時執行 `:LspStart marksman`，用完執行 `:LspStop marksman`
- 啟動後，同專案的其他 md 會自動附加；大型資料夾仍可能崩潰
- 未啟動時，md 裡的 `gr` 是 Vim 原生的取代字元（`gr` + 任一鍵會改字，按 `u` 復原）

### Live Server 整合
```lua
-- 自訂命令
:LiveServer [port]     -- 啟動本地伺服器
:LiveServerStop        -- 停止伺服器
:LiveServerStatus      -- 檢查狀態

-- 快捷鍵
<leader>ls  -- 啟動 Live Server
<leader>lx  -- 停止 Live Server
```

## 中文支援優化

### 顯示設定
```lua
vim.opt.ambiwidth = "double"  -- 中文字符寬度處理
vim.opt.wrap = true           -- 自動換行
vim.opt.linebreak = true      -- 單詞邊界換行
vim.opt.showbreak = ""        -- 移除換行標記
```

### 終端設定
```lua
-- 終端回滾行數設定
scrollback = 10000  -- 1萬行歷史記錄
```

### 中文按詞移動（jieba.vim，#107）
- 採官方推薦設定：`jieba_vim_keymap = 1` 啟用全部預設映射（`w/b/e/ge`、`W/B/E/gE`、`iw/aw/iW/aW`、方向鍵、插入模式 `Ctrl-W`），不含預覽與實驗功能
- `jieba_vim_lazy = 1`：出現中文才載入詞典
- 安裝需要 dylib 與詞典：`Lazy! install` 在 headless 下不會執行 build，需另跑 `Lazy! build jieba.vim`
- **⚠️ 不要升級 lazy.nvim**：`Lazy! build` 曾順帶把 lazy.nvim 升級。build 後必查 `git diff lazy-lock.json`，
  若 lazy.nvim 版本有變，執行 `git checkout HEAD -- lazy-lock.json` 再 `Lazy! restore lazy.nvim` 對齊回鎖定版本
- 繁體詞典：`g:jieba_vim_user_dict` 會**取代**主詞典（不是補充），因此 build 時從固定 commit 下載
  jieba 官方繁體大詞典 `dict.txt.big`（約 8MB，不進 repo）到 `stdpath('data')/jieba/`，直接當成詞典使用；
  檔案不存在時退回預設詞典。下載邏輯在 `lua/jieba_dict.lua`（先存暫存檔、驗證是詞典格式才換上，失敗時沿用舊檔；有逾時）
- **第一次安裝後要重開 nvim**：詞典路徑在啟動時決定，build 當下才下載的詞典要重開後才生效
- **決策：不維護自訂補詞**（為減少維護）。曾實作「大詞典 + 自訂補詞合併」，但補詞只有 1 個、
  卻帶來合併、格式檢查與相關測試，已移除。斷錯的詞直接接受，不再逐一補救
- 已知限制：
  - 大詞典改善了「捷運」「滷肉飯」「儲存庫」；「設定檔」會被拆開、「信義區」斷成「信義|區看」（測試中以 XFAIL 標記）
  - 沒跑過 build 的機器沒有詞典，繁體詞測試會顯示 SKIP
  - `<leader>yiw` 等 noremap 映射仍使用原生 `iw`
  - nvim-surround 的 `ysiw` 需另開 `g:jieba_vim_experimental_opfunc` 才會依詞處理
- 回歸測試：`env -u NVIM nvim --headless -c 'luafile scripts/test_jieba.lua' -c 'cquit! 2'`

## 折疊與檔案類型設定

### 全域折疊
```lua
vim.opt.foldmethod = "indent"
vim.opt.foldlevelstart = 99  -- 預設展開所有折疊
-- 自動展開所有檔案的折疊
```

### 檔案類型特殊設定
```lua
-- JSON 檔案：縮排折疊，自動展開
-- TypeScript 檔案：縮排折疊，延遲展開
-- Markdown 檔案：專用編輯設定
```

## 主題與視覺設定

### Tokyo Night 主題配置
```lua
style = "night"
-- 禁用所有斜體樣式
comments/keywords/functions/variables = { italic = false }
```

### 註解高亮優化
```lua
-- Git commit 註解顏色增強
Comment/gitcommitComment = { fg = "#7a88cf", italic = false }
```

## 常用自訂命令

### 檔案操作
```
:NewFile     -- 進階檔案創建（Telescope 整合）
:CdVimDirHere -- 同步工作目錄
```

### Markdown 工具
```
:Glow                 -- 終端 Markdown 預覽  
:MarkdownPreviewToggle -- 瀏覽器預覽開關
:MarkdownPreviewStop   -- 停止瀏覽器預覽
:LintCheck            -- 手動執行 markdownlint
```

### Live Server 命令
```
:LiveServer [port]  -- 啟動本地伺服器
:LiveServerStop     -- 停止伺服器
:LiveServerStatus   -- 檢查運行狀態
```

## VSCode 整合

### 條件載入設定
```lua
if vim.g.vscode then
  -- VSCode 專用快捷鍵映射
  -- 折疊操作重新映射到 VSCode 命令
else
  -- 完整 Neovim 功能載入
end
```

## 效能最佳化

### Lazy Loading
- 大部分插件設為 lazy loading
- 按檔案類型載入對應插件
- Event-driven 插件載入策略

### 記憶體管理
- 自動清理不需要的緩衝區
- 合理的 scrollback 限制
- 折疊狀態記憶

## Claude Code (CCC) 整合與渲染

### 跑法（目前採用）
- **直接在 nvim `:terminal` 跑 `claude`**：須 **nvim 0.10.4（bob）** + CCC **`/tui default`**，
  否則渲染不完整（見下）。不需任何外掛。

> **曾評估、目前未採用**：coder/claudecode.nvim + mr55p-dev/claude-tmux.nvim（CCC 跑獨立 tmux pane +
> WebSocket diff view／send selection）。因直接 `:terminal` 已可正常跑而未納入 `init.lua`；
> 需要 IDE 整合時可自行裝（背景見 #85、#86）。

### 渲染／scrollback 故障排除（#86）
- **症狀**：CCC 在 nvim `:terminal` 內 (1) 畫面跑版錯位；(2) 往上捲舊對話只剩空白/殘片。
- **根因**：CCC 用 Ink 做**全畫面重繪**（cursor-up + erase-line）。
  (1) nvim **0.12** libvterm 的 DEC mode 2026（synchronized output）與 Ink 衝突 → 跑版；
  (2) CCC `/tui fullscreen`（alternate screen）+ erase-line 洗掉舊幀，
  而 nvim libvterm 不像 tmux 保護 scrollback → 舊內容消失。
- **解法**：nvim **0.10.4** + CCC **`/tui default`**（classic renderer，保留 scrollback），兩問題才同時解。
- **復原**：**勿在 CCC 內跑 `/tui fullscreen`**（會持久化到 `~/.claude/settings.json` 全域回歸）。
  若誤觸，跑 `bash scripts/set-claude-tui-default.sh` 一鍵把 `tui` 設回 `default`（只動這一個 key、其餘保留）。
- 環境面（bob 版本管理、`~/.zshrc` alias、`.tmux.conf` copy-mode）追蹤於 terminal-config repo。

## 故障排除

### 常見問題
1. **Live Server 無法啟動**：檢查 Node.js 環境和 nvm 設定
2. **Markdown 預覽失效**：確認 Node.js 路徑配置
3. **中文顯示異常**：檢查 `ambiwidth` 設定
4. **終端導航失效**：確認是否在終端模式中使用正確快捷鍵
5. **tmux 中 Ctrl+` 無法使用**：改用 `<leader>tt` (space tt) 終端切換

### 調試技巧
- 使用 `:checkhealth` 檢查插件狀態
- `:Lazy` 命令管理插件
- `:Mason` 檢查 LSP 安裝狀態

## 擴展指南

### 添加新插件
1. 在 lazy.nvim setup 中添加插件配置
2. 設定對應的快捷鍵映射
3. 考慮檔案類型特定載入

### 快捷鍵自訂
- 優先使用 `<leader>` 前綴避免衝突
- 為每個映射添加 `desc` 說明
- 考慮不同模式的映射需求

## 版本管理

### 重要檔案
- `init.lua` - 主配置檔案
- `lazy-lock.json` - 插件版本鎖定
- `backup/` - 配置備份目錄

### 🚨 插件安裝守則（lazy-lock.json 最小變動，接 #77/#81）
- **❌ 禁用 `Lazy! sync` / `Lazy! update`（全量）**：兩者會連帶升級所有插件，曾把
  `nvim-lspconfig`、`telescope` 升到不相容版本（#76），並讓 `nvim-lspconfig` 觸發
  deprecation 警告（#81，刻意留舊 API）。
- **✅ 新增插件**：寫進 `init.lua` → `Lazy! install`（只裝缺少的）→ 確認 `git diff lazy-lock.json`
  **僅新增該插件那幾行**，既有 pin 零變動。
- **✅ 對齊/還原鎖定**：`Lazy! restore`（依 lock 對齊磁碟，不升級）。
- **✅ 單一升級**：`Lazy! update <plugin>` 指名，不全量。
- **⚠️ 非預期變動立即復原**：`git checkout HEAD -- lazy-lock.json` 後重跑 install。
- **nvim-lspconfig 留舊版**：維持 `37cc31c`（舊 API），勿升級（#81）。

### 最新功能
- JKL 組合鍵智能模式切換
- Markdown 數字列表自動遞增
- 終端回滾行數優化
- TypeScript 專用折疊配置

## Git 工作流程規範

### Commit 和 PR 規範
- **禁止 Claude 署名**：絕對不要在 commit 訊息或 PR 中加入任何 Claude 相關的署名或標記
- **禁止內容**：避免包含 "Claude"、"Co-Authored-By: Claude"、"Generated with Claude Code"、"一起製作" 等字眼
- **原因**：保持開發歷史的專業性和真實性，所有貢獻都應歸屬於實際的開發者
- **正確做法**：使用純粹的技術描述和功能說明

### 開發行為規範
- **🚨 等待明確指示原則**：**CRITICAL - 除非用戶明確要求實作，否則只進行分析和建議**
- **禁止主動實作**：分析問題時不可主動開始編碼或修改檔案
- **正確流程**：分析 → 提供建議 → 等待用戶確認 → 實作
- **待命狀態**：完成分析後明確表示"待命"，等待進一步指示

### GitHub 操作規範
- **🔗 自有倉庫優先使用 gh CLI**：**所有自有倉庫的 Issue、PR、討論操作都優先使用 gh CLI**
- **完整評論檢視**：查看 Issue 時必須使用 `gh issue view [NUMBER] --comments` 確保看到所有留言
- **避免 HTTP 方式**：自有倉庫避免使用 WebFetch 或 HTTP 方式存取 GitHub 內容
- **僅例外情況**：非自有倉庫才考慮使用 HTTP 方式查看
- **Commit 連結格式**：commit hash 與其他符號之間必須有空格，確保 GitHub 能正確產生連結
  - ✅ 正確：`Commit: ba864a6` 或 `實作 commit: ba864a6`
  - ❌ 錯誤：`Commit:ba864a6` 或 `commit:ba864a6`（缺少空格）
- **🔒 公開 repo 匿名化原則**：本 repo 為公開。建立/編輯 issue、發 issue comment（ic）前，**必須匿名化**真實檔名、絕對路徑（含使用者名，如 `/Users/<user>/...`）、個人筆記資料夾名、搜尋關鍵字與筆記內容，改用泛用描述（如「某自動產生型超大 Markdown 檔」）。技術內容（行號、設定值、插件原始碼）可保留。session 內部仍可用真實名稱溝通，只有對外發布的文字需匿名。
- **🚨 編輯無法消除 issue 歷史**：已洩漏個資的 issue 用「編輯」不夠，GitHub 保留 edit history 仍可被檢視；必須**刪除後重開**乾淨版本。
- **🚨 gh 破壞性操作須先警示**：`gh issue delete`、`gh pr close`、`gh pr merge`、`gh release delete`、`gh secret` 等不可逆或高影響操作，**即使用戶已明確指示，執行前仍須先口頭警示一次再做**（刪除尤其不可逆）。
