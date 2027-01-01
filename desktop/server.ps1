param([int]$Port = 17843, [switch]$NoBrowser)
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot 'app'
$origin = "http://127.0.0.1:$Port"
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Reply($stream, [int]$code, [string]$type, [byte[]]$body) {
    $reason = @{200='OK';400='Bad Request';403='Forbidden';404='Not Found';405='Method Not Allowed';413='Payload Too Large';500='Internal Server Error';502='Bad Gateway';503='Service Unavailable';504='Gateway Timeout'}[$code]
    $head = "HTTP/1.1 $code $reason`r`nContent-Type: $type`r`nContent-Length: $($body.Length)`r`nConnection: close`r`nCache-Control: no-store`r`nX-Content-Type-Options: nosniff`r`nReferrer-Policy: no-referrer`r`nContent-Security-Policy: default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self'; connect-src 'self'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'`r`n`r`n"
    $bytes = $utf8.GetBytes($head)
    $stream.Write($bytes,0,$bytes.Length)
    $stream.Write($body,0,$body.Length)
}
function JsonReply($stream, [int]$code, $value) {
    Reply $stream $code 'application/json; charset=utf-8' ($utf8.GetBytes(($value | ConvertTo-Json -Depth 60 -Compress)))
}
function Ollama([string]$path, $payload = $null) {
    # Fixed loopback destination, no redirects or environment proxy.
    $request = [System.Net.HttpWebRequest]::Create("http://127.0.0.1:11434$path")
    $request.Proxy = $null
    $request.AllowAutoRedirect = $false
    $request.Timeout = 180000
    $request.ReadWriteTimeout = 180000
    if ($null -ne $payload) {
        $request.Method = 'POST'
        $request.ContentType = 'application/json'
        $data = $utf8.GetBytes(($payload | ConvertTo-Json -Depth 60 -Compress))
        $request.ContentLength = $data.Length
        $out = $request.GetRequestStream()
        try { $out.Write($data,0,$data.Length) } finally { $out.Dispose() }
    }
    $response = $request.GetResponse()
    try {
        if ([int]$response.StatusCode -ne 200) { throw 'Unexpected Ollama response.' }
        $reader = New-Object IO.StreamReader($response.GetResponseStream(),$utf8)
        try { return ($reader.ReadToEnd() | ConvertFrom-Json) } finally { $reader.Dispose() }
    } finally { $response.Dispose() }
}
function ModelStatus {
    try {
        $tags = Ollama '/api/tags'
        $found = @($tags.models | Where-Object { $_.name -eq 'qwen3:4b-instruct' -or $_.model -eq 'qwen3:4b-instruct' }).Count -gt 0
        if ($found) { return @{ state='ready'; model='qwen3:4b-instruct'; message='Qwen3 4B is ready on this computer.' } }
        return @{ state='model_missing'; model='qwen3:4b-instruct'; message='Ollama is running. Install the model with: ollama pull qwen3:4b-instruct' }
    } catch { return @{ state='offline'; model='qwen3:4b-instruct'; message='Start Ollama on this computer, then refresh status. If needed, install Ollama first.' } }
}

if ($Port -lt 1024 -or $Port -gt 65535) { throw 'Choose a port between 1024 and 65535.' }
$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback,$Port)
try { $listener.Start() } catch { Write-Host "Cannot open $origin. Another VANTA window may already be running."; exit 1 }
Write-Host "VANTA is running at $origin"
Write-Host 'Keep this window open. Press Ctrl+C to stop. Chats remain in browser memory only.'
if (-not $NoBrowser) { Start-Process $origin }
try {
    while ($true) {
        $client = $listener.AcceptTcpClient()
        $stream = $null
        try {
            $client.ReceiveTimeout = 10000
            $client.SendTimeout = 10000
            $stream = $client.GetStream()
            $headerBytes = New-Object 'System.Collections.Generic.List[byte]'
            while ($true) {
                $b = $stream.ReadByte()
                if ($b -lt 0) { throw 'Incomplete request.' }
                $headerBytes.Add([byte]$b)
                $n = $headerBytes.Count
                if ($n -gt 16384) { throw 'Headers too large.' }
                if ($n -ge 4 -and $headerBytes[$n-4] -eq 13 -and $headerBytes[$n-3] -eq 10 -and $headerBytes[$n-2] -eq 13 -and $headerBytes[$n-1] -eq 10) { break }
            }
            $lines = ([Text.Encoding]::ASCII.GetString($headerBytes.ToArray())) -split "`r`n"
            $parts = $lines[0] -split ' '
            if ($parts.Count -ne 3) { throw 'Invalid request.' }
            $method = $parts[0]; $path = $parts[1]
            $headers = @{}
            foreach ($line in $lines[1..($lines.Length-1)]) {
                if ($line -eq '') { continue }
                $split = $line.IndexOf(':')
                if ($split -lt 1) { throw 'Invalid header.' }
                $key = $line.Substring(0,$split).Trim().ToLowerInvariant()
                if ($headers.ContainsKey($key)) { throw 'Duplicate header.' }
                $headers[$key] = $line.Substring($split+1).Trim()
            }
            if ($headers['host'] -cne "127.0.0.1:$Port" -or ($headers.ContainsKey('origin') -and $headers['origin'] -cne $origin) -or $headers['sec-fetch-site'] -eq 'cross-site') {
                JsonReply $stream 403 @{error='Only the local VANTA page can access this server.'}; continue
            }
            if ($headers.ContainsKey('transfer-encoding')) { JsonReply $stream 400 @{error='Unsupported request encoding.'}; continue }
            $length = 0
            if ($headers.ContainsKey('content-length') -and -not [int]::TryParse($headers['content-length'],[ref]$length)) { throw 'Invalid body length.' }
            if ($length -lt 0 -or $length -gt 262144) { JsonReply $stream 413 @{error='Conversation is too large. Start a new conversation.'}; continue }
            $body = New-Object byte[] $length
            $offset = 0
            while ($offset -lt $length) {
                $read = $stream.Read($body,$offset,$length-$offset)
                if ($read -eq 0) { throw 'Incomplete body.' }
                $offset += $read
            }
            if ($path.StartsWith('/api/')) {
                if ($headers['x-vanta-client'] -cne '1') { JsonReply $stream 403 @{error='Missing local client header.'}; continue }
                if ($path -eq '/api/status' -and $method -eq 'GET') { JsonReply $stream 200 (ModelStatus); continue }
                if ($path -ne '/api/chat') { JsonReply $stream 404 @{error='Unknown API route.'}; continue }
                if ($method -ne 'POST') { JsonReply $stream 405 @{error='Use POST.'}; continue }
                if ($headers['content-type'] -notmatch '^application/json(?:;|$)') { JsonReply $stream 400 @{error='JSON required.'}; continue }
                try {
                    $inputData = $utf8.GetString($body) | ConvertFrom-Json
                    $messages = @($inputData.messages)
                    if ($messages.Count -lt 1 -or $messages.Count -gt 40) { throw 'Use 1 to 40 messages.' }
                    $total = 0
                    foreach ($message in $messages) {
                        if ($message.role -notin @('user','assistant') -or $message.content -isnot [string] -or $message.content.Length -lt 1 -or $message.content.Length -gt 16000) { throw 'Invalid message.' }
                        $total += $message.content.Length
                    }
                    if ($total -gt 64000 -or $messages[-1].role -ne 'user') { throw 'Conversation too long or missing user message.' }
                } catch { JsonReply $stream 400 @{error='Send a valid conversation (up to 40 messages and 64,000 characters).'}; continue }
                $status = ModelStatus
                if ($status.state -ne 'ready') { JsonReply $stream 503 @{error=$status.message; state=$status.state}; continue }
                try {
                    $safeMessages = @(@{role='system';content='You are VANTA, a helpful local assistant. Answer the user clearly and honestly. You have no tools, web access, or ability to act on the computer. Do not claim to have performed actions.'})
                    foreach ($message in $messages) { $safeMessages += @{role=$message.role;content=$message.content} }
                    $result = Ollama '/api/chat' @{model='qwen3:4b-instruct'; messages=$safeMessages; stream=$false; options=@{num_ctx=8192;num_predict=2048}}
                    if ($result.message.content -isnot [string] -or [string]::IsNullOrWhiteSpace($result.message.content)) { throw 'Empty model response.' }
                    JsonReply $stream 200 @{message=$result.message.content; model='qwen3:4b-instruct'}
                } catch { JsonReply $stream 502 @{error='Ollama did not return an answer. Check Ollama and try again. Large requests may exceed available memory.'} }
                continue
            }
            if ($method -ne 'GET') { JsonReply $stream 405 @{error='Use GET.'}; continue }
            $files = @{'/'=@('index.html','text/html; charset=utf-8'); '/app.js'=@('app.js','text/javascript; charset=utf-8'); '/style.css'=@('style.css','text/css; charset=utf-8')}
            if (-not $files.ContainsKey($path)) { JsonReply $stream 404 @{error='Not found.'}; continue }
            $file = $files[$path]
            Reply $stream 200 $file[1] ([IO.File]::ReadAllBytes((Join-Path $root $file[0])))
        } catch {
            if ($null -ne $stream) { try { JsonReply $stream 400 @{error='Invalid or incomplete request.'} } catch {} }
        } finally {
            if ($null -ne $stream) { $stream.Dispose() }
            $client.Close()
        }
    }
} finally { $listener.Stop() }
