# ADR 0023 — Explain one selection through local Beholdd

- Status: Accepted
- Date: 2027-01-01

## Context

A file opened in the desktop editor may contain private material. Opening,
editing and checking it must work offline. An explanation can take longer
than a UI frame, especially when Beholdd needs to load a checkpoint.

[Atoma Host](https://github.com/exec-software/exec-antimatter/blob/master/docs/atoma-host.md)
owns the paired user's conversations, permissions and model routing.
[Atoma for Anomalous](https://github.com/exec-software/exec-anomalous-vessels-atoma)
currently supplies native identity and connection state. A direct inference
request has no access to either host's personal context.

## Decision

Bibliotaph uses a local Atoma instruction for one read-only explanation.
Set `BIBLIOTAPH_MODEL` to the ID of a model served by a trusted local
[Beholdd](https://github.com/exec-software/exec-beholdd) process. The
default address is `127.0.0.1:6768`. Set `BIBLIOTAPH_PORT` to change the
port. Without a model ID the command stops before opening a socket.

The Ny editor passes the explicitly selected text and model ID to
[the client](../../code/assistant.ny). A [Hivemind graph](../../code/assistant_graph.hvb)
checks the byte limits and builds the chat request with NILData-quoted
strings. The system instruction and a single user message go to
`POST /v1/chat/completions`. The excerpt is limited to 8 KiB. The client
sends no path, surrounding text, prior turns, tools or credentials.

Ny advances the request on nonblocking NIL sockets from the editor loop.
Cancellation closes the connection. The 60-second deadline includes model
loading. The response including headers is limited to 64 KiB. Only the
first choice's text is presented. No reply can trigger a command or edit.

## Tradeoffs

The loopback service receives the selection in plaintext. Run a trusted
local service on the chosen port. Cancelling cannot recall text already
sent. The client accepts non-streamed, close-delimited HTTP replies and
checks a supplied content length. It rejects redirects and transfer
encodings. This first route needs the NIL VM socket provider. A paired
Atoma Host conversation with history, personalized instructions or
approvals requires a separate integration.

## Verification

Set `NIL_SDK` to the directory containing the NIL executables and
`nilstd/`. From the checkout root run these commands.

```sh
PYTHONPATH="$NIL_SDK/hive.zip" python3 scripts/assistant_graph.py --check
python3 tests/assistant.py "$NIL_SDK"
```

The first command verifies the checked-in binary source against its
[builder](../../scripts/assistant_graph.py). Omit `--check` to regenerate
the graph after editing. Normal compilation reads the binary directly.

The second compiles a Ny consumer of the graph and runs it against an
ephemeral loopback fixture. It checks the exact excerpt and model, JSON
escaping, UTF-8 packet boundaries, disabled and oversized inputs, timeout,
cancellation, HTTP failures and malformed or oversized replies. No model,
paired account or private document is needed.
