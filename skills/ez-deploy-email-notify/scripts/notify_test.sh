#!/usr/bin/env bash
#
# notify_test.sh — 用 curl 模擬前端呼叫 /api/email/notify（會實際寄出一封信）
#
# API 主機基於安全固定為 https://ai-works.uniheart.com.tw/，不需要設定。
#
# 需要環境變數：SITE_KEY（不需要 API_KEY）
#   set -a; source .env.local; set +a
#
# 用法：
#   bash notify_test.sh <template_id> <收件人 email> '<variables JSON>' [referer_url]
#
# referer_url：已部署頁面的完整網址（含 /uploads/org_{org_id}/），例如
#   https://ai-works.uniheart.com.tw/uploads/org_123/20261203091446-xxxx-drink_order.html
#   注意：EZ-Deploy 分享短網址 https://{網域}/s/xxxx 只是外框頁，實際頁面在它的
#   <iframe id="contentFrame" src="..."> 中。請用 iframe 的 src 網址，不要用短網址。
#   取出 iframe 網址：
#     curl -sSL '<短網址>' | grep -oE 'src="https?://[^"]*/uploads/org_[^"]*"' | head -1 | sed -E 's/^src="|"$//g'
#   有提供時，Origin 與 Referer 會模擬真實頁面，可以完整測試寄信。
#   沒提供時，Origin 使用 API 主機，Referer 使用 API 主機加假路徑。API 通常會回
#   403 TENANT_MISMATCH 或 ORIGIN_NOT_ALLOWED，這是預期結果（見實戰指南 5.5），
#   此時只能證明請求有送達 API，不能證明會寄信。
#
set -uo pipefail

TEMPLATE_ID="${1:-}"
TO="${2:-}"
VARS="${3:-}"
REFERER_URL="${4:-}"

[[ -n "$TEMPLATE_ID" && -n "$TO" && -n "$VARS" ]] || { echo "用法：notify_test.sh <template_id> <to> '<variables JSON>' [referer_url]" >&2; exit 2; }
[[ -n "${SITE_KEY:-}" ]] || { echo "缺少 SITE_KEY，請先 source .env.local" >&2; exit 2; }
command -v jq >/dev/null || { echo "需要 jq" >&2; exit 2; }
jq -e 'type == "object"' >/dev/null 2>&1 <<<"$VARS" || { echo "variables 必須是合法的 JSON object" >&2; exit 2; }

# 基於安全，API 主機固定，不接受環境變數覆寫
BASE="https://ai-works.uniheart.com.tw"
readonly BASE

if [[ -n "$REFERER_URL" && ! "$REFERER_URL" =~ /uploads/org_[^/]+/ ]]; then
  echo "❌ referer_url 必須是含 /uploads/org_{org_id}/ 的實際頁面網址：$REFERER_URL" >&2
  if [[ "$REFERER_URL" =~ /s/[^/]+/?$ ]]; then
    echo "   這看起來是分享短網址。實際頁面在它的 iframe 中，可用下列指令取出：" >&2
    echo "   curl -sSL '$REFERER_URL' | grep -oE 'src=\"https?://[^\"]*/uploads/org_[^\"]*\"' | head -1 | sed -E 's/^src=\"|\"\$//g'" >&2
  fi
  exit 2
fi

if [[ -n "$REFERER_URL" ]]; then
  ORIGIN="$(sed -E 's#^(https?://[^/]+).*#\1#' <<<"$REFERER_URL")"
  REFERER="$REFERER_URL"
  MODE="已部署頁面模擬"
else
  ORIGIN="$BASE"
  REFERER="$BASE/local-test"
  MODE="本地模擬（無部署網址）"
fi

PAYLOAD="$(jq -n --arg t "$TEMPLATE_ID" --arg to "$TO" --argjson v "$VARS" '{template_id:$t,to:$to,variables:$v}')"
OUT="$(mktemp "${TMPDIR:-/tmp}/notify_test.XXXXXX")"
trap 'rm -f "$OUT"' EXIT

echo "模式：$MODE"
echo "Origin：$ORIGIN"
echo "Referer：$REFERER"
echo

CODE="$(curl -sS -o "$OUT" -w '%{http_code}' -X POST "$BASE/api/email/notify" \
  -H "Content-Type: application/json" \
  -H "X-Site-Key: $SITE_KEY" \
  -H "Origin: $ORIGIN" \
  -H "Referer: $REFERER" \
  -d "$PAYLOAD")" || { echo "❌ 無法連線到 $BASE" >&2; exit 1; }

echo "HTTP $CODE"
jq . "$OUT" 2>/dev/null || cat "$OUT"
echo

# 回應的 error code 欄位名稱不確定，直接在回應內容中比對已知的 code
ERR="$(grep -oE 'TENANT_MISMATCH|ORIGIN_NOT_ALLOWED|INVALID_SITE_KEY|NOT_FOUND|EMAIL_QUOTA_EXCEEDED|RATE_LIMITED|SITE_DISABLED|SITE_SUSPENDED|MISSING_REQUIRED_FIELD' "$OUT" | head -1 || true)"
case "$CODE" in
  2??) echo "✅ API 接受請求，請到 $TO 確認是否收到信件。" ;;
  *)
    case "$ERR" in
      TENANT_MISMATCH|ORIGIN_NOT_ALLOWED)
        if [[ -z "$REFERER_URL" ]]; then
          echo "ℹ️ $ERR 在未部署時是預期結果：請求已送達 API，但無法證明會寄信。需要部署後從實際網址測試。"
        else
          echo "❌ $ERR：確認 referer_url 的網域與 /uploads/org_{org_id}/ 路徑是否正確。"
        fi ;;
      INVALID_SITE_KEY) echo "❌ INVALID_SITE_KEY：SITE_KEY 不正確。" ;;
      NOT_FOUND)        echo "❌ NOT_FOUND：Template 不存在或 template_id 不一致。" ;;
      *)                echo "❌ 失敗（${ERR:-無 code}）" ;;
    esac
    exit 1 ;;
esac
