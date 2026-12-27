# OpenSSL development branch

This branch replaces `chronos/streams/tlsstream` with the experimental Sigils
OpenSSL adapter on non-Windows targets. Windows uses upstream Chronos's
BearSSL implementation, including in cross builds. The OpenSSL adapter and
its tests are derived from Sigils and are
covered by the MIT notice in `chronos/streams/openssl/LICENSE.sigils`.

OpenSSL builds need OpenSSL 3 headers and libraries. On macOS, the adapter uses
Homebrew `openssl@3` by default; `-d:sigilsOpenSSLPrefix=/path/to/openssl`
selects another installation. Applications must use ARC or ORC, and the
OpenSSL shared libraries must be available at runtime.

For client-only builds, `-d:sigilsOpenSSLPrefix=/path/to/libressl` can
select a separately installed LibreSSL with its matching headers and
libraries. The public macOS SDK does not provide these for Apple's system
LibreSSL. LibreSSL versions without `SSL_OP_NO_RENEGOTIATION` support
TLS 1.3 only in this adapter. Server streams require OpenSSL to preserve
the configured ticket and session cache behavior.

On macOS 13 or later, client-only builds can pass `-d:chronosSystemLibreSSL`
to load the LibreSSL that macOS ships. This needs no headers, Homebrew
packages, or linker flags. It supports TLS 1.2 and 1.3. The bindings enforce
LibreSSL's own certificate verdict, because Apple's build otherwise falls back
to the system trust settings without checking the peer name. Do not link that
library through `sigilsOpenSSLPrefix`, which has no such protection.

This is not a drop-in replacement for direct BearSSL APIs: raw BearSSL trust
anchors, engine fields, and numeric error codes are not supported. The adapter
accepts PEM trust anchors and honors `SSL_CERT_FILE` and `SSL_CERT_DIR`.
The upstream BearSSL-specific tests in `tests/testasyncstream.nim` apply on
Windows.

To exercise the replacement:

```sh
nim c -r --mm:arc --path:. tests/test_openssl_stream.nim
# macOS only; needs network access
nim c -r --mm:arc -d:chronosSystemLibreSSL --path:. tests/test_libressl_stream.nim
```
