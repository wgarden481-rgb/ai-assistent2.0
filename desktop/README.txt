VANTA - LOCAL WINDOWS ASSISTANT

1. If you trust the source of the downloaded ZIP, right-click the ZIP, select Properties, check Unblock if shown, and click Apply. Then extract the entire ZIP into a folder. Do not launch from inside the ZIP. Unblocking a trusted ZIP before extraction lets Windows PowerShell run its local script under RemoteSigned; VANTA does not change your saved execution policy. An organization's enforced policy may still prevent scripts from running.
2. If Ollama is not installed, get the Windows installer from https://ollama.com/download/windows . VANTA does not download or install software itself.
3. Start Ollama. Open PowerShell or Command Prompt and run:
   ollama pull qwen3:4b-instruct
   This first model download needs internet and several GB of disk space.
4. Double-click Start Vanta.cmd. Your browser opens the local app.
5. Wait for Qwen3 4B - Ready. Click the status to check again after setup.

Requirements: Windows 10/11, built-in Windows PowerShell 5.1, a modern browser, Ollama serving at 127.0.0.1:11434, and the qwen3:4b-instruct model. No administrator access is needed for VANTA. The model requires several GB of available memory; CPU-only answers can be slow. Actual speed and memory use depend on the computer and conversation.

The application runs at http://127.0.0.1:17843 . Keep its console open. Close the console to stop. If that port is occupied, close the other VANTA instance or run powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\server.ps1 -Port 17844 from this folder.

Chat supports general questions, writing, learning, and coding with follow-up context. Enter sends; Shift+Enter adds a line. A model answer can take up to three minutes. VANTA handles one request at a time. New conversation clears browser-memory history. Reloading also clears history. There is no chat storage, account, API key, subscription, quota, or cloud chat service in this app. Your Ollama installation may retain its own operational logs.

VANTA connects only to your local Ollama API and does not give chat tools, command execution, file access, or web access. Model text is rendered as plain text. VANTA has no live internet information and can make mistakes. Setup links and model downloads use the internet only when you choose to open/run them yourself. Do not expose either local server to a network.

Troubleshooting:
- Ollama offline: start Ollama and click the model status. If needed run ollama serve in a separate terminal; an already-running server can report its port is in use.
- Model needed: run ollama pull qwen3:4b-instruct, then refresh status.
- No answer: check Ollama, free memory, and retry a shorter message.
- Long conversations: keep chatting; VANTA automatically sends the most recent complete turns within 40 messages and 64,000 characters per request. Older messages stay visible in the page but leave the model's context. Each message is limited to 16,000 characters, including retained assistant context. The model context is 8,192 tokens, so earlier details may be lost even within these limits. Responses are limited to 2,048 tokens.
- Server disconnected: reopen Start Vanta.cmd and reload the page.

This portable ZIP contains the VANTA app, not Windows, Ollama, or the model. No third-party JavaScript or runtime is required by the app.
