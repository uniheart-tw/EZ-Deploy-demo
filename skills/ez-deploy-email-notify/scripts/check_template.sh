#!/usr/bin/env bash
#
# check_template.sh — 上傳前的靜態檢查（不需要任何金鑰、不連網）
#
# 用法：
#   bash check_template.sh <web_app.html> <templates/template_id.html>
#
# 檢查：
#   1. Template 有且只有一組 SUBJECT / BODY 標記
#   2. Template 沒有 <script>、外部 CSS、外部字型
#   3. SUBJECT 沒有使用 *_html 變數
#   4. Template 的 {placeholder} 集合 = Web App 的 variables key 集合（啟發式比對）
#   5. Web App 沒有私密憑證字樣、沒有 API_BASE、TEMPLATE_ID 與 Template 檔名一致
#
# 第 4 項是用文字比對判斷 Web App 的 variables 物件 key，屬於啟發式檢查，
# 結果僅供參考，不能取代實際寄信測試。
#
set -uo pipefail

APP="${1:-}"
TPL="${2:-}"
[[ -f "$APP" && -f "$TPL" ]] || { echo "用法：check_template.sh <web_app.html> <template.html>" >&2; exit 2; }

FAIL=0
ok()   { echo "✅ $*"; }
bad()  { echo "❌ $*"; FAIL=1; }

count() { grep -c -F -- "$1" "$2" || true; }

# 1. 標記
for m in '<!-- SUBJECT -->' '<!-- /SUBJECT -->' '<!-- BODY -->' '<!-- /BODY -->'; do
  n="$(count "$m" "$TPL")"
  [[ "$n" == "1" ]] && ok "Template 標記 $m 恰好 1 組" || bad "Template 標記 $m 出現 $n 次（應為 1）"
done

# 2. Email-safe
grep -qi '<script' "$TPL" && bad "Template 含 <script>" || ok "Template 沒有 <script>"
grep -Eqi '<link[^>]+stylesheet|@import|fonts\.googleapis' "$TPL" && bad "Template 含外部 CSS 或字型" || ok "Template 沒有外部 CSS／字型"

# 3. SUBJECT
SUBJECT="$(awk '/<!-- SUBJECT -->/{f=1;next}/<!-- \/SUBJECT -->/{f=0}f' "$TPL")"
if grep -Eq '\{[A-Za-z0-9_]*_html\}' <<<"$SUBJECT"; then bad "SUBJECT 使用了 *_html 變數"; else ok "SUBJECT 沒有 *_html 變數"; fi

# 4. placeholder 與 variables key
CONTENT="$(awk '/<!-- SUBJECT -->/{f=1}f{print}/<!-- \/BODY -->/{f=0}' "$TPL")"
PLACEHOLDERS="$(grep -oE '\{[A-Za-z_][A-Za-z0-9_]*\}' <<<"$CONTENT" | tr -d '{}' | sort -u)"
if [[ -z "$PLACEHOLDERS" ]]; then
  bad "Template 沒有任何 {placeholder}"
else
  ok "Template placeholders：$(tr '\n' ' ' <<<"$PLACEHOLDERS")"
  MISSING_IN_APP=""
  for k in $PLACEHOLDERS; do
    # 接受 key: 或 'key': 或 "key": 或 shorthand（key, / key }）
    if ! grep -Eq "(^|[^A-Za-z0-9_])['\"]?${k}['\"]?[[:space:]]*(:|,|\})" "$APP"; then
      MISSING_IN_APP="$MISSING_IN_APP $k"
    fi
  done
  [[ -z "$MISSING_IN_APP" ]] && ok "Web App 找得到每個 placeholder 對應的 key" || bad "Web App 找不到這些 key：$MISSING_IN_APP"
fi

# 5. Web App
if grep -Eq 'sk_secret_|api_key_[A-Za-z0-9]|X-Api-Key' "$APP"; then bad "Web App 含私密憑證字樣"; else ok "Web App 沒有私密憑證字樣"; fi
if grep -Eq 'API_BASE' "$APP"; then bad "Web App 含 API_BASE（應使用 location.origin）"; else ok "Web App 沒有 API_BASE"; fi
grep -q 'location.origin' "$APP" && ok "Web App 使用 location.origin" || bad "Web App 沒有使用 location.origin"

TID="$(sed -nE "s/.*TEMPLATE_ID:[[:space:]]*['\"]([^'\"]+)['\"].*/\1/p" "$APP" | head -1)"
BASENAME="$(basename "$TPL" .html)"
if [[ -z "$TID" ]]; then bad "Web App 找不到 CONFIG.TEMPLATE_ID"
elif [[ "$TID" == "$BASENAME" ]]; then ok "CONFIG.TEMPLATE_ID（$TID）與 Template 檔名一致"
else bad "CONFIG.TEMPLATE_ID（$TID）與 Template 檔名（$BASENAME）不一致"; fi

echo
[[ $FAIL -eq 0 ]] && echo "靜態檢查全部通過。" || echo "靜態檢查有失敗項目，請修正後重跑。"
exit $FAIL
