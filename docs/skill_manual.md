# EZ-Deploy Email 通知 Skill 操作手冊

用 Claude Code 或 VS Code 的 Codex，透過 `ez-deploy-email-notify` skill 設計 Email 通知網頁（公司網站、訂餐系統、預約、報名等），並自動檢查、發布 Email Template、測試 API。

## 整體流程

```text
① EZ-Deploy 取得 SITE_KEY、API_KEY
② 建立開發目錄，自己建立 .env.local
③ 從 Git 取得 skill 並安裝
④ 在開發目錄開啟 Claude Code / Codex，用 skill 設計網頁
⑤ skill 檢查、上傳 Email Template、測試 API
⑥ 你把網頁上傳到 EZ-Deploy，實際送出一次確認
```

## ① 取得 SITE_KEY 與 API_KEY

在 EZ-Deploy 後台「啟用 Email 服務」取得（步驟見 [Email 通知服務實戰指南](./technique_report_manual.md)）。

| 項目 | 格式 | 說明 |
| --- | --- | --- |
| `SITE_KEY` | `sk_pub_...` | 公開金鑰，會寫進前端網頁 |
| `API_KEY` | `api_key_...` | 私密金鑰，**只顯示一次**，請立刻保存。遺失需「重新產生金鑰」 |

API 主機不需要取得或設定：CLI 腳本基於安全固定使用 `https://ai-works.uniheart.com.tw/`，網頁則自動使用 `location.origin`。

## ② 取得專案並建立 `.env.local`

`template_manage.sh`（實戰指南第三、四步使用的驗證與上傳工具）現在只有一份，放在 `skills/ez-deploy-email-notify/scripts/template_manage.sh`，專案根目錄已不再有這個檔案（避免 symlink 在 Windows 上失效）。README 與實戰指南的指令已改成這個路徑。Skill 單獨安裝時不需要 clone 整個專案。

建立一個空的開發目錄：

```bash
mkdir my-email-site
cd my-email-site
```

（如果你想直接用 clone 下來的專案當開發目錄也可以：`git clone https://github.com/uniheart-tw/EZ-Deploy-demo.git my-email-site`。）

用編輯器自己建立 `.env.local`：

```bash
export SITE_KEY="sk_pub_xxxxxxx"
export API_KEY="api_key_xxxxxxx"
```

並加入 `.gitignore`：

```text
.env
.env.*
```

> **不要把金鑰貼到 AI 對話。** Skill 只會檢查 `.env.local` 內有沒有這三個變數名稱，不會印出內容。`API_KEY` 只由腳本從環境變數讀取。
>
> 需要注意：AI 工具在你的電腦上執行指令，技術上可以讀到專案內的檔案。如果你不放心，可以把 `.env.local` 放在專案之外，用 `source ~/secrets/ez-deploy.env` 載入，並請 skill 使用該路徑。

## ③ 安裝 Skill

Skill 在專案的 `skills/ez-deploy-email-notify/`。AI 工具要在特定位置才找得到它，有三種安裝方式。

> 下列安裝方式都需要先把本專案（含 `skills/`、`.claude-plugin/`、`.github/plugin/`、`plugin.json`）推送到 GitHub。**以下指令與介面我都沒有實際測試過**，是依各工具的官方文件與公開範例撰寫。如果實際畫面或指令不同，請以工具當下的說明為準。

### 方法 1：Marketplace（Claude Code、VS Code Copilot Chat）

Repo 內已有 marketplace 設定，名稱是 `uniheart-ez-deploy`，裡面有一個 plugin `ez-deploy-email-notify`。

**Claude Code**

```text
/plugin marketplace add uniheart-tw/EZ-Deploy-demo
/plugin install ez-deploy-email-notify@uniheart-ez-deploy
```

安裝後重新啟動或重新載入。Plugin 的 skill 會有 plugin 名稱當前綴，輸入 `/` 後找 `ez-deploy-email-notify`。

**VS Code Copilot Chat**（Plugin 功能目前是 Preview，組織可能用政策關閉）

加入 marketplace 只是讓你「看得到」這個 plugin，**還沒有安裝**。要分兩段做：

*第一段：加入 marketplace*

1. 開啟命令選擇區（macOS：`Cmd+Shift+P`，Windows：`Ctrl+Shift+P`），執行 `Chat: Open Customizations`，開啟「Agent Customizations」編輯器。
2. 左側選 **Browse**（就是你截圖的「Browse customizations」畫面）。
3. 點右上角的來源下拉選單（截圖中寫著「All Marketplaces」的那個），選 **Manage Marketplaces**（有些版本叫 **Configure Marketplaces**）。
4. 選 **Add Marketplace**，輸入 `uniheart-tw/EZ-Deploy-demo`（或完整網址 `https://github.com/uniheart-tw/EZ-Deploy-demo`），按 Enter。
5. 如果出現信任來源的提示，確認這是你信任的 repo 後同意。

*第二段：安裝 plugin*

1. 回到 **Browse**，點同一個來源下拉選單，選剛加入的 `uniheart-ez-deploy`。
2. 列表會出現 `ez-deploy-email-notify`，點進去選安裝（Install）。
3. 安裝後，在 Copilot Chat 輸入 `/`，應該能在清單看到這個 skill。看不到時，執行 `Developer: Reload Window`。

*也可以改用設定檔加入 marketplace（實驗性功能）*

在 VS Code 使用者設定檔（命令選擇區執行 `Preferences: Open User Settings (JSON)`）加入：

```json
"chat.plugins.marketplaces": ["uniheart-tw/EZ-Deploy-demo"]
```

這個設定項目標示為 Experimental，效果和上面第一段相同，同樣只是加入 marketplace，仍要做第二段才會安裝。

> 我先前寫的「Extensions 視圖搜尋 `@agentPlugins`」是依公開範例，VS Code 目前的官方文件主要介紹上面的 Agent Customizations 編輯器，所以改以它為準。畫面上的按鈕名稱可能因版本不同而有差異。

### 方法 2：用 GitHub 網址匯入（Kiro、Codex）

這兩個工具不使用 marketplace，直接指定 skill 資料夾的網址：

```text
https://github.com/uniheart-tw/EZ-Deploy-demo/tree/main/skills/ez-deploy-email-notify
```

- **Kiro**：側邊欄「Agent Steering & Skills」按 `+`，選 Import a skill，再選 GitHub，貼上網址。
- **Codex**：在對話中輸入 `$skill-installer install <上面的網址>`。

### 方法 3：手動複製資料夾

Skill 是本機資料夾，放在下列位置：

| 工具 | 使用者層級（所有專案） | 專案層級（只限該專案） |
| --- | --- | --- |
| Claude Code | `~/.claude/skills/ez-deploy-email-notify/` | `<專案>/.claude/skills/ez-deploy-email-notify/` |
| Codex | `~/.agents/skills/ez-deploy-email-notify/` | `<專案>/.agents/skills/ez-deploy-email-notify/` |
| Kiro | `~/.kiro/skills/ez-deploy-email-notify/` | `<專案>/.kiro/skills/ez-deploy-email-notify/` |

Windows 的 `~` 是 `C:\Users\<你的帳號>`。

先取得專案（`git clone` 到任意位置），再把 skill 資料夾複製過去：

```bash
mkdir -p ~/.claude/skills ~/.agents/skills ~/.kiro/skills
cp -R skills/ez-deploy-email-notify ~/.claude/skills/
cp -R skills/ez-deploy-email-notify ~/.agents/skills/
cp -R skills/ez-deploy-email-notify ~/.kiro/skills/
```

只用其中一個工具時，只複製那一份即可。

### 確認結構

```text
ez-deploy-email-notify/
├── SKILL.md
├── references/    api-errors.md
└── scripts/       template_manage.sh、check_template.sh、notify_test.sh
```

`SKILL.md` 必須直接在 `ez-deploy-email-notify/` 底下。

### 電腦需要的工具

`bash`、`curl`、`jq`。macOS 用 `brew install jq`。Windows 建議在 WSL 或 Git Bash 執行腳本。

## ④ 用 Skill 設計網頁

在**開發目錄**開啟 VS Code 與 Codex（或在該目錄執行 `claude`）。如果 skill 沒出現，重新載入 VS Code 視窗。

呼叫方式：

- Claude Code：`/ez-deploy-email-notify`
- Codex：`$ez-deploy-email-notify`

### 建議提示詞

```text
$ez-deploy-email-notify

請幫我做：
[用一般中文描述想要的系統]

寄信給店家的 Email：owner@example.com
測試信請寄到：me@example.com
```

範例：

```text
$ez-deploy-email-notify

請幫我做一個虛構品牌「麻X茶坊」的飲料店線上點餐系統。
顧客選擇飲料、甜度、冰量、加料與數量，加入購物車後填寫姓名、Email、手機與取餐方式。
送出前顯示訂單摘要，確認後寄出訂單確認信。風格清爽明亮，手機優先。
寄信給店家的 Email：owner@example.com
測試信請寄到：me@example.com
```

```text
$ez-deploy-email-notify

請幫我做一個公司官網的「聯絡我們」頁，包含公司介紹、服務項目與聯絡表單。
訪客送出表單後寄一封收到通知給訪客，同時副本給 sales@example.com。
測試信請寄到：me@example.com
```

撰寫建議：

- 用一般中文描述「訪客要看什麼、選什麼、填什麼」，不用提欄位或 API。
- 想指定檔名、Template ID 或信件主旨就直接寫，沒寫時 AI 自行決定。
- 店家收件信箱與測試收件信箱請在提示詞給出，否則 AI 會停下來問你。

## ⑤ Skill 會做什麼

| 步驟 | 動作 | 需要 |
| --- | --- | --- |
| 1 | 檢查 `jq`、`curl`、`.env.local` 的變數名稱 | `.env.local` |
| 2 | 產生 Web App 與 `templates/<id>.html`，`SITE_KEY` 從 `.env.local` 寫入 | |
| 3 | 執行 `check_template.sh` 靜態檢查 | 不需金鑰 |
| 4 | 建立 `.env.owner1`，用 `list` 驗證金鑰 | `API_KEY` |
| 5 | 上傳 Template，再用 `get` 確認內容一致 | `API_KEY` |
| 6 | 用 `notify_test.sh` 測試通知 API（**會實際寄信**） | `SITE_KEY`、`API_KEY` |
| 7 | 回報結果並提醒你上傳網頁 | |

會停下來問你的情況：

- 缺少 `.env.local` 或金鑰變數。
- 要覆蓋 EZ-Deploy 上同名的 Template。
- 要寄測試信（寄到你指定的地址）。
- 刪除 Template。

### 關於「測試」能證明什麼

| 驗證項目 | 結果的意義 |
| --- | --- |
| 靜態檢查通過 | 檔案符合規範，變數一致（啟發式比對） |
| `list` 成功 | `SITE_KEY`、`API_KEY` 可用 |
| 上傳成功且 `get` 內容一致 | Template 已發布 |
| `notify_test` 回 2xx | Template 與變數都正確，API 已寄出，請確認信箱收到信 |
| 網頁從 EZ-Deploy 網址送出成功 | 網頁本身（含 ALTCHA 人機驗證）正確 |

`notify_test.sh` 走 API 的**伺服器路徑**：帶 `API_KEY`（`X-Api-Key`），不需要 ALTCHA，也不檢查網頁的部署網址，所以網頁還沒上傳也能完整測試 Template 和寄信。

它測不到網頁本身。網頁在瀏覽器送出時要帶 ALTCHA 解答，這部分只能把網頁上傳後，從 EZ-Deploy 網址實際送出一次來驗證（第 ⑥ 節）。

### 網頁的 ALTCHA 人機驗證

瀏覽器呼叫寄信 API 時必須通過 ALTCHA。skill 產生的網頁會自動處理：

- 頁面載入後在背景向 `/api/email/challenge` 取題並解題，不需要使用者點選。一般手機不到 1 秒。
- 送出時把解答放進 `altcha` 欄位。每道題目只能用一次，送出後自動換新題。
- 取題失敗時（例如後端尚未啟用 ALTCHA）不帶解答照樣送出，由後端決定是否接受。

### 變數只能放純文字

後端會對所有變數值做 HTML escape。變數裡放 `<tr>`、`<td>` 這類 HTML，信中會直接顯示標籤文字。所以：

- 明細改用 `items_text` 這類純文字變數，一行一個品項。
- Template 用 `<div style="white-space:pre-line">{items_text}</div>` 保留換行。
- 每個變數最多 1000 字元，最多 30 個變數。

### 舊版後端：分享短網址與實際頁面網址

這一節只在後端還不支援伺服器路徑時需要（`notify_test` 回 `TENANT_MISMATCH`、`ORIGIN_NOT_ALLOWED` 或 `CAPTCHA_REQUIRED`）。這時要把已部署頁面的實際網址當成第 4 個參數，腳本會一併帶入 Origin 與 Referer。

EZ-Deploy「分享」產生的是短網址，例如 `https://ai-works.uniheart.com.tw/s/UHfTAZx`。這個網址只是分享外框頁，真正的網頁放在外框裡的 `<iframe id="contentFrame">` 中，網址形如：

```text
https://ai-works.uniheart.com.tw/uploads/org_dcb4b1ec/20261203091446-169744cb-test_order.html
```

舊版後端檢查的是 Referer 裡的 `/uploads/org_{org_id}/` 路徑，所以要用 **iframe 裡的實際網址**。直接給短網址，腳本會拒絕並提示改用實際網址。

取得實際網址的方法，擇一即可：

- **指令**：

  ```bash
  curl -sSL 'https://ai-works.uniheart.com.tw/s/UHfTAZx' \
    | grep -oE 'src="https?://[^"]*/uploads/org_[^"]*"' | head -1 | sed -E 's/^src="|"$//g'
  ```

- **瀏覽器**：開啟短網址，按 F12 開啟開發者工具，在 Elements 找到 `<iframe id="contentFrame" src="...">`，複製 `src` 的值。

你也可以直接把短網址給 skill，skill 會先用上面的指令取出實際網址。

> 一般使用者瀏覽或分享時照常用短網址即可，只有舊版後端的 CLI 測試需要實際網址。

### 寄測試信前的注意事項

- 測試成功會**真的寄信**。收件人請用你自己的信箱，不要用 `example.com` 等不存在的信箱，退信過多可能導致服務被暫停。
- Template 的 `owner_notify_emails` 也會收到副本。副本不是你本人時，skill 會先問你；可以改用暫時的 Template（副本設成你自己的信箱），測完刪除。

## ⑥ 上傳網頁並做最後確認

1. 登入 EZ-Deploy，上傳 skill 產生的 `.html`。
2. 從 EZ-Deploy 產生的網址開啟（不要用 `file://`）。
3. 實際填寫並送出一次，確認收到信件。

Web App 使用 `location.origin` 當 API 位址，所以必須在 EZ-Deploy 的網址上執行。

## 常見問題

**看不到 skill。**
確認資料夾位置與結構，重新載入 VS Code 視窗。Codex 在輸入框輸入 `$`，Claude Code 輸入 `/`。

**skill 說缺少 `.env.local`。**
依第 ② 節自己建立，並確認有 `SITE_KEY`、`API_KEY` 兩行。

**`list` 回 403。**
`SITE_KEY` 或 `API_KEY` 無效。到 EZ-Deploy 後台確認，必要時重新產生金鑰。

**連線失敗。**
網路無法連線到 `https://ai-works.uniheart.com.tw/`。

**`notify_test` 回 `TENANT_MISMATCH`、`ORIGIN_NOT_ALLOWED` 或 `CAPTCHA_REQUIRED`。**
後端還不支援伺服器路徑。暫時在第 4 個參數給已部署頁面的實際網址再試（見「舊版後端」一節）。

**網頁送出後顯示「人機驗證失敗或已過期」。**
ALTCHA 題目過期或已用過。再按一次送出，網頁會用新的題目重送。一直失敗時，確認頁面是從 EZ-Deploy 的 `https://` 網址開啟。

**信中出現 `<tr>`、`<td>` 等標籤文字，或出現 `{items_html}` 這類大括號文字。**
前者是變數裡放了 HTML：後端會 escape 變數，請改用純文字變數。後者是網頁送出的變數名稱和 Template 對不上，例如網頁已改用 `items_text`，但上傳的 Template 還是 `{items_html}`。重新上傳 Template，並確認網頁與 Template 是同一版。

**送出後顯示「尚未完成部署設定」。**
`CONFIG.SITE_KEY` 還是 placeholder，換成你的 `sk_pub_...`。

**送出後顯示 `NOT_FOUND`。**
Template 沒上傳成功，或 `CONFIG.TEMPLATE_ID` 與上傳的 ID 不一致。

**skill 更新後，已安裝的會自動同步嗎？**
大部分不會，要依安裝方式手動更新：

| 安裝方式 | 自動更新 | 手動更新 |
| --- | --- | --- |
| Claude Code（marketplace） | 預設關閉。可在 `/plugin` → Marketplaces → `uniheart-ez-deploy` 開啟自動更新 | `/plugin marketplace update uniheart-ez-deploy` |
| VS Code Copilot Chat | 開啟 `extensions.autoUpdate` 時會自動更新 | Agent Customizations → Plugins 按更新，或執行 `Chat: Update Plugins` |
| Kiro（GitHub 匯入） | 未確認，請當成不會 | 刪除後重新匯入 |
| Codex（`$skill-installer`） | 不會 | 重新執行安裝指令 |
| 手動複製 | 不會 | 重新執行第 ③ 節的複製，覆蓋舊資料夾 |

更新後重新開始一個新的對話，新版 skill 才會載入。

**怎麼確認目前裝的是哪一版？**

VS Code Copilot Chat 有兩份資料，要分開看：

| 位置 | 內容 |
| --- | --- |
| `~/.copilot/config.json` 的 `installedPlugins` | **Chat 實際使用的版本**：`version`、`installed_at`（UTC 時間） |
| `~/.copilot/installed-plugins/uniheart-ez-deploy/ez-deploy-email-notify/` | Chat 實際載入的 skill 檔案 |
| `~/Library/Caches/copilot/marketplaces/url+EZ-Deploy-demo-*/` | marketplace 目錄的 git clone，只用來比對有沒有新版 |

macOS 檢查指令：

```bash
# 1. 已安裝的版本與安裝時間
sed -n '/installedPlugins/,$p' ~/.copilot/config.json | grep -E '"(name|version|installed_at)"'

# 2. GitHub 上的最新版本
curl -sS https://raw.githubusercontent.com/uniheart-tw/EZ-Deploy-demo/main/plugin.json | grep version

# 3. 已安裝的 SKILL.md 修改時間
ls -l ~/.copilot/installed-plugins/uniheart-ez-deploy/ez-deploy-email-notify/skills/ez-deploy-email-notify/SKILL.md
```

第 1 項和第 2 項的 `version` 不同，代表還沒更新，執行 `Chat: Update Plugins`。執行後版本號還是沒變，就到 Agent Customizations → Plugins 解除安裝，再從 marketplace 重新安裝。

> 維護者注意：兩個工具都**只在版本號改變時**才更新已安裝的 plugin。
>
> - **Copilot**（根目錄 `plugin.json`）：每次發布都要改 `version`，否則已安裝的使用者會一直停在舊版，即使 marketplace 目錄已經更新。
>
>   版本號格式為 `年.月.日.當天第幾次釋出`（年取後兩位），例如：
>
>   | 釋出 | version |
>   | --- | --- |
>   | 2026-12-10 第 1 次 | `26.12.10.1` |
>   | 2026-12-10 第 2 次 | `26.12.10.2` |
>   | 2027-01-05 第 1 次 | `27.1.5.1` |
>
>   月、日**不要補零**（寫 `27.1.5.1`，不要寫 `27.01.05.1`），各段才能當成數字比大小，版本號也會一直遞增。
>   版本號只要和上一版不同，使用者執行更新就會拿到新版；`installed_at` 只記錄安裝時間，所以版本號本身就能看出是哪一天、第幾次釋出。
> - **Claude Code**（`.claude-plugin/plugin.json`）：刻意不寫 `version`，Claude Code 會改成跟著 commit 更新。如果之後加上 `version`，同樣每次發布都要提高。

## 安全提醒

- `API_KEY` 只放在 `.env.local`，不要貼進對話、提示詞或任何會部署的檔案。
- 前端只使用公開的 `SITE_KEY`。
- 上傳 Template 會覆蓋同名 Template，刪除不可逆，執行前請確認。
