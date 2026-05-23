import { app, BrowserWindow, dialog, ipcMain } from "electron";
import path from "node:path";
import { fileURLToPath } from "node:url";
import fs from "node:fs/promises";
import crypto from "node:crypto";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

let mainWindow;

function createWindow() {
  mainWindow = new BrowserWindow({
    width: 1240,
    height: 780,
    minWidth: 980,
    minHeight: 640,
    title: "PaperLens",
    webPreferences: {
      preload: path.join(__dirname, "preload.cjs"),
      contextIsolation: true,
      nodeIntegration: false
    }
  });

  mainWindow.loadFile(path.join(__dirname, "index.html"));
}

app.whenReady().then(createWindow);

app.on("window-all-closed", () => {
  if (process.platform !== "darwin") {
    app.quit();
  }
});

app.on("activate", () => {
  if (BrowserWindow.getAllWindows().length === 0) {
    createWindow();
  }
});

ipcMain.handle("open-pdf", async () => {
  const result = await dialog.showOpenDialog(mainWindow, {
    title: "选择 PDF 文献",
    filters: [{ name: "PDF", extensions: ["pdf"] }],
    properties: ["openFile"]
  });

  if (result.canceled || result.filePaths.length === 0) {
    return null;
  }

  const filePath = result.filePaths[0];
  const data = await fs.readFile(filePath);
  return {
    name: path.basename(filePath),
    bytes: Array.from(data)
  };
});

ipcMain.handle("translate", async (_event, payload) => {
  return translate(payload.text, payload.settings);
});

async function translate(text, settings) {
  const provider = settings.provider;

  if (provider === "baiduWebTranslate") {
    return translateWithBaiduWeb(text, settings);
  }

  if (provider === "freeTranslate") {
    return translateWithFreeFallback(text, settings);
  }

  if (provider === "googleTranslate") {
    return translateWithGoogle(text, settings);
  }

  if (provider === "myMemory") {
    return translateWithMyMemory(text, settings);
  }

  if (provider === "libreTranslate") {
    return translateWithLibreTranslate(text, settings);
  }

  if (provider === "baiduTranslate") {
    return translateWithBaidu(text, settings);
  }

  if (provider === "ollama") {
    return translateWithOllama(text, settings);
  }

  return translateWithAI(text, settings);
}

async function translateWithFreeFallback(text, settings) {
  try {
    return await translateWithBaiduWeb(text, settings);
  } catch {
    try {
      return await translateWithGoogle(text, settings);
    } catch {
      return translateWithMyMemory(text, settings);
    }
  }
}

async function translateWithBaiduWeb(text, settings) {
  const url = new URL("https://fanyi.baidu.com/applet/v2/translate");
  const params = {
    from: baiduLanguageCode(settings.sourceLanguageCode),
    to: baiduLanguageCode(settings.targetLanguageCode),
    query: text,
    sign: baiduWebSign(text),
    shouldDetectLang: "1",
    isSwapLang: "0",
    _: Date.now().toString(),
    timestamp: Math.floor(Date.now() / 1000).toString(),
    nonce: randomNumericString(8)
  };
  params.reqSign = baiduWebRequestSign(params);

  for (const [key, value] of Object.entries(params)) {
    url.searchParams.set(key, value);
  }

  const response = await fetch(url, {
    headers: {
      "Content-Type": "application/x-www-form-urlencoded",
      Referer: "https://fanyi.baidu.com/",
      "User-Agent": "Mozilla/5.0 PaperLens"
    }
  });
  await assertOK(response);
  const data = await response.json();
  if (data?.errno !== 0) {
    throw new Error(`百度免费请求失败：${data?.errmsg || data?.errno || "未知错误"}`);
  }

  const translated = (data?.data?.trans || []).map((item) => item.dst || "").join("\n").trim();
  if (translated) return translated;

  const wordMeans = (data?.data?.dict?.word_means || []).join("；").trim();
  if (wordMeans) return wordMeans;
  throw new Error("翻译服务没有返回可用内容。");
}

async function translateWithGoogle(text, settings) {
  const url = new URL("https://translate.googleapis.com/translate_a/single");
  url.searchParams.set("client", "gtx");
  url.searchParams.set("sl", settings.sourceLanguageCode);
  url.searchParams.set("tl", settings.targetLanguageCode);
  url.searchParams.set("dt", "t");
  url.searchParams.set("q", text);

  const response = await fetch(url, {
    headers: { "User-Agent": "PaperLens" }
  });
  await assertOK(response);
  const data = await response.json();
  const segments = data[0] || [];
  const translated = segments.map((item) => item[0] || "").join("").trim();
  if (!translated) throw new Error("翻译服务没有返回可用内容。");
  return translated;
}

async function translateWithMyMemory(text, settings) {
  const source = settings.sourceLanguageCode === "auto" ? "en" : settings.sourceLanguageCode;
  const url = new URL("https://api.mymemory.translated.net/get");
  url.searchParams.set("q", text);
  url.searchParams.set("langpair", `${source}|${settings.targetLanguageCode}`);

  const response = await fetch(url, {
    headers: { "User-Agent": "PaperLens" }
  });
  await assertOK(response);
  const data = await response.json();
  const translated = data?.responseData?.translatedText?.trim();
  if (!translated) throw new Error("翻译服务没有返回可用内容。");
  return translated;
}

async function translateWithLibreTranslate(text, settings) {
  const endpoint = normalizeEndpoint(settings.libreTranslateEndpoint, "/translate");
  const body = {
    q: text,
    source: settings.sourceLanguageCode,
    target: settings.targetLanguageCode,
    format: "text"
  };

  if (settings.libreTranslateAPIKey) {
    body.api_key = settings.libreTranslateAPIKey;
  }

  const response = await fetch(endpoint, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body)
  });
  await assertOK(response);
  const data = await response.json();
  const translated = data?.translatedText?.trim();
  if (!translated) throw new Error("翻译服务没有返回可用内容。");
  return translated;
}

async function translateWithBaidu(text, settings) {
  if (!settings.baiduAppID || !settings.baiduSecretKey) {
    throw new Error("使用百度翻译时需要填写 AppID 和 Secret Key。");
  }

  const salt = Date.now().toString();
  const sign = crypto
    .createHash("md5")
    .update(`${settings.baiduAppID}${text}${salt}${settings.baiduSecretKey}`, "utf8")
    .digest("hex");
  const body = new URLSearchParams({
    q: text,
    from: baiduLanguageCode(settings.sourceLanguageCode),
    to: baiduLanguageCode(settings.targetLanguageCode),
    appid: settings.baiduAppID,
    salt,
    sign
  });

  const response = await fetch("https://fanyi-api.baidu.com/api/trans/vip/translate", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body
  });
  await assertOK(response);
  const data = await response.json();
  if (data?.error_code) {
    throw new Error(`百度翻译请求失败：${data.error_code} ${data.error_msg || ""}`.trim());
  }

  const translated = (data?.trans_result || []).map((item) => item.dst || "").join("\n").trim();
  if (!translated) throw new Error("翻译服务没有返回可用内容。");
  return translated;
}

async function translateWithOllama(text, settings) {
  const endpoint = normalizeEndpoint(settings.ollamaEndpoint, "/api/chat");
  const response = await fetch(endpoint, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      model: settings.ollamaModel,
      messages: promptMessages(text, settings),
      stream: false,
      options: { temperature: 0.2 }
    })
  });
  await assertOK(response);
  const data = await response.json();
  const translated = data?.message?.content?.trim();
  if (!translated) throw new Error("翻译服务没有返回可用内容。");
  return translated;
}

async function translateWithAI(text, settings) {
  if (!settings.aiAPIKey) {
    throw new Error("当前 AI 翻译源需要填写 API Key。");
  }

  const model = settings.aiModel.trim();
  const body = {
    model,
    messages: promptMessages(text, settings),
    stream: false
  };

  if (!(settings.provider === "openAICompatible" && model.toLowerCase().startsWith("gpt-5"))) {
    body.temperature = 0.2;
  }

  const response = await fetch(settings.aiEndpoint, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${settings.aiAPIKey}`
    },
    body: JSON.stringify(body)
  });
  await assertOK(response);
  const data = await response.json();
  const translated = data?.choices?.[0]?.message?.content?.trim();
  if (!translated) throw new Error("翻译服务没有返回可用内容。");
  return translated;
}

function promptMessages(text, settings) {
  const glossary = settings.glossaryText?.trim();
  const glossaryInstruction = glossary
    ? `\n\nMandatory glossary. Follow these term mappings when applicable:\n${glossary}`
    : "";
  const academicInstruction = settings.academicModeEnabled
    ? `You are a senior academic translator. Translate selected passages from research papers into ${settings.targetLanguageName}. Use precise academic style, avoid casual wording, keep the logic explicit, and prefer established terminology in the target language. Preserve citations, references, equations, variable names, abbreviations, units, table/figure labels, and paragraph breaks. If a technical term is ambiguous, keep the English term in parentheses the first time. Return only the translation; do not explain, summarize, or add notes.${glossaryInstruction}`
    : `Translate the selected text into ${settings.targetLanguageName}. Preserve citations, equations, variable names, paragraph breaks, and technical terms. Return only the translation.${glossaryInstruction}`;

  return [
    { role: "system", content: academicInstruction },
    { role: "user", content: text }
  ];
}

function normalizeEndpoint(rawValue, suffix) {
  const trimmed = rawValue.trim().replace(/\/+$/, "");
  return trimmed.endsWith(suffix) ? trimmed : `${trimmed}${suffix}`;
}

function baiduLanguageCode(code) {
  const mapping = {
    auto: "auto",
    "zh-CN": "zh",
    "zh-TW": "cht",
    ja: "jp",
    ko: "kor",
    fr: "fra",
    es: "spa"
  };
  return mapping[code] || code;
}

function baiduWebSign(text) {
  const gtk = "698452.139586235";
  let source = text;
  const characters = Array.from(text);
  if (characters.length > 30) {
    const middle = Math.floor(characters.length / 2);
    source = `${characters.slice(0, 10).join("")}${characters.slice(middle - 5, middle + 5).join("")}${characters.slice(-10).join("")}`;
  }

  const [first, second] = gtk.split(".").map((value) => Number(value) || 0);
  let result = first;
  for (const byte of Buffer.from(source, "utf8")) {
    result = baiduWebRL((result + byte) >>> 0, "+-a^+6");
  }
  result = baiduWebRL(result, "+-3^+b+-f");
  result ^= second;
  if (result < 0) result = 2147483648 + (result & 2147483647);
  result %= 1000000;
  return `${result}.${result ^ first}`;
}

function baiduWebRL(value, rule) {
  let result = value >>> 0;
  for (let index = 0; index < rule.length - 2; index += 3) {
    const char = rule.charAt(index + 2);
    const shift = char >= "a" ? char.charCodeAt(0) - 87 : Number(char);
    const shifted = rule.charAt(index + 1) === "+" ? result >>> shift : result << shift;
    result = rule.charAt(index) === "+" ? (result + shifted) >>> 0 : result ^ shifted;
  }
  return result >>> 0;
}

function baiduWebRequestSign(params) {
  const secret = "4f5f79cde39fe0517bda14f1c35f71b9368c4516ec2a9583249ac1a7092ae994";
  const body = Object.keys(params)
    .filter((key) => params[key] !== undefined && params[key] !== null && params[key] !== "")
    .sort()
    .map((key) => `${key}${Array.isArray(params[key]) ? JSON.stringify(params[key]) : params[key]}`)
    .join("") + secret;
  return crypto.createHmac("sha256", secret).update(body).digest("base64");
}

function randomNumericString(length) {
  return Array.from({ length }, () => Math.floor(Math.random() * 10).toString()).join("");
}

async function assertOK(response) {
  if (response.ok) return;
  const text = await response.text();
  let message = text || "无响应正文";

  try {
    const parsed = JSON.parse(text);
    message = parsed?.error?.message || parsed?.message || parsed?.error || message;
  } catch {
    // Keep the original text.
  }

  if (response.status === 401) message = `认证失败：请检查 API Key。服务返回：${message}`;
  if (response.status === 403) message = `无权限访问该模型或接口：${message}`;
  if (response.status === 404) message = `endpoint 或 model 不存在：${message}`;
  if (response.status === 429) message = `请求过快或额度不足：${message}`;
  if (response.status === 400) message = `请求参数有问题：${message}`;

  throw new Error(`HTTP ${response.status}: ${message}`);
}
