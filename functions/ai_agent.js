/**
 * Claude'a web aramasıyla tahmini sonuçlandırtan çağrı. Firebase'e dokunmaz.
 *
 * Anahtar Secret Manager'daki ANTHROPIC_API_KEY'den gelir (bkz. index.js runWith secrets).
 * Testlerde `client` parametresiyle sahte bir istemci verilir.
 */

const Anthropic = require("@anthropic-ai/sdk");
const { SYSTEM_PROMPT, VERDICT_TOOL, buildUserPrompt, collectUrls } = require("./ai_resolver");

const MODEL = "claude-opus-5-5";
const MAX_TURNS = 6;

let _client = null;
function defaultClient() {
  if (!_client) {
    if (!process.env.ANTHROPIC_API_KEY) throw new Error("ANTHROPIC_API_KEY is not set");
    _client = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY, timeout: 5 * 60 * 1000 });
  }
  return _client;
}

function requestParams(messages) {
  return {
    model: MODEL,
    max_tokens: 16000,
    system: SYSTEM_PROMPT,
    output_config: { effort: "high" },
    // Güvenlik sınıflandırıcısı reddederse istek, API tarafında uygun bir modelle yeniden denenir.
    betas: ["server-side-fallback-2026-07-01"],
    fallbacks: "default",
    tools: [
      { type: "web_search_20260318", name: "web_search", max_uses: 6 },
      { type: "web_fetch_20260318", name: "web_fetch", max_uses: 4 },
      VERDICT_TOOL,
    ],
    tool_choice: { type: "auto" },
    messages,
  };
}

function addUsage(total, u) {
  if (!u) return total;
  return {
    input_tokens: (total.input_tokens || 0) + (u.input_tokens || 0) + (u.cache_read_input_tokens || 0) + (u.cache_creation_input_tokens || 0),
    output_tokens: (total.output_tokens || 0) + (u.output_tokens || 0),
    server_tool_use: {
      web_search_requests:
        (total.server_tool_use?.web_search_requests || 0) + (u.server_tool_use?.web_search_requests || 0),
    },
  };
}

/**
 * Ajanı çalıştırır. Dönen değer:
 *  { toolInput | null, seenUrls: Set, model, usage, stopReason }
 * toolInput null ise ajan karar bildirmedi (ret, sınır, vb.); çağıran "unclear" sayar.
 */
async function askAgent({ toldya, nowIso, client } = {}) {
  const c = client || defaultClient();
  const messages = [{ role: "user", content: buildUserPrompt(toldya, nowIso) }];
  const seenUrls = new Set();
  let usage = {};
  let model = MODEL;
  let stopReason = null;
  let nudged = false;

  for (let turn = 0; turn < MAX_TURNS; turn++) {
    const res = await c.beta.messages.create(requestParams(messages));
    usage = addUsage(usage, res.usage);
    model = res.model || model;
    stopReason = res.stop_reason;
    for (const u of collectUrls(res.content)) seenUrls.add(u);

    const call = (res.content || []).find((b) => b.type === "tool_use" && b.name === VERDICT_TOOL.name);
    if (call) return { toolInput: call.input, seenUrls, model, usage, stopReason };

    if (stopReason === "refusal" || stopReason === "max_tokens") break;
    messages.push({ role: "assistant", content: res.content });
    if (stopReason === "pause_turn") continue;
    if (nudged) break;
    nudged = true;
    messages.push({
      role: "user",
      content: "Kararını şimdi submit_verdict aracıyla bildir. Doğrulayamadıysan verdict \"unclear\" ver.",
    });
  }
  return { toolInput: null, seenUrls, model, usage, stopReason };
}

module.exports = { MODEL, askAgent, requestParams };
