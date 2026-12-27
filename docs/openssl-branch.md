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

This is not a drop-in replacement for direct BearSSL APIs: raw BearSSL trust
anchors, engine fields, and numeric error codes are not supported. The adapter
accepts PEM trust anchors and honors `SSL_CERT_FILE` and `SSL_CERT_DIR`.
The upstream BearSSL-specific tests in `tests/testasyncstream.nim` apply on
Windows.

To exercise the replacement:

```sh
nim c -r --mm:arc --path:. tests/test_openssl_stream.nim
```
