## TLS streams using the system LibreSSL on macOS, OpenSSL on other Unix
## systems, and upstream BearSSL on Windows, iOS and Android. Pass
## -d:chronosBearSSL to use BearSSL everywhere.
when defined(windows) or defined(ios) or defined(android) or
    defined(chronosBearSSL):
  include ./tlsstream_bearssl
else:
  import ./openssl/tlsstream as opensslTlsStream
  export opensslTlsStream
