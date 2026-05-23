const providers = [
  ["baiduWebTranslate", "百度免费"],
  ["freeTranslate", "免费翻译"],
  ["googleTranslate", "Google 免费"],
  ["myMemory", "MyMemory 免费"],
  ["libreTranslate", "LibreTranslate"],
  ["baiduTranslate", "百度 API"],
  ["openAICompatible", "OpenAI 官方"],
  ["deepSeek", "DeepSeek"],
  ["qwenDashScope", "通义千问"],
  ["zhipu", "智谱 GLM"],
  ["moonshot", "Kimi Moonshot"],
  ["siliconFlow", "SiliconFlow"],
  ["customAI", "自定义 AI"],
  ["ollama", "Ollama 本地"]
];

const providerDefaults = {
  openAICompatible: ["https://api.openai.com/v1/chat/completions", "gpt-4.1"],
  deepSeek: ["https://api.deepseek.com/chat/completions", "deepseek-v4-pro"],
  qwenDashScope: ["https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions", "qwen-plus"],
  zhipu: ["https://open.bigmodel.cn/api/paas/v4/chat/completions", "glm-5.1"],
  moonshot: ["https://api.moonshot.cn/v1/chat/completions", "moonshot-v1-8k"],
  siliconFlow: ["https://api.siliconflow.cn/v1/chat/completions", "Pro/zai-org/GLM-4.7"],
  customAI: ["https://your-provider.example/v1/chat/completions", "your-model-name"]
};

const languages = [
  ["auto", "自动检测"],
  ["en", "英语"],
  ["zh-CN", "简体中文"],
  ["zh-TW", "繁体中文"],
  ["ja", "日语"],
  ["ko", "韩语"],
  ["fr", "法语"],
  ["de", "德语"],
  ["es", "西班牙语"]
];

const targetLanguages = languages.filter(([code]) => code !== "auto");

const elements = {
  openPdfButton: document.querySelector("#openPdfButton"),
  fileName: document.querySelector("#fileName"),
  tabs: document.querySelector("#tabs"),
  pdfContainer: document.querySelector("#pdfContainer"),
  zoomInButton: document.querySelector("#zoomInButton"),
  zoomOutButton: document.querySelector("#zoomOutButton"),
  provider: document.querySelector("#provider"),
  sourceLanguage: document.querySelector("#sourceLanguage"),
  targetLanguage: document.querySelector("#targetLanguage"),
  autoTranslate: document.querySelector("#autoTranslate"),
  academicMode: document.querySelector("#academicMode"),
  glossary: document.querySelector("#glossary"),
  aiFields: document.querySelector("#aiFields"),
  aiEndpoint: document.querySelector("#aiEndpoint"),
  aiModel: document.querySelector("#aiModel"),
  aiAPIKey: document.querySelector("#aiAPIKey"),
  libreFields: document.querySelector("#libreFields"),
  libreEndpoint: document.querySelector("#libreEndpoint"),
  libreAPIKey: document.querySelector("#libreAPIKey"),
  baiduFields: document.querySelector("#baiduFields"),
  baiduAppID: document.querySelector("#baiduAppID"),
  baiduSecretKey: document.querySelector("#baiduSecretKey"),
  ollamaFields: document.querySelector("#ollamaFields"),
  ollamaEndpoint: document.querySelector("#ollamaEndpoint"),
  ollamaModel: document.querySelector("#ollamaModel"),
  selectedText: document.querySelector("#selectedText"),
  translatedText: document.querySelector("#translatedText"),
  translateButton: document.querySelector("#translateButton"),
  copyButton: document.querySelector("#copyButton"),
  status: document.querySelector("#status"),
  errorMessage: document.querySelector("#errorMessage")
};

let pdfjsLib;
let tabs = [];
let activeTabID = null;
let scale = 1.25;
let autoTranslateTimer;
let translateGeneration = 0;

initialize();

async function initialize() {
  pdfjsLib = await import("../node_modules/pdfjs-dist/legacy/build/pdf.mjs");
  pdfjsLib.GlobalWorkerOptions.workerSrc = "../node_modules/pdfjs-dist/legacy/build/pdf.worker.mjs";

  fillSelect(elements.provider, providers);
  fillSelect(elements.sourceLanguage, languages);
  fillSelect(elements.targetLanguage, targetLanguages);

  elements.provider.value = "baiduWebTranslate";
  elements.sourceLanguage.value = "en";
  elements.targetLanguage.value = "zh-CN";
  applyProviderDefaults();
  updateProviderFields();

  elements.openPdfButton.addEventListener("click", openPDF);
  elements.zoomInButton.addEventListener("click", () => changeZoom(0.15));
  elements.zoomOutButton.addEventListener("click", () => changeZoom(-0.15));
  elements.translateButton.addEventListener("click", () => translateNow());
  elements.copyButton.addEventListener("click", copyTranslation);
  elements.provider.addEventListener("change", () => {
    applyProviderDefaults();
    updateProviderFields();
  });
  document.addEventListener("selectionchange", handleSelectionChange);
}

function fillSelect(select, options) {
  select.replaceChildren(
    ...options.map(([value, label]) => {
      const option = document.createElement("option");
      option.value = value;
      option.textContent = label;
      return option;
    })
  );
}

async function openPDF() {
  const file = await window.paperLens.openPDF();
  if (!file) return;

  const loadingTask = pdfjsLib.getDocument({ data: new Uint8Array(file.bytes) });
  const pdfDocument = await loadingTask.promise;
  const tab = {
    id: `${Date.now()}-${Math.random().toString(16).slice(2)}`,
    name: file.name,
    pdfDocument,
    selectedText: "",
    translatedText: "",
    errorMessage: ""
  };

  tabs.push(tab);
  await selectTab(tab.id);
}

async function renderPDF() {
  const pdfDocument = activeTab()?.pdfDocument;
  if (!pdfDocument) return;
  elements.pdfContainer.replaceChildren();

  for (let pageNumber = 1; pageNumber <= pdfDocument.numPages; pageNumber += 1) {
    const page = await pdfDocument.getPage(pageNumber);
    const viewport = page.getViewport({ scale });
    const pageElement = document.createElement("div");
    pageElement.className = "page";
    pageElement.style.width = `${viewport.width}px`;
    pageElement.style.height = `${viewport.height}px`;

    const canvas = document.createElement("canvas");
    canvas.width = viewport.width;
    canvas.height = viewport.height;
    canvas.style.width = `${viewport.width}px`;
    canvas.style.height = `${viewport.height}px`;
    pageElement.appendChild(canvas);

    const textLayer = document.createElement("div");
    textLayer.className = "textLayer";
    pageElement.appendChild(textLayer);
    elements.pdfContainer.appendChild(pageElement);

    await page.render({ canvasContext: canvas.getContext("2d"), viewport }).promise;
    const textContent = await page.getTextContent();
    if (typeof pdfjsLib.renderTextLayer === "function") {
      const textLayerTask = pdfjsLib.renderTextLayer({
        textContentSource: textContent,
        container: textLayer,
        viewport,
        textDivs: []
      });
      await (textLayerTask?.promise || textLayerTask);
    } else {
      const layer = new pdfjsLib.TextLayer({
        textContentSource: textContent,
        container: textLayer,
        viewport
      });
      await layer.render();
    }
  }
}

function changeZoom(delta) {
  scale = Math.max(0.75, Math.min(2.4, scale + delta));
  renderPDF();
}

function handleSelectionChange() {
  const selection = window.getSelection()?.toString().trim() || "";
  if (!selection) return;

  elements.selectedText.value = selection;
  persistActiveTabState();
  elements.errorMessage.textContent = "";

  if (!elements.autoTranslate.checked) return;
  clearTimeout(autoTranslateTimer);
  autoTranslateTimer = setTimeout(() => translateNow(), 550);
}

async function translateNow() {
  const text = elements.selectedText.value.trim();
  if (!text) {
    elements.errorMessage.textContent = "先在 PDF 中选中一段文字。";
    return;
  }

  const generation = ++translateGeneration;
  elements.status.textContent = "翻译中";
  elements.errorMessage.textContent = "";
  elements.translatedText.value = "";

  try {
    const translated = await window.paperLens.translate({ text, settings: collectSettings() });
    if (generation !== translateGeneration) return;
    elements.translatedText.value = translated;
    persistActiveTabState();
    elements.status.textContent = "";
  } catch (error) {
    if (generation !== translateGeneration) return;
    elements.status.textContent = "";
    elements.errorMessage.textContent = error.message;
    persistActiveTabState();
  }
}

function collectSettings() {
  return {
    provider: elements.provider.value,
    sourceLanguageCode: elements.sourceLanguage.value,
    targetLanguageCode: elements.targetLanguage.value,
    targetLanguageName: targetLanguages.find(([code]) => code === elements.targetLanguage.value)?.[1] || "简体中文",
    aiEndpoint: elements.aiEndpoint.value,
    aiModel: elements.aiModel.value,
    aiAPIKey: elements.aiAPIKey.value,
    libreTranslateEndpoint: elements.libreEndpoint.value,
    libreTranslateAPIKey: elements.libreAPIKey.value,
    baiduAppID: elements.baiduAppID.value,
    baiduSecretKey: elements.baiduSecretKey.value,
    ollamaEndpoint: elements.ollamaEndpoint.value,
    ollamaModel: elements.ollamaModel.value,
    academicModeEnabled: elements.academicMode.checked,
    glossaryText: elements.glossary.value
  };
}

function applyProviderDefaults() {
  const defaults = providerDefaults[elements.provider.value];
  if (!defaults) return;
  elements.aiEndpoint.value = defaults[0];
  elements.aiModel.value = defaults[1];
}

function updateProviderFields() {
  const provider = elements.provider.value;
  elements.aiFields.classList.toggle("visible", Boolean(providerDefaults[provider]));
  elements.libreFields.classList.toggle("visible", provider === "libreTranslate");
  elements.baiduFields.classList.toggle("visible", provider === "baiduTranslate");
  elements.ollamaFields.classList.toggle("visible", provider === "ollama");
}

async function copyTranslation() {
  await navigator.clipboard.writeText(elements.translatedText.value);
}

async function selectTab(id) {
  persistActiveTabState();
  activeTabID = id;
  loadActiveTabState();
  renderTabs();
  await renderPDF();
}

async function closeTab(id) {
  const index = tabs.findIndex((tab) => tab.id === id);
  if (index === -1) return;

  const wasActive = activeTabID === id;
  tabs.splice(index, 1);

  if (wasActive) {
    if (tabs.length === 0) {
      activeTabID = null;
      elements.fileName.textContent = "未打开 PDF";
      elements.selectedText.value = "";
      elements.translatedText.value = "";
      elements.errorMessage.textContent = "";
      elements.pdfContainer.innerHTML = '<div class="empty-state">打开一篇 PDF 文献</div>';
    } else {
      const nextIndex = Math.min(index, tabs.length - 1);
      activeTabID = tabs[nextIndex].id;
      loadActiveTabState();
      await renderPDF();
    }
  }

  renderTabs();
}

function renderTabs() {
  elements.tabs.replaceChildren(
    ...tabs.map((tab) => {
      const item = document.createElement("div");
      item.className = `tab${tab.id === activeTabID ? " active" : ""}`;

      const title = document.createElement("button");
      title.className = "tab-title";
      title.textContent = tab.name.replace(/\.pdf$/i, "");
      title.addEventListener("click", () => selectTab(tab.id));

      const close = document.createElement("button");
      close.className = "tab-close";
      close.textContent = "×";
      close.title = "关闭";
      close.addEventListener("click", (event) => {
        event.stopPropagation();
        closeTab(tab.id);
      });

      item.append(title, close);
      return item;
    })
  );
}

function activeTab() {
  return tabs.find((tab) => tab.id === activeTabID);
}

function persistActiveTabState() {
  const tab = activeTab();
  if (!tab) return;

  tab.selectedText = elements.selectedText.value;
  tab.translatedText = elements.translatedText.value;
  tab.errorMessage = elements.errorMessage.textContent;
}

function loadActiveTabState() {
  const tab = activeTab();
  if (!tab) return;

  elements.fileName.textContent = tab.name;
  elements.selectedText.value = tab.selectedText;
  elements.translatedText.value = tab.translatedText;
  elements.errorMessage.textContent = tab.errorMessage;
}
