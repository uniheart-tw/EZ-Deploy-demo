# Email API 錯誤處理

依 EZ-Deploy `docs/api/email.md` 的 `POST /api/email/notify`。Web App 至少要處理下列 `code`，並顯示中文、可操作的提示。

| HTTP | code | 常見原因 | 給使用者的引導 |
| --- | --- | --- | --- |
| 403 | `CAPTCHA_REQUIRED` | notify body 沒有 `altcha` 欄位 | 「請再按一次送出」，並重新取題 |
| 403 | `CAPTCHA_INVALID` | ALTCHA 解答錯誤、過期，或題目已用過 | 「人機驗證失敗或已過期，請再按一次送出」，並重新取題 |
| 403 | `INVALID_SITE_KEY` | Site Key 錯誤或已失效 | 檢查 `CONFIG.SITE_KEY` 是否為正確的 `sk_pub_...` |
| 403 | `ORIGIN_NOT_ALLOWED` | 頁面來源網域不在允許清單 | 確認頁面是從 EZ-Deploy 部署網域開啟，不是 `file://` 或本機伺服器 |
| 403 | `TENANT_MISMATCH` | 缺少 Referer，或頁面路徑的 `org_id` 與 Site Key 綁定的組織不同 | 確認從 EZ-Deploy 部署網址（`/uploads/org_{org_id}/...`）開啟 |
| 403 | `SITE_SUSPENDED` | 退信或檢舉率過高，站台被停權 | 請聯絡服務管理者 |
| 403 | `SITE_DISABLED` | Email 服務已停用 | 到後台重新啟用 Email 服務 |
| 404 | `NOT_FOUND` | Template 不存在 | 確認 Template 已上傳，且 `CONFIG.TEMPLATE_ID` 與上傳的 ID 完全一致 |
| 400 | `INVALID_FIELD_VALUE` | `to` 不是單一合法 Email、變數超過 30 個或單值超過 1000 字元、請求超過 64 KB、渲染後 HTML 超過 256 KB | 顯示回應的 `message`；明細太長時請使用者分單送出 |
| 400 | `MISSING_REQUIRED_FIELD` | 缺少 `template_id` 或 `to` | 檢查程式送出的欄位 |
| 429 | `RATE_LIMITED` | 送出太頻繁（同一 IP 每分鐘、同一 Site Key 每小時有上限） | 稍後再試 |
| 429 | `EMAIL_QUOTA_EXCEEDED` | 本月寄信額度用完 | 請聯絡店家或服務管理者 |

只有 CLI／伺服器路徑（帶 `X-Api-Key`）會遇到：

| HTTP | code | 原因 |
| --- | --- | --- |
| 403 | `INVALID_API_KEY` | `X-Api-Key` 錯誤，或與 `X-Site-Key` 不是同一組 |

其他情況：

- 網路錯誤或非 JSON 回應：顯示「連線失敗」，保留使用者已填的資料，允許重試。
- HTTP 403 但沒有可辨識的 code：多半是來源或金鑰問題，不是使用者輸入錯誤。
- 任何錯誤都不要清空表單。
- ALTCHA 題目只能用一次：不論成功或失敗，每次送出後都要重新取題。
