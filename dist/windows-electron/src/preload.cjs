const { contextBridge, ipcRenderer } = require("electron");

contextBridge.exposeInMainWorld("paperLens", {
  openPDF: () => ipcRenderer.invoke("open-pdf"),
  translate: (payload) => ipcRenderer.invoke("translate", payload)
});
