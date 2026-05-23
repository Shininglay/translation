# PaperLens Windows

这是 PaperLens 的 Windows/Electron 版本源码包。它提供 PDF 阅读、框选原文、自动翻译、学术翻译模式、术语表和多 AI 翻译源。

## 运行

先安装 Node.js LTS，然后在 Windows PowerShell 中执行：

```powershell
npm install
npm start
```

## 打包成 Windows 安装程序

```powershell
npm install
npm run dist:win
```

打包完成后，安装器和便携版 `.exe` 会出现在：

```text
release
```

## 翻译源

内置翻译源：

- 百度免费
- 免费翻译
- Google 免费
- MyMemory 免费
- LibreTranslate
- 百度 API
- OpenAI 官方
- DeepSeek
- 通义千问/百炼
- 智谱 GLM
- Kimi Moonshot
- SiliconFlow
- 自定义 AI
- Ollama 本地

默认“百度免费”不需要 API Key，更适合中国大陆网络；它使用百度网页端当前的免费翻译接口，属于实验源。
百度 API 需要在百度翻译开放平台创建应用，并填写 AppID 和 Secret Key。

“自定义 AI”适合任何兼容 OpenAI Chat Completions 的服务。通常只需要填：

- Endpoint: `https://.../v1/chat/completions`
- Model: 服务商提供的模型名
- API Key: 服务商控制台创建的密钥

## Ollama 是什么

Ollama 是一个本地大模型运行器。你可以把它理解成“在自己电脑上启动一个本地 AI 服务”，PaperLens 会请求 `http://localhost:11434/api/chat` 来翻译。好处是可以尽量不把选中文本发到云端；缺点是需要先安装 Ollama、下载模型，并且本地电脑算力会影响速度。
