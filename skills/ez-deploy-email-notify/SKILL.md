---
name: ez-deploy-email-notify
description: 為網站加上 EZ-Deploy Email 通知功能（訂單確認、預約、報名、詢價、公司網站表單等）。設計單檔 Web App 與 Email Template，檢查並上傳 Template 到 EZ-Deploy，測試通知 API，最後提醒使用者上傳網頁。當使用者提到「寄確認信」「Email 通知」「EZ-Deploy」或要管理 Email Template 時使用。
---

# EZ-Deploy Email 通知

設計「單檔 Web App + Email Template」，Web App 確認送出後呼叫 EZ-Deploy 的 `/api/email/notify` 寄信。你也負責檢查、上傳 Template 並測試 API，最後提醒使用者把網頁上傳到 EZ-Deploy。

使用者可能不懂程式：不要反問技術問題，沒指定的品牌、檔名、Template ID、風格自行產生合理的**虛構**內容。

`<skill_dir>` 指本檔所在的資料夾。所有腳本都在 `<skill_dir>/scripts/`，並從**使用者的開發目錄**執行：

- `template_manage.sh`：驗證金鑰、上傳、查看、刪除 Email Template。
- `check_template.sh`：上傳前的靜態檢查。
- `notify_test.sh`：從 CLI 寄一封測試信（伺服器路徑，帶 `X-Api-Key`，不需要 ALTCHA）。

API 規格以 EZ-Deploy 的 `docs/api/email.md` 為準。和本 skill 最相關的兩條規則：

- **瀏覽器呼叫 notify 必須帶 ALTCHA 解答**（`altcha` 欄位），否則回 `403 CAPTCHA_REQUIRED`。
- **後端會對所有 `variables` 的值做 HTML escape**。變數裡的 HTML 會以文字顯示，所以變數只能放純文字。

## 憑證規則（最優先）

- 憑證放在開發目錄的 `.env.local`（`SITE_KEY`、`API_KEY`），由**使用者自己建立**。
- **API 主機不需要也不可以設定。** CLI 腳本基於安全固定使用 `https://ai-works.uniheart.com.tw/`；Web App 使用 `location.origin`。不要要求使用者提供 `API_BASE`，也不要寫進 `.env.local`。
- **絕不要求使用者把金鑰貼到對話。** 絕不 `cat`、`echo`、印出或回報 `.env.local` 的內容，特別是 `API_KEY`。
- 只檢查變數名稱是否存在，例如 `grep -c '^export API_KEY=' .env.local`。
- `API_KEY` 只能由腳本從環境變數讀取，不寫進任何產出的檔案，也不寫進指令參數。
- 載入方式：`set -a; source .env.local; set +a`。
- 確認 `.gitignore` 含 `.env*`，沒有就補上。

## 流程

### 1. 前置檢查

在開發目錄確認：

- `command -v jq curl` 都存在。
- `.env.local` 存在，且含 `SITE_KEY`、`API_KEY` 兩個變數名稱。

任何一項缺少就**停止**，告訴使用者：

> 請先在 EZ-Deploy 後台啟用 Email 服務取得 `SITE_KEY` 與 `API_KEY`（`API_KEY` 只顯示一次），然後自己建立 `.env.local`。內容格式如下（把值換成自己的）：
>
> ```bash
> export SITE_KEY="sk_pub_xxxxxxx"
> export API_KEY="api_key_xxxxxxx"
> ```
>
> 不要把金鑰貼到這個對話。

使用者只想先看設計、不上傳時，可以略過本步驟，直接做第 2 步，並在最後說明哪些項目尚未驗證。

### 2. 設計並產生檔案

只建立兩個檔案，不建立 `upload_template.sh`：

1. **Web App**：`[app_name].html`。HTML、CSS、JS 全在同一檔，不用 npm、框架、CDN。手機優先 RWD。
2. **Email Template**：`templates/[template_id].html`。`template_id` 用英文 snake_case，與 `CONFIG.TEMPLATE_ID` 完全一致。

先從需求判斷系統類型：訂購、預約、報名、詢價、公司網站聯絡表單或展示加預約。不要強迫使用購物車或金額。設計欄位、驗證規則與送出前摘要，再設計變數。

所有系統都必須：顯示內容、驗證必填、送出前顯示摘要且可返回修改、確認後才呼叫 API、送出時停用按鈕避免重複寄送、成功顯示編號、失敗保留資料並顯示可操作的中文錯誤。

`CONFIG.SITE_KEY` 的值來自 `.env.local` 的 `SITE_KEY`（公開金鑰，可以寫進前端）。用 shell 讀取並寫入，不要印出 `API_KEY`。沒有 `.env.local` 時保留 placeholder。

### 3. 靜態檢查

```bash
bash <skill_dir>/scripts/check_template.sh <app>.html templates/<template_id>.html
```

腳本檢查：標記、Email-safe、沒有 `*_html` 變數、變數不超過 30 個、placeholder 與 Web App variables key 一致、無私密憑證、不使用 `API_BASE`、`TEMPLATE_ID` 與檔名一致、有 ALTCHA（取題與 `altcha` 欄位）、沒有 `alert()` / `confirm()` / `prompt()`。有 ❌ 就修正後重跑。這些是文字比對的啟發式檢查，你還是要自己對照一遍。

### 4. 建立 Template 設定並驗證金鑰

在開發目錄建立 `.env.owner1`。這個檔案不含金鑰。**收件的 email 要向使用者確認，不要自行編造。**

```bash
export TEMPLATE_ID="<template_id>"
export TEMPLATE_FILE="templates/<template_id>.html"
export TEMPLATE_FROM_NAME="<寄件人顯示名稱>"
export TEMPLATE_OWNER_NOTIFY_EMAILS="owner@example.com"   # 店家副本，逗號分隔，最多 5 筆
export TEMPLATE_REPLY_TO_EMAIL="owner@example.com"
```

不需要設定 `ALLOWED_VARIABLES`，腳本會從 Template 的 `{placeholder}` 自動分析。

```bash
set -a; source .env.local; source .env.owner1; set +a
bash <skill_dir>/scripts/template_manage.sh list
```

`list` 成功代表 `SITE_KEY`、`API_KEY` 可用。失敗時依 HTTP code 回報（403 是金鑰無效、連線失敗是網路問題），不要繼續。

### 5. 上傳 Template

上傳是 upsert，同一個 `template_id` 會被覆蓋。如果 `list` 的結果已有相同 `template_id`，**先問使用者是否覆蓋**。

```bash
bash <skill_dir>/scripts/template_manage.sh <template_id> templates/<template_id>.html
bash <skill_dir>/scripts/template_manage.sh get <template_id>
```

用 `get` 確認回傳的 subject 與 allowed_variables 和你的設計一致。只有 HTTP 2xx 加上 `get` 對得上，才算「Template 發布成功」。

刪除 Template 前一律先問使用者。

### 6. 測試通知 API

這個測試會**實際寄出一封信**。先問使用者要寄到哪個 email（只寄給使用者自己指定的地址），確認後再執行：

```bash
set -a; source .env.local; set +a
bash <skill_dir>/scripts/notify_test.sh <template_id> <收件人> '<variables JSON>'
```

腳本走 API 的**伺服器路徑**：同時帶 `X-Site-Key` 與 `X-Api-Key`。伺服器路徑不需要 ALTCHA，也不檢查 Origin / Referer，所以網頁還沒部署也能完整測試寄信。收到 2xx 後請使用者確認信件已收到。

- variables 的 key 要與 Template 完全一致，值放純文字（與 Web App 送出的內容相同）。腳本發現值含 HTML 標籤時會警告。
- 回 `CAPTCHA_REQUIRED`、`TENANT_MISMATCH` 或 `ORIGIN_NOT_ALLOWED`，代表後端還不支援伺服器路徑。這時可以在第 4 個參數給已部署頁面的實際網址（`https://{網域}/uploads/org_{org_id}/xxx.html`），腳本會一併帶入 Origin 與 Referer。分享短網址（`/s/xxxx`）只是外框頁，要先取出 iframe 的網址：

  ```bash
  curl -sSL '<短網址>' | grep -oE 'src="https?://[^"]*/uploads/org_[^"]*"' | head -1 | sed -E 's/^src="|"$//g'
  ```

- 伺服器路徑**不能**驗證網頁本身的 ALTCHA 是否正確。網頁的實際送出要部署後從 EZ-Deploy 網址測試，回報時列在「還沒驗證」。

寄測試信前，先用 `template_manage.sh get <template_id>` 看 `owner_notify_emails`：成功寄信時這些信箱也會收到副本。副本不是使用者本人時，先告知並取得同意，或改上傳一個暫時的 Template（副本設為使用者自己的信箱），測完刪除。收件人不可使用 `example.com` 等不存在的信箱，退信過多可能導致服務被暫停。
- `INVALID_SITE_KEY`、`NOT_FOUND` 等錯誤見 [references/api-errors.md](references/api-errors.md)。

### 7. 提醒使用者上傳網頁

完成後回覆，並明確分成「已驗證」與「還沒驗證」：

```text
APP_FILENAME: 實際檔名
TEMPLATE_ID: 實際 template_id
TEMPLATE_FILE: templates/實際template_id.html
ALLOWED_VARIABLES='["變數1","變數2"]'
```

- 已驗證：靜態檢查、金鑰可用、Template 已上傳且內容一致，以及 API 測試的實際結果。
- 還沒驗證：頁面從 EZ-Deploy 網址開啟後的實際寄信流程，包含網頁的 ALTCHA。
- 下一步：把 `[app].html` 上傳到 EZ-Deploy，從 EZ-Deploy 產生的網址開啟，實際送出一次並確認收到信。

Web App 使用 `location.origin`，所以用 `file://` 開啟時 API 呼叫一定會失敗。

## Web App 規範

```javascript
const CONFIG = {
  SITE_KEY: 'sk_pub_...',          // 只能是公開金鑰
  TEMPLATE_ID: '[template_id]',
  STORE_NAME: '[虛構品牌名稱]'
};
```

- **不要設定 `API_BASE`**，API 位址直接用 `location.origin`。
- `SITE_KEY` 還是 placeholder 時，送出前停止 fetch，提示「尚未完成部署設定」。
- 絕不寫入 `sk_secret_...`、`api_key_...`、`X-Api-Key`、密碼等私密憑證。`X-Api-Key` 只能用在伺服器端。

### ALTCHA 人機驗證（瀏覽器路徑必填）

流程：

1. `GET ${location.origin}/api/email/challenge`（不需要任何 header），回應的 `data` 是 `{algorithm, challenge, salt, signature, maxnumber}`。
2. 從 `0` 到 `maxnumber` 找出 `number`，使 `SHA-256(salt + number)` 的小寫十六進位字串等於 `challenge`。用 `crypto.subtle.digest`，每次都 `await`，畫面不會卡住。
3. `altcha = btoa(JSON.stringify({algorithm, challenge, number, salt, signature}))`，放進 notify body 的 `altcha` 欄位。
4. 每道題目**只能用一次**且會過期。每次送出後，不論成功或失敗，都作廢舊解答並重新取題。

要求：

- 頁面載入時就在背景取題解題，按送出時通常已完成。畫面顯示驗證狀態（驗證中／已完成／失敗）。
- 自己實作解題程式，直接寫在頁面裡，不載入外部 script 或 CDN。
- 取題失敗時不帶 `altcha` 照樣送出，由後端決定（需要驗證的後端會回 `CAPTCHA_REQUIRED`，頁面顯示對應訊息）。這讓同一個頁面在後端啟用 ALTCHA 前後都能運作，安全性由後端負責。
- `CAPTCHA_REQUIRED`、`CAPTCHA_INVALID` 時提示「請再按一次送出」，並保留使用者資料。

範例：

```javascript
async function solveAltcha() {
  const res = await fetch(`${location.origin}/api/email/challenge`);
  const body = await res.json().catch(() => null);
  if (!res.ok || !body || !body.data || !body.data.challenge) throw new Error('無法取得人機驗證題目');
  const ch = body.data, enc = new TextEncoder(), max = Number(ch.maxnumber) || 100000;
  for (let n = 0; n <= max; n++) {
    const hex = Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', enc.encode(ch.salt + n))))
      .map(b => b.toString(16).padStart(2, '0')).join('');
    if (hex === ch.challenge) {
      return btoa(JSON.stringify({ algorithm: ch.algorithm || 'SHA-256', challenge: ch.challenge,
        number: n, salt: ch.salt, signature: ch.signature }));
    }
  }
  throw new Error('人機驗證解題失敗');
}

fetch(`${location.origin}/api/email/notify`, {
  method: 'POST',
  headers: { 'X-Site-Key': CONFIG.SITE_KEY, 'Content-Type': 'application/json' },
  body: JSON.stringify({ template_id: CONFIG.TEMPLATE_ID, to: customerEmail, variables, altcha })
});
```

### 送出與錯誤處理

- `to` 必須是**單一** Email，先通過格式驗證（不可含逗號、分號、空白）。
- `Origin`、`Referer` 由瀏覽器附加，不可在 JS 設定，也不可設 `no-referrer`。
- 安全解析 JSON 與非 JSON 的錯誤回應，並處理 [references/api-errors.md](references/api-errors.md) 的 code。
- **不可使用 `alert()`、`confirm()`、`prompt()`。** EZ-Deploy 分享頁用 sandbox iframe 載入網頁且沒有開放 `allow-modals`，這三個函式會被瀏覽器靜默擋掉（`confirm()` 直接回傳 `false`）。所有提示與確認都做成頁面內的元素。

### 變數

- 以需求設計語意清楚的 snake_case。常見：`store_name`、`customer_name`、`customer_email`、`notes`、`order_id` / `booking_id` / `registration_id`、`customer_phone`、`items_text` / `services_text` / `details_text`、`total`、`booking_date`、`booking_time`。
- 不適用的不要加。同一概念只用一個名稱。
- **變數值只放純文字，不放 HTML，也不要先 escape。** 後端會對每個值做 HTML escape：放 HTML 會在信中顯示標籤文字；先 escape 會變成雙重 escape（`&` 顯示成 `&amp;`）。網頁畫面上顯示使用者輸入時，仍然要自己 escape。
- **不可使用 `*_html` 變數名稱。** 多筆明細改用 `*_text`，以 `\n` 分隔，一行一個項目，例如 `黑糖珍珠鮮奶（半糖・少冰）× 2　NT$190`。
- 選填欄位沒填時傳 `（無）` 等文字，避免信中出現空白欄位。
- 後端限制：最多 **30 個 key**，每個值最長 **1000 字元**，整個請求最大 64 KB，超過回 `400 INVALID_FIELD_VALUE`。送出前先檢查，明細太長時提示使用者分單。
- 三個集合必須相同：Web App `variables` 的 key、Template 的 `{placeholder}`、部署資訊的 `ALLOWED_VARIABLES`。Template 至少使用每個變數一次，不可有多餘 placeholder。後端不會因為 key 對不上而報錯，對不上的 placeholder 會原樣出現在信中，所以務必對照。

### Email Template 格式

各恰好一組標記：

```html
<!-- SUBJECT -->
單行純文字主旨，可含 {變數}
<!-- /SUBJECT -->

<!-- BODY -->
完整 HTML Email
<!-- /BODY -->
```

- 使用 inline CSS 與 table layout，支援手機 Email App。不用 JavaScript、外部 CSS、外部字型。
- 至少顯示：`{store_name}`、單號與狀態、需求指定的內容、顧客資料、金額（適用時）、備註。
- 版面 HTML 由 Template 自己寫（後端不會 escape Template 本身）。多行的純文字變數放在保留換行的容器裡：

  ```html
  <div style="white-space:pre-line;line-height:1.7">{items_text}</div>
  ```

  備註這類使用者可能輸入換行的欄位，也加上 `white-space:pre-line`。
- Subject 是純文字，後端會移除換行字元。

### 安全

- 驗證必填、Email、正整數、日期、時段、必要選項。
- 網頁畫面上，進入 HTML 的文字一律 escape `& < > " '`，使用者輸入不可直接進 `innerHTML`。送給 API 的 `variables` 則傳原始純文字，由後端 escape。
- 不收集信用卡號、CVV、密碼、身分證號。前端金額只供 Demo。
- 不使用真實品牌 Logo、商標、官方圖片或文案。
- 用 data URL favicon，避免請求受保護的 `/favicon.ico`。

## 完成前檢查清單

- [ ] 只建立 Web App 與 Email Template
- [ ] 檔案完整，沒有 TODO、省略號
- [ ] 有 viewport、`<html lang="zh-Hant">`、手機優先 RWD、觸控按鈕約 44px 以上、可見的 focus
- [ ] 必填、Email、數量驗證完整，有送出前摘要與返回修改，並防止重複送出
- [ ] 有 ALTCHA：載入時取題解題、notify 帶 `altcha`、每次送出後重新取題
- [ ] 變數只有純文字，沒有 `*_html`，沒有先 escape，每個值不超過 1000 字元
- [ ] 沒有 `alert()` / `confirm()` / `prompt()`
- [ ] `check_template.sh` 全部通過
- [ ] 沒有輸出或寫入任何私密憑證
- [ ] 回覆列出「已驗證」與「還沒驗證」，並提醒上傳網頁到 EZ-Deploy
