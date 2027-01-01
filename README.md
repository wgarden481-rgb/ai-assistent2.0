# Vanta

Vanta is a portable Windows chat assistant with a download website. The app uses Qwen3 4B through the local Ollama API. It needs no API key or paid account and has no service-side message quota. It can answer questions and use recent messages for follow-ups. It can make mistakes and does not look up current information online.

The [download folder](downloads/) contains the ready-to-open website and Windows ZIP. The [Figma design](https://www.figma.com/design/Z5t5AhgmlHHshBun8V1zyT) contains editable layouts for the website and assistant.

## Run on Windows

1. Extract `Vanta-Windows.zip` to a folder.
2. Install and open [Ollama for Windows](https://ollama.com/download/windows) if needed.
3. Run `Start Vanta.cmd`. Follow the setup screen to download Qwen3 4B Instruct, approximately 2.5 GB. You can also run `ollama pull qwen3:4b-instruct` from a terminal.
4. When the model is ready, start a chat. Keep the launcher window open while using the app.

Ollama supports Windows 10 22H2 and later. Allow room for its installation and model files. Chat speed depends on your hardware.

## Build the website and download

From the repository root in PowerShell, run `./scripts/Build.ps1`. The `dist` folder will contain a standalone `Vanta.html` with the app download built in and `Vanta-Windows.zip` for direct download. Open the HTML file locally or serve it on any static host. Neither artifact needs a server-side API for the website.
