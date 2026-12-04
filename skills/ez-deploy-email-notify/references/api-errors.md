# Email API 錯誤處理

Web App 至少要處理下列 `code`，並顯示中文、可操作的提示。

| code | 常見原因 | 給使用者的引導 |
| --- | --- | --- |
| `INVALID_SITE_KEY` | Site Key 錯誤或已失效 | 檢查 `CONFIG.SITE_KEY` 是否為正確的 `sk_pub_...` |
| `ORIGIN_NOT_ALLOWED` | 頁面來源網域不在允許清單 | 確認頁面是從 EZ-Deploy 部署網域開啟，不是 `file://` 或本機伺服器 |
| `TENANT_MISMATCH` | 頁面路徑的 `org_id` 與 Site Key 綁定的組織不同 | 檢查網址 `/uploads/org_{org_id}/` 與 Referer 路徑 |
| `NOT_FOUND` | Template 不存在 | 確認 Template 已上傳，且 `CONFIG.TEMPLATE_ID` 與上傳的 ID 完全一致 |
| `EMAIL_QUOTA_EXCEEDED` | 寄信額度用完 | 請聯絡服務管理者 |
| `RATE_LIMITED` | 請求太頻繁 | 稍後再試 |
| `SITE_DISABLED` | Email 服務未啟用 | 到後台啟用 Email 服務 |
| `SITE_SUSPENDED` | 站台被停用 | 請聯絡服務管理者 |

其他情況：

- 網路錯誤或非 JSON 回應：顯示「連線失敗」，保留使用者已填的資料，允許重試。
- HTTP 403 但沒有可辨識的 code：多半是來源或金鑰問題，不是使用者輸入錯誤。
- 任何錯誤都不要清空表單。
