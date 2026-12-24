# T3 Code over MCP

[HyprBrowser](HyprBrowser.md) · [Command API](Control.md) · [Swift
interface](../../../Sources/HyprT3/T3Client.swift)

The Swift module `HyprT3` connects a browser profile to T3 Code as an external client. Conversations
and running tasks stay with T3. The module has no windows or history store of its own.

## Discover the local desktop

For web threads and search,
[`T3Desktop.discover(runtimeFile:)`](../../../Sources/HyprT3/T3Desktop.swift)
reads `origin` and `pid` from `~/.t3/userdata/server-runtime.json`.
This must be a regular file owned by the current user, with no group or
other write access, at most 16 KiB in size. HyprBrowser rejects a symlink
to the file and checks that the PID is alive. It accepts only
`http://127.0.0.1:<port>` or `http://[::1]:<port>` with a port from 1 to 65535.

A single public `GET /.well-known/t3/environment` at that origin must return
valid JSON with `environmentId` and `serverVersion` within one second.
The response is limited to 64 KiB. The request follows no redirects and
sends no cookies or credentials. HyprBrowser then checks the runtime file
and PID again. This catches stale records and changes during the request.
It cannot establish the executable’s identity or which process owns the
port. It assumes a trusted local user account.

HyprBrowser never scans ports, starts another T3 server or changes T3 access
or settings. Search uses only `/mcp` at the verified origin. A click or
an explicit `browser.t3.connect` requests access. A change of address, PID
or environment ID prevents local search from using the previous connection
or its index. HyprBrowser leaves that connection in place.

## Connection and sign-in

For native T3 tabs, you can copy the **MCP URL** from **Settings → Sharing & access** in the desired T3 environment. Use
only trusted endpoints with the path `/mcp`. HTTPS is allowed, as is local HTTP on `localhost`, `127.0.0.1`, or `[::1]`. User
information, URL parameters, and fragments are excluded. The [T3
guide](https://t3.codes/docs/outside-agents) describes access levels and how to manage
connected apps.

The caller maintains a separate `T3MCPClient` instance per profile UUID and endpoint. The initializer
validates the URL locally. Only an explicit `connect()` starts sign-in. The supplied `openBrowser` function opens the
system sign-in on the MainActor and returns a Bool indicating whether it opened successfully.
Keep the sign-in URL out of tab history, status messages, and logs.

The client checks the protected resource and authorization server metadata against the
configured T3 address. It registers a public client with a dynamic IPv4 loopback port and uses
the authorization code flow with PKCE (S256). The callback must arrive within three minutes at
the registered host, port, and path with matching `state` and issuer `iss`. The client
refuses other requests to the port and callbacks with a different `state`, and keeps waiting. The HTTP transport follows no
redirects and uses neither cookie nor password storage. These rules follow [MCP
authorization](https://modelcontextprotocol.io/specification/latest/basic/authorization) and
[RFC 8252](https://www.rfc-editor.org/rfc/rfc8252.html).

The access token stays exclusively in memory. After cancellation, the client opens no further
sign-in. If it has already started exchanging the authorization code, it waits for the response
so it can revoke a newly issued token. Exchange and revocation each have a three-second network
timeout.

Until `initialize` and `tools/list` complete, a new token belongs to the sign-in attempt. If that attempt fails or is
canceled, the client tries to revoke that exact token. The same applies to an incorrect token
type or missing read access if a usable token is available. If the response is lost in transit
or the token is unreadable, the client cannot revoke the grant itself.

On HTTP 404 for an existing MCP session, the client reports `disconnected` and retains the OAuth grant. The
interface can use `await client.canResume` to check whether the grant is still available for reconnection. Only then
does it resume the same sign-in with the same client and any unconfirmed requests. An explicit
`connect()` starts a new MCP session without the old session ID. No request is repeated. If the user
cancels reconnection or it fails because of a temporary connection error or HTTP 5xx, `canResume` stays
true for another attempt. A concurrent sign-out ends the grant even in this case.

On HTTP 401, the client discards the grant as well. After HTTP 401, `disconnect()`, or a restart, `canResume` is false
and a new sign-in is required.

`disconnect()` cancels active requests and discards the local session. The client tries to revoke the grant
at T3 even if the MCP session has been lost. After network errors or process termination, the
grant may persist on the server. You can revoke it there under **Sharing & access**.

## Reading and writing

The client uses session-based [Streamable
HTTP](https://modelcontextprotocol.io/specification/2025-06-18/basic/transports) with MCP
version `2025-06-18` and JSON or SSE. After `initialize` and `notifications/initialized`, `tools/list` discovers the available tools. The implementation
follows public T3 server revision
[11bf6265](https://github.com/pingdotgg/t3code/blob/11bf6265d4f81c7c21274c796a63fd4033f9581f/apps/server/src/mcp/McpHttpServer.ts)
and its [OAuth
implementation](https://github.com/pingdotgg/t3code/blob/11bf6265d4f81c7c21274c796a63fd4033f9581f/apps/server/src/auth/McpOAuth.ts).

| Call | Behavior |
| --- | --- |
| `projects(cursor:)` | Returns projects from the configured endpoint. Start with `nil`, then use `nextCursor` until the end of the list. |
| `threads(project:cursor:)` | Lists threads in a specified project, including subagents, status, and `readOnly`. |
| `threadSummaries(cursor:)` | Returns the title, project ID, and validated web link for threads across all projects in the connected environment, including subagents. |
| `read(_:before:)` | Returns the latest page with `nil` and older pages with `earlierPosition`. Messages are in chronological order. |
| `send(_:to:clientRequestID:)` | Rechecks whether the thread is writable and sends an explicit text message. |
| `launch(_:in:clientRequestID:)` | Starts a thread with a message in the specified project and returns its ID. |

For local search, the client requests up to 100 entries per page over the existing session.
Search text stays local. The client fetches no messages. Use `projects(cursor:)` for project
titles. Follow `nextCursor` even on an empty page. The client skips entries without a valid
link or with a mismatched thread ID. It sets `hasOmissions` on that page and keeps
the remaining entries available. This query requires `t3_thread_list` to support
`allProjects`. It applies no status filter.

`T3WebThread(link:)` accepts the [T3 share link](https://github.com/pingdotgg/t3code/blob/d3aac481d18e1be3e8ba72257161457acef8a833/packages/shared/src/threadLinks.ts#L188-L215)
at `https://app.t3.codes/threads/<env>/<thread>`, the direct web address, and bare
`t3-thread://v2/<env>/<thread>` links. It decodes HTTPS segments once and preserves v2 IDs
verbatim. `T3WebThread(localLink:on:)` also checks the local origin. `address(on:)`
builds the local route `/<env>/<thread>` with each ID encoded separately only
when the environment IDs match byte for byte in UTF-8. Search omits threads
from other environments and sets `partial`. Input parameters and fragments
are rejected. Input and destination are each limited to 16,384 UTF-8 bytes.

For the title required by T3, the client takes up to 72 characters from the first nonempty
line. The message itself stays unchanged.

Projects always belong to the configured server. Thread IDs remain separate from the environment ID. A missing
`environmentID` refers to the configured server. For threads in linked environments, the client passes the
identifier unchanged to T3. Percent signs and colons are part of the IDs.

For running tasks, the interface can read the latest page again and evaluate `thread.status`. For truncated
messages, the client follows `itemId` and `nextTextOffset`. A missing continuation, more than 128 continuations per
message, or an HTTP response larger than 8 MiB causes the request to fail with `invalidResponse`.

The conversation role `role` follows the message type. A message with `role == "user"` may come from an agent. The
optional fields `createdBy`, `senderThreadID`, and `creationSource` describe the origin reported by T3. T3 may label even manually
typed messages from an external MCP client with `createdBy == "agent"` and `creationSource == "mcp"`. Without a sender thread, these values
identify neither the specific client nor the person behind the input.

Writing requires permission for both the corresponding tool name and the `orchestration:operate` scope. The client
sets no permission level and never retries writes. Errors appear as `T3Error` or `CancellationError` without message text
from external sources.

## Unconfirmed requests

For each new request, the caller generates a UUID and passes it as `clientRequestID` to `send` or `launch`. While `send` is still checking whether the thread is writable, cancellation
or a read error means no message has been sent yet. Once the write call begins, T3 may already
have accepted the request. A valid receipt survives a later cancellation.

For a missing or unreadable receipt, `orchestration_error`, internal errors, or ambiguous MCP responses, `T3Error.unconfirmed(clientRequestID:)` contains
the UUID used. The client recognizes only the [T3 error
codes](https://github.com/pingdotgg/t3code/blob/11bf6265d4f81c7c21274c796a63fd4033f9581f/packages/contracts/src/orchestratorMcp.ts#L1204-L1227)
`invalid_request` and `capability_denied` in the JSON error object `OrchestratorMcpFailure` as definitive rejection by the tool. They produce `requestFailed`. A
free-text message is insufficient.

After an unconfirmed launch, the caller can use `lookupLaunch(clientRequestID:in:)` with the original UUID and project under the
same sign-in. The client uses the `clientRequestId` filter only if the input schema of `t3_thread_list` declares it. The [T3
schema](https://github.com/pingdotgg/t3code/blob/11bf6265d4f81c7c21274c796a63fd4033f9581f/packages/contracts/src/orchestratorMcp.ts#L415-L430)
may vary by installation.

- `found` returns the matching thread ID.
- `pendingOrUnknown` means T3 hasn't returned a match yet. The launch may still be in progress.
- `unsupported` means lookup is unavailable. The client sends no list request in this case.

If the outcome is uncertain, check the thread list or history. Only on explicit request may the
caller resend the identical request with the same UUID. To do so, it must retain the UUID,
message, and destination in the context of the same profile, endpoint, and sign-in. After a new
sign-in, T3 may have lost the association.

## Verification without a user account

`swift test --filter HyprT3Tests` uses local test sockets, synthetic data, and a simulated browser launch. The run opens no
windows and requires neither a running T3 instance nor a user account. Compatibility with a
particular installation and the actual sign-in dialog require a separately approved system
test.

## Separate web app verification

In a separately approved check, an ephemeral WebKit profile reached the
running desktop’s local pairing page. With one-time read access
(`orchestration:read`), the correct local thread route displayed the title
and message view. The test session was then revoked and the revocation
verified. This check covered the website. It included neither a live MCP
sign-in nor any write actions.
