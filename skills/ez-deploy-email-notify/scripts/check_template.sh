#!/usr/bin/env bash
#
# check_template.sh — 上傳前的靜態檢查（不需要任何金鑰、不連網）
#
# 用法：
#   bash check_template.sh <web_app.html> <templates/template_id.html>
#
# 檢查（依 docs/api/email.md 最新規格）：
#   Template
#     1. 有且只有一組 SUBJECT / BODY 標記
#     2. 沒有 <script>、外部 CSS、外部字型
#     3. 沒有 {*_html} 變數：後端會 HTML escape 所有變數值，HTML 片段會以文字顯示
#     4. placeholder 不超過 30 個（後端 variables 上限）
#   Web App
#     5. Template 的 {placeholder} 都能在 Web App 找到對應 key（啟發式比對）
#     6. 沒有私密憑證、沒有 API_BASE、使用 location.origin、TEMPLATE_ID 與檔名一致
#     7. 有 ALTCHA：呼叫 /api/email/challenge，並在 notify body 帶 altcha 欄位
#     8. 沒有呼叫 alert() / confirm() / prompt()：EZ-Deploy 分享頁的 sandbox iframe 會擋掉
#
# 第 5、7、8 項是文字比對的啟發式檢查，結果僅供參考，不能取代實際寄信測試。
#
set -uo pipefail

APP="${1:-}"
TPL="${2:-}"
[[ -f "$APP" && -f "$TPL" ]] || { echo "用法：check_template.sh <web_app.html> <template.html>" >&2; exit 2; }

FAIL=0
ok()   { echo "✅ $*"; }
bad()  { echo "❌ $*"; FAIL=1; }

count() { grep -c -F -- "$1" "$2" || true; }

# ── Template ──────────────────────────────────────────────────────────────
# 1. 標記
for m in '<!-- SUBJECT -->' '<!-- /SUBJECT -->' '<!-- BODY -->' '<!-- /BODY -->'; do
  n="$(count "$m" "$TPL")"
  [[ "$n" == "1" ]] && ok "Template 標記 $m 恰好 1 組" || bad "Template 標記 $m 出現 $n 次（應為 1）"
done

# 2. Email-safe
grep -qi '<script' "$TPL" && bad "Template 含 <script>" || ok "Template 沒有 <script>"
grep -Eqi '<link[^>]+stylesheet|@import|fonts\.googleapis' "$TPL" && bad "Template 含外部 CSS 或字型" || ok "Template 沒有外部 CSS／字型"

CONTENT="$(awk '/<!-- SUBJECT -->/{f=1}f{print}/<!-- \/BODY -->/{f=0}' "$TPL")"
PLACEHOLDERS="$(grep -oE '\{[A-Za-z_][A-Za-z0-9_]*\}' <<<"$CONTENT" | tr -d '{}' | sort -u)"

# 3. 不可有 *_html 變數
HTML_VARS="$(grep -E '_html$' <<<"$PLACEHOLDERS" | tr '\n' ' ')"
if [[ -n "$HTML_VARS" ]]; then
  bad "Template 使用 *_html 變數：$HTML_VARS— 後端會 escape 變數值，信中會顯示 HTML 標籤文字。改用純文字變數（例如 items_text），並在 Template 用 white-space:pre-line 保留換行"
else
  ok "Template 沒有 *_html 變數"
fi

# 4. 數量上限
N_VARS="$(grep -c . <<<"$PLACEHOLDERS" || true)"
[[ "$N_VARS" -le 30 ]] && ok "Template 變數 $N_VARS 個（上限 30）" || bad "Template 變數 $N_VARS 個，超過後端上限 30"

# ── Web App ───────────────────────────────────────────────────────────────
# 5. placeholder 與 variables key
if [[ -z "$PLACEHOLDERS" ]]; then
  bad "Template 沒有任何 {placeholder}"
else
  ok "Template placeholders：$(tr '\n' ' ' <<<"$PLACEHOLDERS")"
  MISSING_IN_APP=""
  for k in $PLACEHOLDERS; do
    # 接受 key: 或 'key': 或 "key": 或 shorthand（key, / key } / 單獨一行的 key）
    # 也接受 obj.key = ... 的指定寫法
    if ! grep -Eq "(^|[^A-Za-z0-9_])['\"]?${k}['\"]?[[:space:]]*(:|,|\})|^[[:space:]]*${k}[[:space:]]*,?[[:space:]]*$|\.${k}[[:space:]]*=[^=]" "$APP"; then
      MISSING_IN_APP="$MISSING_IN_APP $k"
    fi
  done
  [[ -z "$MISSING_IN_APP" ]] && ok "Web App 找得到每個 placeholder 對應的 key" || bad "Web App 找不到這些 key：$MISSING_IN_APP"
fi

# 6. 憑證、API 位址、TEMPLATE_ID
if grep -Eq 'sk_secret_|api_key_[A-Za-z0-9]|X-Api-Key' "$APP"; then bad "Web App 含私密憑證字樣（X-Api-Key 只能用在伺服器端）"; else ok "Web App 沒有私密憑證字樣"; fi
# 只看程式用法（API_BASE: / API_BASE = / .API_BASE），註解中提到 API_BASE 不算
if grep -Eq 'API_BASE[[:space:]]*[:=]|\.API_BASE' "$APP"; then bad "Web App 使用 API_BASE（應使用 location.origin）"; else ok "Web App 沒有使用 API_BASE"; fi
grep -q 'location.origin' "$APP" && ok "Web App 使用 location.origin" || bad "Web App 沒有使用 location.origin"

TID="$(sed -nE "s/.*TEMPLATE_ID:[[:space:]]*['\"]([^'\"]+)['\"].*/\1/p" "$APP" | head -1)"
BASENAME="$(basename "$TPL" .html)"
if [[ -z "$TID" ]]; then bad "Web App 找不到 CONFIG.TEMPLATE_ID"
elif [[ "$TID" == "$BASENAME" ]]; then ok "CONFIG.TEMPLATE_ID（$TID）與 Template 檔名一致"
else bad "CONFIG.TEMPLATE_ID（$TID）與 Template 檔名（$BASENAME）不一致"; fi

# 7. ALTCHA
grep -q '/api/email/challenge' "$APP" && ok "Web App 會向 /api/email/challenge 取題" || bad "Web App 沒有呼叫 /api/email/challenge（瀏覽器路徑必須帶 ALTCHA）"
if grep -Eq "(^|[^A-Za-z0-9_])['\"]?altcha['\"]?[[:space:]]*:|\.altcha[[:space:]]*=[^=]|[{,][[:space:]]*altcha[[:space:]]*[,}]" "$APP"; then ok "Web App 在 notify body 帶 altcha 欄位"; else bad "Web App 的 notify body 沒有 altcha 欄位"; fi

# 8. sandbox 會擋的對話框（略過註解行；alert() 這類空括號視為文字說明）
DIALOG="$(grep -nE '(^|[^A-Za-z0-9_$.])(window\.)?(alert|confirm|prompt)\([^)]' "$APP" | grep -vE '^[0-9]+:[[:space:]]*(//|/?\*|<!--)' | head -3)"
if [[ -n "$DIALOG" ]]; then
  bad "Web App 呼叫 alert()/confirm()/prompt()，EZ-Deploy 分享頁的 sandbox iframe 會靜默擋掉，請改成頁面內訊息：
$DIALOG"
else
  ok "Web App 沒有呼叫 alert()/confirm()/prompt()"
fi

echo
[[ $FAIL -eq 0 ]] && echo "靜態檢查全部通過。" || echo "靜態檢查有失敗項目，請修正後重跑。"
exit $FAIL
