# OpenSSL development branch

This branch replaces `chronos/streams/tlsstream` with the experimental Sigils
OpenSSL adapter on Unix. The TLS library depends on the target:

| Target | TLS library | Servers |
| --- | --- | --- |
| macOS 13 or later | LibreSSL shipped with macOS | No |
| Linux, BSD and other Unix | OpenSSL 3 | Yes |
| Windows, iOS, Android, or `-d:chronosBearSSL` | Upstream Chronos's BearSSL | Yes |

The adapter and its tests are derived from Sigils and are covered by the MIT
notice in `chronos/streams/openssl/LICENSE.sigils`. Applications that use it
must use ARC or ORC.

## macOS

The bindings load the system LibreSSL at runtime, without headers, Homebrew
packages, or linker flags. They support TLS 1.2 and 1.3 clients. They enforce
LibreSSL's own certificate verdict, because Apple's build otherwise falls back
to the system trust settings without checking the peer name. Pass
`-d:chronosBearSSL` for TLS servers or to avoid the system library.

## Other Unix systems

OpenSSL builds need OpenSSL 3 headers and libraries, and its shared libraries
must be available at runtime. `-d:sigilsOpenSSLPrefix=/path/to/openssl` selects
an installation. The prefix can also name a LibreSSL installation for
client-only builds. LibreSSL versions without `SSL_OP_NO_RENEGOTIATION` support
TLS 1.3 only in this adapter.

## Compatibility

This is not a drop-in replacement for direct BearSSL APIs: raw BearSSL trust
anchors, engine fields, and numeric error codes are not supported. The adapter
accepts PEM trust anchors and honors `SSL_CERT_FILE` and `SSL_CERT_DIR`.
The upstream BearSSL-specific tests in `tests/testasyncstream.nim` apply to
BearSSL builds.

`nimble test` uses the target's default backend with ORC and BearSSL with
`refc`, which the adapter does not support. On macOS it also runs the LibreSSL
client tests.

To run only the tests for the adapter:

```sh
# macOS; needs network access
nim c -r --mm:arc --path:. tests/test_libressl_stream.nim
# Linux and BSD
nim c -r --mm:arc --path:. tests/test_openssl_stream.nim
```
