#!/usr/bin/env bash
#
# notify_test.sh — 從 CLI 呼叫 POST /api/email/notify 寄一封測試信（會實際寄出）
#
# 使用 API 文件的「伺服器路徑」：同時帶 X-Site-Key 與 X-Api-Key。
# 伺服器路徑不需要 ALTCHA，也不檢查 Origin / Referer，所以網頁還沒部署也能完整測試。
# （瀏覽器路徑才需要 ALTCHA；CLI 不應該去解 ALTCHA 題目。）
#
# API 主機基於安全固定為 https://ai-works.uniheart.com.tw/，不需要設定。
#
# 需要環境變數：SITE_KEY、API_KEY
#   set -a; source .env.local; set +a
#
# 用法：
#   bash notify_test.sh <template_id> <收件人 email> '<variables JSON>' [page_url]
#
# page_url（選填，只給尚未支援伺服器路徑的舊版後端使用）：
#   已部署頁面的實際網址（含 /uploads/org_{org_id}/）。有提供時會一併帶入 Origin / Referer。
#   新版後端在伺服器路徑會忽略這兩個 header。
#   分享短網址 https://{網域}/s/xxxx 只是外框頁，請改用它 iframe 的 src：
#     curl -sSL '<短網址>' | grep -oE 'src="https?://[^"]*/uploads/org_[^"]*"' | head -1 | sed -E 's/^src="|"$//g'
#
set -uo pipefail

TEMPLATE_ID="${1:-}"
TO="${2:-}"
VARS="${3:-}"
PAGE_URL="${4:-}"

[[ -n "$TEMPLATE_ID" && -n "$TO" && -n "$VARS" ]] || { echo "用法：notify_test.sh <template_id> <to> '<variables JSON>' [page_url]" >&2; exit 2; }
[[ -n "${SITE_KEY:-}" && -n "${API_KEY:-}" ]] || { echo "缺少 SITE_KEY 或 API_KEY，請先 set -a; source .env.local; set +a" >&2; exit 2; }
[[ "$API_KEY" != sk_pub_* ]] || { echo "API_KEY 不可以是 sk_pub_ 開頭的公開金鑰" >&2; exit 2; }
command -v jq >/dev/null || { echo "需要 jq" >&2; exit 2; }
jq -e 'type == "object"' >/dev/null 2>&1 <<<"$VARS" || { echo "variables 必須是合法的 JSON object" >&2; exit 2; }
# 與後端相同的輸入限制（docs/api/email.md）
jq -e 'length <= 30' >/dev/null <<<"$VARS" || { echo "variables 最多 30 個 key" >&2; exit 2; }
TOO_LONG="$(jq -r 'to_entries[] | select((.value|tostring|length) > 1000) | .key' <<<"$VARS" | head -1)"
[[ -z "$TOO_LONG" ]] || { echo "variables.$TOO_LONG 超過 1000 字元" >&2; exit 2; }
HTML_VAL="$(jq -r 'to_entries[] | select(.value|tostring|test("<[A-Za-z/!]")) | .key' <<<"$VARS" | head -1)"
[[ -z "$HTML_VAL" ]] || echo "⚠️ variables.$HTML_VAL 含 HTML 標籤。後端會 escape 所有變數，信中會以文字顯示這些標籤。" >&2

# 基於安全，API 主機固定，不接受環境變數覆寫
BASE="https://ai-works.uniheart.com.tw"
readonly BASE

if [[ -n "$PAGE_URL" && ! "$PAGE_URL" =~ ^https://[^/]+/uploads/org_[^/]+/ ]]; then
  echo "❌ page_url 必須是含 /uploads/org_{org_id}/ 的實際頁面網址：$PAGE_URL" >&2
  if [[ "$PAGE_URL" =~ /s/[^/]+/?$ ]]; then
    echo "   這看起來是分享短網址。實際頁面在它的 iframe 中，可用下列指令取出：" >&2
    echo "   curl -sSL '$PAGE_URL' | grep -oE 'src=\"https?://[^\"]*/uploads/org_[^\"]*\"' | head -1 | sed -E 's/^src=\"|\"\$//g'" >&2
  fi
  exit 2
fi

PAYLOAD="$(jq -n --arg t "$TEMPLATE_ID" --arg to "$TO" --argjson v "$VARS" '{template_id:$t,to:$to,variables:$v}')"
OUT="$(mktemp "${TMPDIR:-/tmp}/notify_test.XXXXXX")"
trap 'rm -f "$OUT"' EXIT

# 金鑰經由 stdin 傳給 curl（-H @-），不出現在程序參數列（ps）中
HEADERS="$(printf 'X-Site-Key: %s\nX-Api-Key: %s\nContent-Type: application/json\n' "$SITE_KEY" "$API_KEY")"
if [[ -n "$PAGE_URL" ]]; then
  ORIGIN="$(sed -E 's#^(https://[^/]+).*#\1#' <<<"$PAGE_URL")"
  HEADERS="$HEADERS"$'\n'"Origin: $ORIGIN"$'\n'"Referer: $PAGE_URL"
  echo "模式：伺服器路徑（X-Api-Key），並帶入 Origin / Referer：$PAGE_URL"
else
  echo "模式：伺服器路徑（X-Api-Key）"
fi
echo

CODE="$(printf '%s\n' "$HEADERS" | curl -sS -o "$OUT" -w '%{http_code}' -X POST "$BASE/api/email/notify" \
  -H @- --data-binary "$PAYLOAD")" || { echo "❌ 無法連線到 $BASE" >&2; exit 1; }

echo "HTTP $CODE"
jq . "$OUT" 2>/dev/null || cat "$OUT"
echo

ERR="$(jq -r '.code // empty' "$OUT" 2>/dev/null || true)"
MSG="$(jq -r '.message // empty' "$OUT" 2>/dev/null || true)"
case "$CODE" in
  2??) echo "✅ API 接受請求，請到 $TO 確認是否收到信件（Template 的 owner_notify_emails 也會收到副本）。" ;;
  *)
    case "$ERR" in
      INVALID_API_KEY)    echo "❌ INVALID_API_KEY：API_KEY 不正確，或與 SITE_KEY 不是同一組。" ;;
      INVALID_SITE_KEY)   echo "❌ INVALID_SITE_KEY：SITE_KEY 不正確。" ;;
      NOT_FOUND)          echo "❌ NOT_FOUND：Template 不存在或 template_id 不一致。" ;;
      INVALID_FIELD_VALUE|MISSING_REQUIRED_FIELD) echo "❌ $ERR：$MSG" ;;
      RATE_LIMITED)       echo "❌ RATE_LIMITED：送出太頻繁（同一 IP 每分鐘有上限），請稍後再試。" ;;
      CAPTCHA_REQUIRED|CAPTCHA_INVALID)
        echo "❌ $ERR：後端沒有走伺服器路徑。確認後端已支援 X-Api-Key 的伺服器路徑。" ;;
      TENANT_MISMATCH|ORIGIN_NOT_ALLOWED)
        if [[ -z "$PAGE_URL" ]]; then
          echo "❌ $ERR：這個後端尚未支援伺服器路徑。可暫時加上第 4 個參數（已部署頁面的實際網址）再試。"
        else
          echo "❌ $ERR：確認 page_url 的網域與 /uploads/org_{org_id}/ 路徑是否正確。"
        fi ;;
      *)                  echo "❌ 失敗（${ERR:-無 code}）${MSG:+：$MSG}" ;;
    esac
    exit 1 ;;
esac
